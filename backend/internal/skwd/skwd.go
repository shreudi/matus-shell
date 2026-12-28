package skwd

import (
	"context"
	"encoding/json"
	"net"
	"os"
	"path/filepath"
	"sync"
	"sync/atomic"
	"time"

	"matus/internal/logger"
	"matus/internal/server"
)

// Service encapsulates the skwd-walld proxy, process supervisor, and IPC actions.
type Service struct {
	srv        *server.Server
	client     *Client
	supervisor *Supervisor
	posterDir  string
	quit       chan struct{}
	closeOnce  sync.Once

	// Dedupe for the connect-triggered reconcile racing an on-demand apply
	lastApplyMu   sync.Mutex
	lastApplyPath string
	lastApplyAt   time.Time

	// Workshop subscribe in-flight dedup
	steamMu       sync.Mutex
	steamInflight map[string]bool

	// wall.list thumbnail index (cleanPath -> {thumb, thumbSM})
	thumbMu        sync.RWMutex
	thumbIndex     map[string]thumbEntry
	thumbKeyToPath map[string]string

	// Single-flight state for wall.list refreshes
	refreshMu      sync.Mutex
	refreshRunning bool
	refreshAgain   bool
	refreshWaiters []chan error
	scanDoneSeq    atomic.Uint64

	// Last synced library folders (avoids racing MatusConfig disk flush on sync)
	syncedFoldersMu  sync.Mutex
	syncedFolders    []string
	syncedFoldersSet bool

	// Coalescing skwd-wall-scan batch queue
	scanMu       sync.Mutex
	scanPending  map[string]struct{}
	scanInFlight map[string]struct{}
	scanTimer    *time.Timer
	scanDebounce time.Duration
	scanFn       func([]string) error

	// Parallax index-only walld session with idle auto-unload
	indexMu       sync.Mutex
	indexSession  bool
	indexIdleGen  uint64
	indexTimer    *time.Timer
	indexIdleWait time.Duration

	ctx    context.Context
	cancel context.CancelFunc
}

const defaultIndexIdleTimeout = 45 * time.Second

func (s *Service) indexIdleDuration() time.Duration {
	if s.indexIdleWait > 0 {
		return s.indexIdleWait
	}
	return defaultIndexIdleTimeout
}

func (s *Service) startOrResetIndexSession() {
	s.indexMu.Lock()
	s.indexSession = true
	s.indexIdleGen++
	gen := s.indexIdleGen
	if s.indexTimer != nil {
		s.indexTimer.Stop()
	}
	s.indexTimer = time.AfterFunc(s.indexIdleDuration(), func() {
		s.onIndexIdleTimeout(gen)
	})
	s.indexMu.Unlock()
}

func (s *Service) cancelIndexSession() {
	s.indexMu.Lock()
	s.indexSession = false
	s.indexIdleGen++
	if s.indexTimer != nil {
		s.indexTimer.Stop()
		s.indexTimer = nil
	}
	s.indexMu.Unlock()
}

func (s *Service) isIndexSessionActive() bool {
	s.indexMu.Lock()
	active := s.indexSession
	s.indexMu.Unlock()
	return active
}

func (s *Service) onIndexIdleTimeout(gen uint64) {
	s.indexMu.Lock()
	if gen != s.indexIdleGen || !s.indexSession {
		s.indexMu.Unlock()
		return
	}
	s.indexSession = false
	s.indexTimer = nil
	s.indexMu.Unlock()

	if walldWantedByConfig() {
		return
	}
	logger.Infof("SKWD", "Unloading index-only walld after idle timeout")
	s.client.SetPaused(true)
	s.supervisor.StopTemporarily()
}

// ensureWalldForIndex ensures walld is running for thumbnail indexing/scanning.
// In parallax mode (walld not wanted for rendering), it starts/resets an
// index-only session so Reconcile keeps walld alive with zero renderers until
// the idle timer fires.
func (s *Service) ensureWalldForIndex() bool {
	if !walldWantedByConfig() {
		s.startOrResetIndexSession()
	}
	if s.client.IsConnected() {
		return true
	}
	if !s.supervisor.IsAvailable() {
		return false
	}
	s.supervisor.Resume()
	s.client.SetPaused(false)
	_ = s.supervisor.EnsureRunning(false)
	return s.waitConnected(walldBootTimeout)
}

// New creates and registers the skwd daemon service.
func New(srv *server.Server) *Service {
	ctx, cancel := context.WithCancel(context.Background())
	posterDir := defaultPosterDir()
	_ = os.MkdirAll(posterDir, 0755)
	s := &Service{
		srv:              srv,
		supervisor:       NewSupervisor(),
		posterDir:        posterDir,
		quit:             make(chan struct{}),
		syncedFolders:    LibraryFolders(),
		syncedFoldersSet: true,
		ctx:              ctx,
		cancel:           cancel,
	}

	s.client = NewClient(
		ResolveSocketPath(),
		s.handleWalldEvent,
		s.handleWalldStateChange,
	)
	s.supervisor.connected = s.client.IsConnected

	s.registerHandlers()
	s.client.Start()

	// Boot spawn only when the persisted config delegates
	if s.supervisor.IsAvailable() && walldWantedByConfig() {
		go func() {
			select {
			case <-s.quit:
				return
			case <-time.After(500 * time.Millisecond):
			}
			// Close may have raced the sleep; never spawn after shutdown.
			select {
			case <-s.quit:
				return
			default:
			}
			_ = s.supervisor.EnsureRunning(s.client.IsConnected())
			s.client.Nudge()
		}()
	}

	return s
}

// Close gracefully stops the client and supervisor.
func (s *Service) Close() {
	s.closeOnce.Do(func() {
		s.stopScanTimer()
		s.cancelIndexSession()
		close(s.quit)
		if s.cancel != nil {
			s.cancel()
		}
		if s.client != nil {
			_ = s.client.Close()
		}
		if s.supervisor != nil {
			s.supervisor.Stop()
		}
	})
}

// waitConnected polls for the walld socket
// Each tick nudges the client's 2s reconnect poll so
// the fresh socket is picked up immediately.
func (s *Service) waitConnected(timeout time.Duration) bool {
	deadline := time.After(timeout)
	for {
		if s.client.IsConnected() {
			return true
		}
		s.client.Nudge()
		select {
		case <-s.quit:
			return false
		case <-deadline:
			return false
		case <-time.After(50 * time.Millisecond):
		}
	}
}

// walldWantedByConfig reports whether the persisted wallpaper needs a resident
// walld at boot
func walldWantedByConfig() bool {
	cfg, err := readMatusConfig()
	if err != nil {
		return false
	}
	return walldWanted(cfg)
}

func (s *Service) handleWalldEvent(ev Event) {
	logger.Debugf("SKWD", "Walld event: %s", ev.Event)

	// Broadcast generic passthrough event to Quickshell clients
	eventPayload := map[string]any{
		"event": ev.Event,
		"data":  ev.Data,
	}
	s.srv.Broadcast("skwd_event", eventPayload)

	// Broadcast specific high-value event types directly
	switch ev.Event {
	case "skwd.wall.applied":
		s.srv.Broadcast("skwd_wall_applied", ev.Data)
	case "skwd.wall.apply_result":
		s.srv.Broadcast("skwd_wall_apply_result", ev.Data)
	case "skwd.wall.outputs_changed":
		s.srv.Broadcast("skwd_outputs_changed", ev.Data)
	case "skwd.wall.playback":
		s.srv.Broadcast("skwd_playback_changed", ev.Data)
	case "skwd.wall.thumbnail_updated":
		s.handleWalldThumbnailUpdated(ev.Data)
	case "skwd.wall.scan_done":
		s.handleWalldScanDone(ev.Data)
	}
}

func (s *Service) handleWalldStateChange(connected bool) {
	status := map[string]any{
		"available":    s.supervisor.IsAvailable(),
		"running":      s.supervisor.IsRunning() || connected,
		"connected":    connected,
		"steam_helper": SteamHelperAvailable(),
		"transitions":  GetTransitionsCatalog(),
	}
	s.srv.Broadcast("skwd_status", status)

	if connected {
		go s.Reconcile()
		go func() {
			if err := s.refreshThumbIndex(); err != nil {
				logger.Debugf("SKWD", "Initial wall.list refresh failed: %v", err)
			}
		}()
	}
}

func (s *Service) registerHandlers() {
	s.srv.RegisterHandler("skwd_apply", s.handleApply)
	s.srv.RegisterHandler("skwd_set_paused", s.handleSetPaused)
	s.srv.RegisterHandler("skwd_battery", s.handleBattery)
	s.srv.RegisterHandler("skwd_stop", s.handleStop)
	s.srv.RegisterHandler("skwd_shutdown", s.handleShutdown)
	s.srv.RegisterHandler("skwd_resume", s.handleResume)
	s.srv.RegisterHandler("skwd_status", s.handleStatus)
	s.srv.RegisterHandler("skwd_transitions", s.handleTransitions)
	s.srv.RegisterHandler("skwd_we_list", s.handleWEList)
	s.srv.RegisterHandler("skwd_we_search", s.handleWESearch)
	s.srv.RegisterHandler("skwd_we_inventory", s.handleWEInventory)
	s.srv.RegisterHandler("skwd_we_subscribe", s.handleWESubscribe)
	s.srv.RegisterHandler("skwd_we_unsubscribe", s.handleWEUnsubscribe)
	s.srv.RegisterHandler("skwd_sync_folders", s.handleSyncFolders)
	s.srv.RegisterHandler("skwd_thumb_index", s.handleThumbIndex)
	s.srv.RegisterHandler("ensure_thumb", s.handleEnsureThumb)
	s.srv.RegisterHandler("ensure_poster", s.handleEnsurePoster)
}

func (s *Service) handleWEList(client net.Conn, raw []byte) error {
	rawCopy := append([]byte(nil), raw...)
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		var req struct {
			Dir string `json:"dir"`
		}
		_ = json.Unmarshal(rawCopy, &req)

		workshopDir := DefaultWorkshopDir()
		if req.Dir != "" {
			resolved, ok := ResolveWorkshopDir(req.Dir)
			if !ok {
				_ = s.srv.ReplyWithID(client, reqID, "skwd_we_list_reply", map[string]any{
					"ok":    false,
					"error": "invalid workshop directory: must contain steamapps/workshop/content/431960",
					"items": []WEItem{},
					"dir":   req.Dir,
				})
				return
			}
			workshopDir = resolved
		}

		items := ScanWEItems(workshopDir)
		if items == nil {
			items = make([]WEItem, 0)
		}
		_ = s.srv.ReplyWithID(client, reqID, "skwd_we_list_reply", map[string]any{
			"ok":    true,
			"items": items,
			"dir":   workshopDir,
		})
	})
	return nil
}

// handleWESearch proxies a workshop search through the skwd-steam helper and
// annotates results with local subscription/install state.
func (s *Service) handleWESearch(client net.Conn, raw []byte) error {
	rawCopy := append([]byte(nil), raw...)
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		var req struct {
			Query        string   `json:"query"`
			QueryType    int      `json:"query_type"`
			Days         int      `json:"days"`
			Page         int      `json:"page"`
			Tags         []string `json:"tags"`
			ExcludedTags []string `json:"excluded_tags"`
		}
		_ = json.Unmarshal(rawCopy, &req)
		if req.Page < 1 {
			req.Page = 1
		}

		if !SteamHelperAvailable() {
			_ = s.srv.ReplyWithID(client, reqID, "skwd_we_search_reply", map[string]any{
				"ok":    false,
				"page":  req.Page,
				"items": []SteamSearchItem{},
				"error": errMissingSteamworks,
			})
			return
		}

		items, err := steamSearch(req.Query, req.QueryType, req.Days, req.Page, req.Tags, req.ExcludedTags)
		if err != nil {
			logger.Warnf("SKWD", "Workshop search failed: %v", err)
			_ = s.srv.ReplyWithID(client, reqID, "skwd_we_search_reply", map[string]any{
				"ok":    false,
				"page":  req.Page,
				"items": []SteamSearchItem{},
				"error": err.Error(),
			})
			return
		}
		if items == nil {
			items = []SteamSearchItem{}
		}

		// Best-effort inventory probe: annotate subscribed/installed flags so
		// the UI can badge results without a second round-trip.
		ids := make([]string, 0, len(items))
		for _, item := range items {
			ids = append(ids, item.ID)
		}
		if len(ids) > 0 {
			if inv, invErr := steamInventory(ids); invErr == nil {
				subscribed := make(map[string]bool, len(inv.Subscribed))
				for _, id := range inv.Subscribed {
					subscribed[id] = true
				}
				for i := range items {
					items[i].Subscribed = subscribed[items[i].ID]
					_, items[i].Installed = inv.Installed[items[i].ID]
				}
			} else {
				logger.Debugf("SKWD", "Workshop inventory probe failed: %v", invErr)
			}
		}

		_ = s.srv.ReplyWithID(client, reqID, "skwd_we_search_reply", map[string]any{
			"ok":    true,
			"page":  req.Page,
			"items": items,
		})
	})
	return nil
}

// handleWEInventory returns the account's subscribed workshop ids.
func (s *Service) handleWEInventory(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		if !SteamHelperAvailable() {
			_ = s.srv.ReplyWithID(client, reqID, "skwd_we_inventory_reply", map[string]any{
				"ok":         false,
				"subscribed": []string{},
				"error":      errMissingSteamworks,
			})
			return
		}
		inv, err := steamInventory(nil)
		if err != nil {
			logger.Warnf("SKWD", "Workshop inventory failed: %v", err)
			_ = s.srv.ReplyWithID(client, reqID, "skwd_we_inventory_reply", map[string]any{
				"ok":         false,
				"subscribed": []string{},
				"error":      err.Error(),
			})
			return
		}
		_ = s.srv.ReplyWithID(client, reqID, "skwd_we_inventory_reply", map[string]any{
			"ok":         true,
			"account":    inv.Account,
			"subscribed": inv.Subscribed,
		})
	})
	return nil
}

// handleWESubscribe subscribes to and downloads one workshop item. Progress
// streams as skwd_we_download broadcasts; the final reply reports completion.
func (s *Service) handleWESubscribe(client net.Conn, raw []byte) error {
	var req struct {
		ID string `json:"id"`
	}
	if err := json.Unmarshal(raw, &req); err != nil || !isNumeric(req.ID) {
		_ = s.srv.Reply(client, "skwd_we_subscribe_reply", map[string]any{
			"ok":    false,
			"id":    req.ID,
			"error": "a numeric workshop id is required",
		})
		return nil
	}

	if !SteamHelperAvailable() {
		_ = s.srv.Reply(client, "skwd_we_subscribe_reply", map[string]any{
			"ok":    false,
			"id":    req.ID,
			"error": errMissingSteamworks,
		})
		return nil
	}

	if !s.enqueueSteamSubscribe(req.ID) {
		_ = s.srv.Reply(client, "skwd_we_subscribe_reply", map[string]any{
			"ok":     false,
			"id":     req.ID,
			"status": "in_flight",
			"error":  "a download for this item is already running",
		})
		return nil
	}

	_ = s.srv.Reply(client, "skwd_we_subscribe_reply", map[string]any{
		"ok":     true,
		"id":     req.ID,
		"status": "started",
	})
	return nil
}

// handleWEUnsubscribe removes a workshop subscription.
func (s *Service) handleWEUnsubscribe(client net.Conn, raw []byte) error {
	var req struct {
		ID string `json:"id"`
	}
	_ = json.Unmarshal(raw, &req)
	reqID := server.RequestID(raw)

	s.srv.Go(func() {
		if !isNumeric(req.ID) {
			_ = s.srv.ReplyWithID(client, reqID, "skwd_we_unsubscribe_reply", map[string]any{
				"ok":    false,
				"id":    req.ID,
				"error": "a numeric workshop id is required",
			})
			return
		}
		if err := steamUnsubscribe(req.ID); err != nil {
			logger.Warnf("SKWD", "Workshop unsubscribe %s failed: %v", req.ID, err)
			_ = s.srv.ReplyWithID(client, reqID, "skwd_we_unsubscribe_reply", map[string]any{
				"ok":    false,
				"id":    req.ID,
				"error": err.Error(),
			})
			return
		}
		logger.Infof("SKWD", "Workshop item %s unsubscribed", req.ID)
		s.srv.Broadcast("skwd_we_download", map[string]any{
			"id":       req.ID,
			"status":   "unsubscribed",
			"progress": 1.0,
			"message":  "",
			"folder":   "",
		})
		_ = s.srv.ReplyWithID(client, reqID, "skwd_we_unsubscribe_reply", map[string]any{
			"ok": true,
			"id": req.ID,
		})
	})
	return nil
}

// handleBattery records the shell-reported power state and swaps walld's
// scene-policy environment when the running walld was spawned under the other
// power source. Only WE scene wallpapers are affected (scene-only env keys).
// refresh (settings toggle) restarts even without a power flip so the new
// policy applies immediately — bypassing the paused gate too, since the user
// explicitly asked for it; a paused wall just blinks to its poster and
// re-freezes after the re-apply.
func (s *Service) handleBattery(client net.Conn, raw []byte) error {
	var req struct {
		OnBattery bool `json:"on_battery"`
		Paused    bool `json:"paused"`
		Refresh   bool `json:"refresh"`
	}
	if err := json.Unmarshal(raw, &req); err != nil {
		_ = s.srv.Reply(client, "skwd_battery_reply", map[string]any{
			"ok":    false,
			"error": "invalid json payload",
		})
		return err
	}

	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		s.supervisor.SetBatteryMode(req.OnBattery)
		// Sync the particles config regardless of gating — a later walld spawn
		// or scene apply must read the current toggle, not a stale write.
		EnsureSkwdConfig(s.supervisor.batteryMode())

		if !s.client.IsConnected() || !s.supervisor.IsAvailable() ||
			!walldWantedByConfig() || !currentWEScene() ||
			(!req.Refresh && (req.Paused || !s.supervisor.SceneEnvStale())) {
			_ = s.srv.ReplyWithID(client, reqID, "skwd_battery_reply", map[string]any{
				"ok": true,
			})
			return
		}

		mode := "battery"
		if !req.OnBattery {
			mode = "AC"
		}
		logger.Infof("SKWD", "Scene policy changed (%s); restarting walld", mode)
		s.supervisor.Restart()
		s.client.Nudge()
		_ = s.srv.ReplyWithID(client, reqID, "skwd_battery_reply", map[string]any{
			"ok":      true,
			"battery": req.OnBattery,
			"restart": true,
		})
	})
	return nil
}

// currentWEScene reports whether the persisted wallpaper is a Wallpaper Engine
// scene item — the only media kind the battery scene-policy env affects.
func currentWEScene() bool {
	cfg, err := readMatusConfig()
	if err != nil {
		return false
	}
	path := cleanPath(cfg.Wallpaper.Path)
	if wallpaperType(path) != wallKindWE {
		return false
	}
	workshopDir := DefaultWorkshopDir()
	if resolved, ok := ResolveWorkshopDir(cfg.Wallpaper.WeWorkshopDir); ok {
		workshopDir = resolved
	}
	if id := ExtractWeID(path); id != "" {
		path = filepath.Join(workshopDir, id)
	}
	return WEProjectType(path) == "scene"
}

func (s *Service) handleApply(client net.Conn, raw []byte) error {
	rawCopy := append([]byte(nil), raw...)
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		var req applyParams
		if err := json.Unmarshal(rawCopy, &req); err != nil {
			_ = s.srv.ReplyWithID(client, reqID, "skwd_apply_reply", map[string]any{
				"ok":    false,
				"error": "invalid json payload",
			})
			return
		}

		req.Path = cleanPath(req.Path)
		if req.Path == "" && req.WeID != "" {
			req.Path = "we:" + req.WeID
		}
		if req.Path == "" {
			_ = s.srv.ReplyWithID(client, reqID, "skwd_apply_reply", map[string]any{
				"ok":    false,
				"error": "path is required",
			})
			return
		}

		output := req.Output
		if output == "" {
			output = "*"
		}

		mute := true
		if req.Mute != nil {
			mute = *req.Mute
		}

		noTransition := true
		if req.NoTransition != nil {
			noTransition = *req.NoTransition
		}

		s.lastApplyMu.Lock()
		s.lastApplyPath = req.Path
		s.lastApplyAt = time.Now()
		s.lastApplyMu.Unlock()

		s.cancelIndexSession()
		s.supervisor.Resume()
		s.client.SetPaused(false)

		if s.supervisor.IsAvailable() && !s.client.IsConnected() {
			_ = s.supervisor.EnsureRunning(false)
			s.waitConnected(walldBootTimeout)
		}

		// Prepare wall.apply request for walld
		wType := wallpaperType(req.Path)
		if wType == wallKindWE {
			EnsureSkwdConfig(s.supervisor.batteryMode())
		}
		walldParams := map[string]any{
			"type":          wType,
			"path":          req.Path,
			"output":        output,
			"mute":          mute,
			"no_transition": noTransition,
			"notify":        false,
		}
		if wType == wallKindWE {
			weID := req.WeID
			if weID == "" {
				weID = ExtractWeID(req.Path)
			}
			walldParams["we_id"] = weID
		}
		if req.Transition != nil {
			walldParams["transition"] = *req.Transition
		}
		if req.TransitionShader != "" {
			walldParams["transition_shader"] = req.TransitionShader
		}

		ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()

		result, err := s.client.Call(ctx, "wall.apply", walldParams)
		if err != nil {
			logger.Warnf("SKWD", "wall.apply failed: %v", err)
			s.lastApplyMu.Lock()
			s.lastApplyPath = ""
			s.lastApplyAt = time.Time{}
			s.lastApplyMu.Unlock()
			_ = s.srv.ReplyWithID(client, reqID, "skwd_apply_reply", map[string]any{
				"ok":    false,
				"error": err.Error(),
			})
			return
		}

		s.lastApplyMu.Lock()
		s.lastApplyAt = time.Now()
		s.lastApplyMu.Unlock()

		// Playback state is owned by the shell: QML sends wall.set_paused for
		// lock/screen-off/eco transitions. Unpausing here
		// would defeat that gating on every re-apply/reconcile.

		_ = s.srv.ReplyWithID(client, reqID, "skwd_apply_reply", map[string]any{
			"ok":     true,
			"result": result,
		})
	})
	return nil
}

func (s *Service) handleSetPaused(client net.Conn, raw []byte) error {
	rawCopy := append([]byte(nil), raw...)
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		var req setPausedParams
		if err := json.Unmarshal(rawCopy, &req); err != nil {
			_ = s.srv.ReplyWithID(client, reqID, "skwd_set_paused_reply", map[string]any{
				"ok":    false,
				"error": "invalid json payload",
			})
			return
		}

		output := req.Output
		if output == "" {
			output = "*"
		}

		walldParams := map[string]any{
			"paused": req.Paused,
			"output": output,
		}

		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
		defer cancel()

		result, err := s.client.Call(ctx, "wall.set_paused", walldParams)
		if err != nil {
			logger.Warnf("SKWD", "wall.set_paused failed: %v", err)
			_ = s.srv.ReplyWithID(client, reqID, "skwd_set_paused_reply", map[string]any{
				"ok":    false,
				"error": err.Error(),
			})
			return
		}

		_ = s.srv.ReplyWithID(client, reqID, "skwd_set_paused_reply", map[string]any{
			"ok":     true,
			"result": result,
		})
	})
	return nil
}

// handleStop pauses playback only, walld-stays-warm handoff.
// eg the shell's launcher previews pause via skwd_set_paused instead.
func (s *Service) handleStop(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		if s.client.IsConnected() {
			ctx, cancel := context.WithTimeout(context.Background(), 1*time.Second)
			defer cancel()
			_, _ = s.client.Call(ctx, "wall.set_paused", map[string]any{
				"paused": true,
				"output": "*",
			})
		}
		_ = s.srv.ReplyWithID(client, reqID, "skwd_stop_reply", map[string]any{
			"ok": true,
		})
	})
	return nil
}

// handleShutdown fully unloads walld (Game Mode / wallpaper-disable)
func (s *Service) handleShutdown(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		if s.isIndexSessionActive() {
			logger.Debugf("SKWD", "Shutdown deferred: index-only session active")
			_ = s.srv.ReplyWithID(client, reqID, "skwd_shutdown_reply", map[string]any{
				"ok": true,
			})
			return
		}
		s.client.SetPaused(true)
		s.supervisor.StopTemporarily()
		logger.Infof("SKWD", "Walld unloaded by shell (VRAM reclaimed)")
		_ = s.srv.ReplyWithID(client, reqID, "skwd_shutdown_reply", map[string]any{
			"ok": true,
		})
	})
	return nil
}

// handleResume clears an unload and brings walld back
func (s *Service) handleResume(client net.Conn, _ []byte) error {
	s.supervisor.Resume()
	s.client.SetPaused(false)
	if !s.client.IsConnected() {
		go func() {
			_ = s.supervisor.EnsureRunning(false)
			s.client.Nudge()
		}()
	}
	return s.srv.Reply(client, "skwd_resume_reply", map[string]any{
		"ok": true,
	})
}

func (s *Service) handleStatus(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		outputs := json.RawMessage("[]")
		if s.client.IsConnected() {
			ctx, cancel := context.WithTimeout(context.Background(), 1*time.Second)
			defer cancel()
			if out, err := s.client.Call(ctx, "wall.outputs", map[string]any{}); err == nil {
				var wrapper struct {
					Outputs json.RawMessage `json:"outputs"`
				}
				if err := json.Unmarshal(out, &wrapper); err == nil && len(wrapper.Outputs) > 0 {
					outputs = wrapper.Outputs
				} else if len(out) > 0 && out[0] == '[' {
					outputs = out
				}
			}
		}

		status := map[string]any{
			"available":    s.supervisor.IsAvailable(),
			"running":      s.supervisor.IsRunning() || s.client.IsConnected(),
			"connected":    s.client.IsConnected(),
			"outputs":      outputs,
			"steam_helper": SteamHelperAvailable(),
			"transitions":  GetTransitionsCatalog(),
		}

		_ = s.srv.ReplyWithID(client, reqID, "skwd_status", status)
	})
	return nil
}

func (s *Service) handleTransitions(client net.Conn, _ []byte) error {
	return s.srv.Reply(client, "skwd_transitions_reply", map[string]any{
		"ok":          true,
		"transitions": GetTransitionsCatalog(),
	})
}

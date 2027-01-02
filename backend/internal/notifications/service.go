package notifications

import (
	"fmt"
	"net"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"

	"github.com/godbus/dbus/v5"

	"matus/internal/logger"
	"matus/internal/server"
)

const (
	maxActiveNotifications = 50
	orphanSweepDebounce    = 10 * time.Second
)

// Service owns org.freedesktop.Notifications, caches images, persists history,
// and bridges notification state over matus.sock.
type Service struct {
	srv      *server.Server
	store    *Store
	imgCache *ImageCache

	dbusMu   sync.Mutex
	dbusConn *dbus.Conn

	mu         sync.Mutex
	nextID     uint32
	historySeq uint64
	active     []*Notification
	sweepTimer *time.Timer
	closed     bool
}

// New creates and starts the notification subsystem on srv.
func New(srv *server.Server) *Service {
	cacheBase := xdgCacheDir()
	imgDir := filepath.Join(cacheBase, "matushell", "notif-images")
	historyPath := filepath.Join(cacheBase, "matushell", "notification_history.json")
	return newWithPaths(srv, imgDir, historyPath, true)
}

func newWithPaths(srv *server.Server, imgDir, historyPath string, connectDBus bool) *Service {
	s := &Service{
		srv:      srv,
		store:    NewStore(historyPath, DefaultMaxPerGroup, DefaultMaxTotal),
		imgCache: NewImageCache(imgDir),
		nextID:   1,
		active:   []*Notification{},
	}

	s.registerHandlers()

	if connectDBus {
		if err := s.startDBus(); err != nil {
			logger.Errorf("Notifications", "Failed to start DBus notification server: %v", err)
		}
	}

	// Clean up any stale image files left from previous sessions.
	s.scheduleOrphanSweep()
	return s
}

func xdgCacheDir() string {
	if dir := strings.TrimSpace(os.Getenv("XDG_CACHE_HOME")); dir != "" {
		return dir
	}
	home, err := os.UserHomeDir()
	if err != nil {
		return "/tmp"
	}
	return filepath.Join(home, ".cache")
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("notif_sync", func(conn net.Conn, _ []byte) error {
		s.srv.Go(func() {
			s.handleSync(conn)
		})
		return nil
	})

	server.HandleJSON(s.srv, "notif_dismiss", func(_ net.Conn, req struct {
		ID uint32 `json:"id"`
	}) error {
		s.srv.Go(func() {
			s.Dismiss(req.ID)
		})
		return nil
	})

	server.HandleJSON(s.srv, "notif_expire", func(_ net.Conn, req struct {
		ID uint32 `json:"id"`
	}) error {
		s.srv.Go(func() {
			s.Expire(req.ID)
		})
		return nil
	})

	s.srv.RegisterHandler("notif_clear_all", func(_ net.Conn, _ []byte) error {
		s.srv.Go(func() {
			s.ClearAll()
		})
		return nil
	})

	server.HandleJSON(s.srv, "notif_invoke_action", func(_ net.Conn, req struct {
		ID        uint32 `json:"id"`
		ActionKey string `json:"actionKey"`
	}) error {
		s.srv.Go(func() {
			s.InvokeAction(req.ID, req.ActionKey)
		})
		return nil
	})

	server.HandleJSON(s.srv, "notif_history_remove", func(_ net.Conn, req struct {
		NotifIDs []string `json:"notifIds"`
	}) error {
		s.srv.Go(func() {
			if s.store.Remove(req.NotifIDs) {
				s.scheduleOrphanSweep()
				s.broadcastHistory()
			}
		})
		return nil
	})

	s.srv.RegisterHandler("notif_history_clear", func(_ net.Conn, _ []byte) error {
		s.srv.Go(func() {
			if s.store.Clear() {
				s.scheduleOrphanSweep()
				s.broadcastHistory()
			}
		})
		return nil
	})
}

func (s *Service) handleSync(conn net.Conn) {
	s.mu.Lock()
	activeCopy := make([]Notification, len(s.active))
	for i, n := range s.active {
		activeCopy[i] = *n
	}
	s.mu.Unlock()

	history := s.store.List()
	_ = s.srv.Reply(conn, "notif_state", map[string]any{
		"notifications": activeCopy,
		"history":       history,
	})
}

func (s *Service) handleNotify(
	appName string,
	replacesID uint32,
	appIcon string,
	summary string,
	body string,
	rawActions []string,
	hints map[string]dbus.Variant,
	expireTimeout int32,
) uint32 {
	now := time.Now().UnixMilli()
	urgency := hintUrgency(hints)
	transient := hintBool(hints, "transient")
	resident := hintBool(hints, "resident")
	hasActionIcons := hintBool(hints, "action-icons")
	desktopEntry := hintString(hints, "desktop-entry")
	actions := parseActions(rawActions)

	cachedImage := s.resolveAndCacheImage(hints, appIcon)

	s.mu.Lock()
	var id uint32
	replaced := false
	if replacesID > 0 {
		id = replacesID
		if id >= s.nextID {
			s.nextID = id + 1
		}
		for i, existing := range s.active {
			if existing.ID == id {
				s.active = append(s.active[:i], s.active[i+1:]...)
				replaced = true
				break
			}
		}
	} else {
		id = s.nextID
		s.nextID++
	}

	notif := &Notification{
		ID:             id,
		AppName:        appName,
		AppIcon:        appIcon,
		Summary:        summary,
		Body:           body,
		Image:          cachedImage,
		Urgency:        urgency,
		ExpireTimeout:  expireTimeout,
		Actions:        actions,
		HasActionIcons: hasActionIcons,
		Resident:       resident,
		Transient:      transient,
		DesktopEntry:   desktopEntry,
		CreatedAt:      now,
	}

	s.active = append([]*Notification{notif}, s.active...)
	var evictedActive []uint32
	for len(s.active) > maxActiveNotifications {
		last := s.active[len(s.active)-1]
		s.active = s.active[:len(s.active)-1]
		evictedActive = append(evictedActive, last.ID)
	}

	s.historySeq++
	seq := s.historySeq
	notifCopy := *notif
	s.mu.Unlock()

	for _, evID := range evictedActive {
		s.emitNotificationClosed(evID, CloseReasonUndefined)
	}

	var histEntry *HistoryEntry
	var historyEvicted bool
	if !transient {
		displayApp := appName
		if displayApp == "" {
			displayApp = "Unknown"
		}
		entry := HistoryEntry{
			NotifID:        fmt.Sprintf("h%d_%d", now, seq),
			Summary:        summary,
			Body:           body,
			AppName:        appName,
			AppIcon:        appIcon,
			Image:          cachedImage,
			Urgency:        urgency,
			Timestamp:      now,
			DisplayAppName: displayApp,
			DesktopEntry:   desktopEntry,
			Actions:        []Action{},
		}
		historyEvicted = s.store.Add(entry)
		histEntry = &entry
		if historyEvicted {
			s.scheduleOrphanSweep()
		}
	}

	if s.srv != nil {
		payload := map[string]any{
			"notification": notifCopy,
			"replaced":     replaced,
		}
		if histEntry != nil {
			payload["historyEntry"] = histEntry
		}
		if historyEvicted {
			payload["history"] = s.store.List()
		}
		s.srv.Broadcast("notif_added", payload)
	}

	return id
}

func (s *Service) resolveAndCacheImage(hints map[string]dbus.Variant, appIcon string) string {
	// 1. FreeDesktop image-data / image_data hint
	if imgHint := hintImageData(hints, "image-data", "image_data"); imgHint != nil {
		if url, err := s.imgCache.CacheHintImage(imgHint); err == nil && url != "" {
			return url
		} else if err != nil {
			logger.Warnf("Notifications", "failed to cache image-data hint: %v", err)
		}
	}

	// 2. FreeDesktop image-path / image_path hint
	if imgPath := hintString(hints, "image-path", "image_path"); imgPath != "" {
		if isLocalPath(imgPath) {
			if url, err := s.imgCache.CacheFileImage(imgPath); err == nil && url != "" {
				return url
			}
		}
	}

	// 3. app_icon if it is a file path
	if isLocalPath(appIcon) {
		if url, err := s.imgCache.CacheFileImage(appIcon); err == nil && url != "" {
			return url
		}
	}

	// 4. Deprecated icon_data hint fallback
	if imgHint := hintImageData(hints, "icon_data"); imgHint != nil {
		if url, err := s.imgCache.CacheHintImage(imgHint); err == nil && url != "" {
			return url
		}
	}

	return ""
}

func isLocalPath(s string) bool {
	return strings.HasPrefix(s, "/") || strings.HasPrefix(s, "file://")
}

func (s *Service) handleCloseFromDBus(id uint32) {
	if s.removeActive(id) {
		s.emitNotificationClosed(id, CloseReasonClosedByApp)
		if s.srv != nil {
			s.srv.Broadcast("notif_closed", map[string]any{"id": id})
		}
	}
}

// Dismiss closes an active notification by user action.
func (s *Service) Dismiss(id uint32) {
	if s.removeActive(id) {
		s.emitNotificationClosed(id, CloseReasonDismissed)
		if s.srv != nil {
			s.srv.Broadcast("notif_closed", map[string]any{"id": id})
		}
	}
}

// Expire closes an active notification due to timeout.
func (s *Service) Expire(id uint32) {
	if s.removeActive(id) {
		s.emitNotificationClosed(id, CloseReasonExpired)
		if s.srv != nil {
			s.srv.Broadcast("notif_closed", map[string]any{"id": id})
		}
	}
}

// ClearAll dismisses all active notifications.
func (s *Service) ClearAll() {
	s.mu.Lock()
	old := s.active
	s.active = []*Notification{}
	s.mu.Unlock()

	for _, n := range old {
		s.emitNotificationClosed(n.ID, CloseReasonDismissed)
	}
	if s.srv != nil {
		s.srv.Broadcast("notif_cleared_all", map[string]any{})
	}
}

// InvokeAction emits ActionInvoked on DBus and dismisses non-resident notifications.
func (s *Service) InvokeAction(id uint32, actionKey string) {
	s.mu.Lock()
	resident := false
	found := false
	for _, n := range s.active {
		if n.ID == id {
			found = true
			resident = n.Resident
			break
		}
	}
	s.mu.Unlock()

	s.emitActionInvoked(id, actionKey)
	if found && !resident {
		s.Dismiss(id)
	}
}

func (s *Service) removeActive(id uint32) bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	for i, n := range s.active {
		if n.ID == id {
			s.active = append(s.active[:i], s.active[i+1:]...)
			return true
		}
	}
	return false
}

func (s *Service) broadcastHistory() {
	if s.srv == nil {
		return
	}
	s.srv.Broadcast("notif_history_updated", map[string]any{
		"history": s.store.List(),
	})
}

func (s *Service) scheduleOrphanSweep() {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.closed {
		return
	}
	if s.sweepTimer != nil {
		s.sweepTimer.Reset(orphanSweepDebounce)
		return
	}
	s.sweepTimer = time.AfterFunc(orphanSweepDebounce, func() {
		s.runOrphanSweep()
	})
}

func (s *Service) runOrphanSweep() {
	keep := make(map[string]struct{})

	s.mu.Lock()
	for _, n := range s.active {
		if name := s.imgCache.FilenameFromURL(n.Image); name != "" {
			keep[name] = struct{}{}
		}
	}
	s.mu.Unlock()

	for _, e := range s.store.List() {
		if name := s.imgCache.FilenameFromURL(e.Image); name != "" {
			keep[name] = struct{}{}
		}
	}

	if removed := s.imgCache.SweepOrphans(keep); removed > 0 {
		logger.Debugf("Notifications", "Swept %d orphan notification images", removed)
	}
}

// Close releases DBus ownership, flushes history, and stops background timers.
func (s *Service) Close() {
	s.mu.Lock()
	s.closed = true
	if s.sweepTimer != nil {
		s.sweepTimer.Stop()
		s.sweepTimer = nil
	}
	s.mu.Unlock()

	s.dbusMu.Lock()
	conn := s.dbusConn
	s.dbusConn = nil
	s.dbusMu.Unlock()
	if conn != nil {
		_, _ = conn.ReleaseName(dbusName)
		_ = conn.Close()
	}

	s.store.Close()
}

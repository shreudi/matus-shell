package monitors

import (
	"bufio"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"strconv"
	"strings"
	"sync"
	"time"

	"matus/internal/hyprland"
	"matus/internal/logger"
	"matus/internal/server"
)

const (
	confirmDuration  = 15
	eventDebounce    = 250 * time.Millisecond
	reconnectBackoff = 2 * time.Second
)

// Backend abstracts Hyprland socket operations and override persistence for testing.
type Backend struct {
	Query      func(cmd string) ([]byte, error)
	EventPath  func() (string, error)
	OverrideAt string
	Now        func() time.Time
}

func defaultBackend() Backend {
	return Backend{
		Query:      hyprland.Query,
		EventPath:  hyprland.EventSocketPath,
		OverrideAt: defaultOverridePath(),
		Now:        time.Now,
	}
}

// Service manages Hyprland monitor discovery, live draft apply, 15s revert
// guard, and persistent shell-override.lua writes over the daemon IPC socket.
type Service struct {
	srv     *server.Server
	backend Backend

	mu        sync.Mutex
	closed    bool
	overrides map[string]MonitorSpec
	pending   bool
	before    map[string]MonitorSpec
	tried     map[string]MonitorSpec
	seconds   int
	tickStop  chan struct{}
	debounce  *time.Timer

	stopCh chan struct{}
	wg     sync.WaitGroup
}

// New creates the monitors service, registers IPC handlers, and starts the
// Hyprland event socket listener.
func New(srv *server.Server) *Service {
	return newWithBackend(srv, defaultBackend(), true)
}

func newWithBackend(srv *server.Server, b Backend, watchEvents bool) *Service {
	if b.Query == nil {
		b.Query = hyprland.Query
	}
	if b.EventPath == nil {
		b.EventPath = hyprland.EventSocketPath
	}
	if b.Now == nil {
		b.Now = time.Now
	}

	overrides, err := readOverrides(b.OverrideAt)
	if err != nil {
		logger.Warnf("Monitors", "Failed to read shell-override.lua: %v", err)
		overrides = map[string]MonitorSpec{}
	}

	s := &Service{
		srv:       srv,
		backend:   b,
		overrides: overrides,
		stopCh:    make(chan struct{}),
	}

	if srv != nil {
		srv.RegisterHandler("get_monitors", s.handleGet)
		srv.RegisterHandler("apply_monitors", s.handleApply)
		srv.RegisterHandler("confirm_monitors", s.handleConfirm)
		srv.RegisterHandler("revert_monitors", s.handleRevert)
		srv.RegisterHandler("reset_monitor", s.handleResetMonitor)
		srv.RegisterHandler("reset_all_monitors", s.handleResetAll)
	}

	if watchEvents {
		s.wg.Add(1)
		go s.watchEventsLoop()
	}

	return s
}

// Close stops event watching and cancels any pending revert timer.
func (s *Service) Close() {
	s.mu.Lock()
	if s.closed {
		s.mu.Unlock()
		return
	}
	s.closed = true
	stopCh := s.stopCh
	if s.tickStop != nil {
		close(s.tickStop)
		s.tickStop = nil
	}
	if s.debounce != nil {
		s.debounce.Stop()
		s.debounce = nil
	}
	s.mu.Unlock()

	close(stopCh)
	s.wg.Wait()
}

func (s *Service) handleGet(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		state, err := s.ReadState()
		if err != nil {
			logger.Warnf("Monitors", "get_monitors failed: %v", err)
		}
		if err := s.srv.ReplyWithID(client, reqID, "monitors", state); err != nil {
			logger.Warnf("Monitors", "get_monitors reply failed: %v", err)
		}
		confirm := s.ConfirmState()
		if err := s.srv.Reply(client, "monitors_confirm", confirm); err != nil {
			logger.Warnf("Monitors", "get_monitors confirm reply failed: %v", err)
		}
	})
	return nil
}

type applyRequest struct {
	Specs []MonitorSpec `json:"specs"`
}

func (s *Service) handleApply(_ net.Conn, raw []byte) error {
	var req applyRequest
	if err := json.Unmarshal(raw, &req); err != nil {
		return fmt.Errorf("parse apply_monitors request: %w", err)
	}
	if len(req.Specs) == 0 {
		return errors.New("apply_monitors: empty specs")
	}

	s.srv.Go(func() {
		if err := s.Apply(req.Specs); err != nil {
			logger.Warnf("Monitors", "apply_monitors failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleConfirm(_ net.Conn, _ []byte) error {
	s.srv.Go(func() {
		if err := s.Confirm(); err != nil {
			logger.Warnf("Monitors", "confirm_monitors failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleRevert(_ net.Conn, _ []byte) error {
	s.srv.Go(func() {
		if err := s.Revert(); err != nil {
			logger.Warnf("Monitors", "revert_monitors failed: %v", err)
		}
	})
	return nil
}

type resetMonitorRequest struct {
	Name string `json:"name"`
}

func (s *Service) handleResetMonitor(_ net.Conn, raw []byte) error {
	var req resetMonitorRequest
	if err := json.Unmarshal(raw, &req); err != nil {
		return fmt.Errorf("parse reset_monitor request: %w", err)
	}
	name := strings.TrimSpace(req.Name)
	if name == "" {
		return errors.New("reset_monitor: empty name")
	}
	s.srv.Go(func() {
		if err := s.ResetMonitor(name); err != nil {
			logger.Warnf("Monitors", "reset_monitor %s failed: %v", name, err)
		}
	})
	return nil
}

func (s *Service) handleResetAll(_ net.Conn, _ []byte) error {
	s.srv.Go(func() {
		if err := s.ResetAll(); err != nil {
			logger.Warnf("Monitors", "reset_all_monitors failed: %v", err)
		}
	})
	return nil
}

// ReadState queries Hyprland for current monitors and MATUSHELL_OVERRIDE support.
func (s *Service) ReadState() (StatePayload, error) {
	supported := s.checkSupported()
	mons, err := s.queryMonitors()
	if err != nil {
		return StatePayload{Supported: supported, Monitors: []MonitorInfo{}}, err
	}
	return StatePayload{
		Supported: supported,
		Monitors:  mons,
	}, nil
}

// ConfirmState returns the current revert countdown state.
func (s *Service) ConfirmState() ConfirmPayload {
	s.mu.Lock()
	defer s.mu.Unlock()
	return ConfirmPayload{
		Active:      s.pending,
		SecondsLeft: s.seconds,
	}
}

func (s *Service) checkSupported() bool {
	resp, err := s.backend.Query("repl return tostring(MATUSHELL_OVERRIDE or 0)")
	if err != nil {
		return false
	}
	val, err := strconv.Atoi(strings.TrimSpace(string(resp)))
	return err == nil && val >= 1
}

func (s *Service) queryMonitors() ([]MonitorInfo, error) {
	resp, err := s.backend.Query("j/monitors all")
	if err != nil {
		return nil, fmt.Errorf("query j/monitors all: %w", err)
	}
	var rawList []hyprMonitorJSON
	if err := json.Unmarshal(resp, &rawList); err != nil {
		return nil, fmt.Errorf("parse j/monitors all: %w", err)
	}

	s.mu.Lock()
	overrides := cloneSpecs(s.overrides)
	s.mu.Unlock()

	out := make([]MonitorInfo, 0, len(rawList))
	for _, r := range rawList {
		var ov *MonitorSpec
		if spec, ok := overrides[r.Name]; ok {
			copied := cloneSpec(spec)
			ov = &copied
		}
		out = append(out, r.toMonitorInfo(ov))
	}
	return out, nil
}

// Apply snapshots current monitors (if not already pending), normalizes desktop
// origin to (0, 0), applies live over Hyprland socket, and starts the 15s revert timer.
func (s *Service) Apply(incoming []MonitorSpec) error {
	if !s.checkSupported() {
		return errors.New("MATUSHELL_OVERRIDE not active")
	}

	current, err := s.queryMonitors()
	if err != nil {
		return err
	}

	s.mu.Lock()
	wasPending := s.pending
	prevBefore := cloneSpecs(s.before)
	prevTried := cloneSpecs(s.tried)
	prevSeconds := s.seconds
	if !s.pending {
		before := make(map[string]MonitorSpec, len(current))
		for _, m := range current {
			spec := specFromInfo(m)
			if ov, ok := s.overrides[m.Name]; ok {
				if ov.Vrr != nil {
					v := *ov.Vrr
					spec.Vrr = &v
				}
				if ov.Bitdepth != nil {
					b := *ov.Bitdepth
					spec.Bitdepth = &b
				}
				if ov.CM != "" {
					spec.CM = ov.CM
				}
			}
			before[m.Name] = spec
		}
		s.before = before
		s.tried = make(map[string]MonitorSpec)
	}

	merged := make(map[string]MonitorSpec, len(current))
	for _, m := range current {
		merged[m.Name] = specFromInfo(m)
	}
	for _, req := range incoming {
		name := strings.TrimSpace(req.Output)
		if name == "" {
			continue
		}
		base, ok := merged[name]
		if !ok {
			logger.Warnf("Monitors", "Ignoring apply request for unknown monitor %q", name)
			continue
		}
		base.Output = name
		if req.Mode != "" {
			base.Mode = req.Mode
		}
		if req.Position != "" {
			base.Position = req.Position
		}
		if req.Scale != nil {
			v := round6(*req.Scale)
			base.Scale = &v
		}
		if req.Transform != nil {
			v := *req.Transform
			base.Transform = &v
		}
		if req.Disabled != nil {
			v := *req.Disabled
			base.Disabled = &v
		}
		if req.Mirror != nil {
			v := *req.Mirror
			base.Mirror = &v
		}
		if req.Vrr != nil {
			v := *req.Vrr
			base.Vrr = &v
		}
		if req.Bitdepth != nil {
			v := *req.Bitdepth
			base.Bitdepth = &v
		}
		if req.CM != "" {
			base.CM = req.CM
		}
		if req.SdrBrightness != nil {
			v := round2(*req.SdrBrightness)
			base.SdrBrightness = &v
		}
		if req.SdrSaturation != nil {
			v := round2(*req.SdrSaturation)
			base.SdrSaturation = &v
		}
		merged[name] = base
	}

	normalized := NormalizeOrigin(merged)
	toApply := make(map[string]MonitorSpec, len(normalized))
	for name, spec := range normalized {
		toApply[name] = cloneSpec(spec)
	}

	s.tried = cloneSpecs(toApply)
	s.pending = true
	s.seconds = confirmDuration

	if s.tickStop != nil {
		close(s.tickStop)
	}
	tickStop := make(chan struct{})
	s.tickStop = tickStop
	s.mu.Unlock()

	script := BuildEvalScript(toApply)
	if script != "" {
		if _, err := s.backend.Query("eval " + script); err != nil {
			s.mu.Lock()
			var resumeStop chan struct{}
			if s.tickStop == tickStop {
				close(s.tickStop)
				s.tickStop = nil
				s.pending = wasPending
				s.before = prevBefore
				s.tried = prevTried
				s.seconds = prevSeconds
				if wasPending && s.seconds > 0 && !s.closed {
					resumeStop = make(chan struct{})
					s.tickStop = resumeStop
					s.wg.Add(1)
				}
			}
			s.mu.Unlock()
			if resumeStop != nil {
				go s.runConfirmTimer(resumeStop)
			}
			return fmt.Errorf("apply eval: %w", err)
		}
	}

	s.broadcastConfirm(ConfirmPayload{Active: true, SecondsLeft: confirmDuration})
	s.broadcastState()

	s.mu.Lock()
	startTimer := !s.closed && s.tickStop == tickStop
	if startTimer {
		s.wg.Add(1)
	}
	s.mu.Unlock()
	if startTimer {
		go s.runConfirmTimer(tickStop)
	}
	return nil
}

func (s *Service) runConfirmTimer(stop chan struct{}) {
	defer s.wg.Done()
	ticker := time.NewTicker(time.Second)
	defer ticker.Stop()

	for {
		select {
		case <-stop:
			return
		case <-s.stopCh:
			return
		case <-ticker.C:
			s.mu.Lock()
			if !s.pending || s.tickStop != stop {
				s.mu.Unlock()
				return
			}
			s.seconds--
			left := s.seconds
			s.mu.Unlock()

			if left <= 0 {
				logger.Infof("Monitors", "Confirm timer expired; reverting monitors")
				_ = s.Revert()
				return
			}
			s.broadcastConfirm(ConfirmPayload{Active: true, SecondsLeft: left})
		}
	}
}

// Confirm cancels the revert timer, merges tried specs into managed overrides,
// atomically writes shell-override.lua, and triggers `reload config-only`.
func (s *Service) Confirm() error {
	s.mu.Lock()
	if !s.pending {
		s.mu.Unlock()
		return nil
	}
	next := cloneSpecs(s.overrides)
	for name, spec := range s.tried {
		next[name] = cloneSpec(spec)
	}
	s.mu.Unlock()

	content := SerializeOverrideLua(next)
	if err := writeAtomic(s.backend.OverrideAt, content); err != nil {
		return err
	}

	s.mu.Lock()
	if s.tickStop != nil {
		close(s.tickStop)
		s.tickStop = nil
	}
	s.overrides = next
	s.pending = false
	s.before = nil
	s.tried = nil
	s.seconds = 0
	s.mu.Unlock()

	if _, err := s.backend.Query("reload config-only"); err != nil {
		logger.Warnf("Monitors", "reload config-only failed: %v", err)
	}

	s.broadcastConfirm(ConfirmPayload{Active: false, SecondsLeft: 0})
	s.broadcastState()
	return nil
}

// Revert cancels the revert timer and restores the snapshotted monitor state live.
func (s *Service) Revert() error {
	s.mu.Lock()
	if !s.pending {
		s.mu.Unlock()
		return nil
	}
	if s.tickStop != nil {
		close(s.tickStop)
		s.tickStop = nil
	}
	before := cloneSpecs(s.before)
	s.pending = false
	s.before = nil
	s.tried = nil
	s.seconds = 0
	s.mu.Unlock()

	script := BuildEvalScript(before)
	if script != "" {
		if _, err := s.backend.Query("eval " + script); err != nil {
			logger.Warnf("Monitors", "revert eval failed: %v", err)
		}
	}

	s.broadcastConfirm(ConfirmPayload{Active: false, SecondsLeft: 0})
	s.broadcastState()
	return nil
}

// ResetMonitor removes a single monitor override from shell-override.lua and reloads Hyprland.
func (s *Service) ResetMonitor(name string) error {
	s.mu.Lock()
	next := cloneSpecs(s.overrides)
	s.mu.Unlock()
	delete(next, name)
	return s.resetWith(next, "reset_monitor")
}

// ResetAll removes all monitor overrides from shell-override.lua and reloads Hyprland.
func (s *Service) ResetAll() error {
	return s.resetWith(map[string]MonitorSpec{}, "reset_all_monitors")
}

func (s *Service) resetWith(next map[string]MonitorSpec, label string) error {
	s.mu.Lock()
	if s.tickStop != nil {
		close(s.tickStop)
		s.tickStop = nil
	}
	s.pending = false
	s.before = nil
	s.tried = nil
	s.seconds = 0
	s.mu.Unlock()

	if err := writeAtomic(s.backend.OverrideAt, SerializeOverrideLua(next)); err != nil {
		return err
	}

	s.mu.Lock()
	s.overrides = next
	s.mu.Unlock()

	if _, err := s.backend.Query("reload"); err != nil {
		logger.Warnf("Monitors", "reload after %s failed: %v", label, err)
	}

	s.broadcastConfirm(ConfirmPayload{Active: false, SecondsLeft: 0})
	s.broadcastState()
	return nil
}

func (s *Service) broadcastState() {
	if s.srv == nil {
		return
	}
	state, err := s.ReadState()
	if err != nil {
		logger.Warnf("Monitors", "Failed to read monitors for broadcast: %v", err)
	}
	s.srv.Broadcast("monitors", state)
}

func (s *Service) broadcastConfirm(payload ConfirmPayload) {
	if s.srv == nil {
		return
	}
	s.srv.Broadcast("monitors_confirm", payload)
}

func (s *Service) scheduleRefresh() {
	s.mu.Lock()
	if s.closed {
		s.mu.Unlock()
		return
	}
	if s.debounce != nil {
		s.debounce.Stop()
	}
	s.debounce = time.AfterFunc(eventDebounce, func() {
		s.mu.Lock()
		if s.closed {
			s.mu.Unlock()
			return
		}
		s.wg.Add(1)
		s.mu.Unlock()
		defer s.wg.Done()
		s.broadcastState()
	})
	s.mu.Unlock()
}

func (s *Service) watchEventsLoop() {
	defer s.wg.Done()

	for {
		select {
		case <-s.stopCh:
			return
		default:
		}

		eventPath, err := s.backend.EventPath()
		if err != nil {
			s.sleepOrStop(reconnectBackoff)
			continue
		}

		conn, err := net.DialTimeout("unix", eventPath, 2*time.Second)
		if err != nil {
			s.sleepOrStop(reconnectBackoff)
			continue
		}

		done := make(chan struct{})
		go func() {
			select {
			case <-s.stopCh:
				_ = conn.Close()
			case <-done:
			}
		}()

		scanner := bufio.NewScanner(conn)
		for scanner.Scan() {
			line := scanner.Text()
			if strings.HasPrefix(line, "monitoraddedv2>>") ||
				strings.HasPrefix(line, "monitorremovedv2>>") ||
				strings.HasPrefix(line, "configreloaded>>") {
				s.scheduleRefresh()
			}
		}
		close(done)
		_ = conn.Close()

		s.sleepOrStop(reconnectBackoff)
	}
}

func (s *Service) sleepOrStop(d time.Duration) {
	t := time.NewTimer(d)
	defer t.Stop()
	select {
	case <-s.stopCh:
	case <-t.C:
	}
}

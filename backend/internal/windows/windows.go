package windows

import (
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"net"
	"strconv"
	"strings"
	"sync"

	"matus/internal/hyprland"
	"matus/internal/hyproverride"
	"matus/internal/logger"
	"matus/internal/server"
)

// Backend abstracts Hyprland IPC and override path for testing.
type Backend struct {
	Query      func(cmd string) ([]byte, error)
	OverrideAt string
}

func defaultBackend() Backend {
	return Backend{
		Query:      hyprland.Query,
		OverrideAt: hyproverride.DefaultPath(),
	}
}

// DwindleState holds effective dwindle layout settings.
type DwindleState struct {
	PreserveSplit bool `json:"preserveSplit"`
	SmartSplit    bool `json:"smartSplit"`
	SmartResizing bool `json:"smartResizing"`
}

// MasterState holds effective master layout settings.
type MasterState struct {
	Mfact       float64 `json:"mfact"`
	Orientation string  `json:"orientation"`
	NewStatus   string  `json:"newStatus"`
}

// ScrollingState holds effective scrolling layout settings.
type ScrollingState struct {
	ColumnWidth           float64 `json:"columnWidth"`
	FullscreenOnOneColumn bool    `json:"fullscreenOnOneColumn"`
	FocusFitMethod        int     `json:"focusFitMethod"`
	FollowFocus           bool    `json:"followFocus"`
	FollowMinVisible      float64 `json:"followMinVisible"`
	ExplicitColumnWidths  string  `json:"explicitColumnWidths"`
	Direction             string  `json:"direction"`
}

// BlurState holds effective blur decoration settings.
type BlurState struct {
	Enabled          bool    `json:"enabled"`
	Size             int     `json:"size"`
	Passes           int     `json:"passes"`
	Xray             bool    `json:"xray"`
	Special          bool    `json:"special"`
	Popups           bool    `json:"popups"`
	InputMethods     bool    `json:"inputMethods"`
	Noise            float64 `json:"noise"`
	Brightness       float64 `json:"brightness"`
	Contrast         float64 `json:"contrast"`
	Vibrancy         float64 `json:"vibrancy"`
	VibrancyDarkness float64 `json:"vibrancyDarkness"`
}

// ShadowState holds effective shadow decoration settings.
type ShadowState struct {
	Enabled     bool   `json:"enabled"`
	Range       int    `json:"range"`
	RenderPower int    `json:"renderPower"`
	Offset      string `json:"offset"`
}

// MotionBlurState holds effective motion blur decoration settings.
type MotionBlurState struct {
	Enabled bool `json:"enabled"`
	Samples int  `json:"samples"`
}

// WobbleState holds effective wobble decoration settings.
type WobbleState struct {
	Enabled         bool    `json:"enabled"`
	Mesh            int     `json:"mesh"`
	Stiffness       float64 `json:"stiffness"`
	Damping         float64 `json:"damping"`
	Mass            float64 `json:"mass"`
	Intensity       float64 `json:"intensity"`
	ValueEpsilon    float64 `json:"valueEpsilon"`
	VelocityEpsilon float64 `json:"velocityEpsilon"`
}

// WindowsState holds the complete effective Hyprland windows appearance state.
type WindowsState struct {
	AnimationsEnabled   bool            `json:"animationsEnabled"`
	AnimationProfile    string          `json:"animationProfile"`
	WorkspaceStyle      string          `json:"workspaceStyle"`
	TilingLayout        string          `json:"tilingLayout"`
	GapsIn              int             `json:"gapsIn"`
	GapsOut             int             `json:"gapsOut"`
	GapsWorkspaces      int             `json:"gapsWorkspaces"`
	SingleWindowGapsOut int             `json:"singleWindowGapsOut"`
	Rounding            int             `json:"rounding"`
	RoundingPower       float64         `json:"roundingPower"`
	BorderSize          int             `json:"borderSize"`
	OpacitySingleMode   bool            `json:"opacitySingleMode"`
	SingleWindowOpacity float64         `json:"singleWindowOpacity"`
	ActiveOpacity       float64         `json:"activeOpacity"`
	InactiveOpacity     float64         `json:"inactiveOpacity"`
	Dwindle             DwindleState    `json:"dwindle"`
	Master              MasterState     `json:"master"`
	Scrolling           ScrollingState  `json:"scrolling"`
	Blur                BlurState       `json:"blur"`
	Shadow              ShadowState     `json:"shadow"`
	MotionBlur          MotionBlurState `json:"motionBlur"`
	Wobble              WobbleState     `json:"wobble"`
}

// GetResult is the payload returned by Get() and emitted on the "windows" IPC channel.
type GetResult struct {
	OverrideActive bool                     `json:"overrideActive"`
	HasOverrides   bool                     `json:"hasOverrides"`
	State          WindowsState             `json:"state"`
	Defaults       WindowsState             `json:"defaults"`
	Overrides      hyproverride.WindowsSpec `json:"overrides"`
}

type resetRequest struct {
	Fields []string `json:"fields,omitempty"`
}

// DefaultState returns the repository's default Hyprland windows appearance values.
func DefaultState() WindowsState {
	return WindowsState{
		AnimationsEnabled:   true,
		AnimationProfile:    "m3-hybrid",
		WorkspaceStyle:      "slide",
		TilingLayout:        "dwindle",
		GapsIn:              5,
		GapsOut:             15,
		GapsWorkspaces:      20,
		SingleWindowGapsOut: 30,
		Rounding:            18,
		RoundingPower:       5,
		BorderSize:          0,
		OpacitySingleMode:   false,
		SingleWindowOpacity: 0.92,
		ActiveOpacity:       0.92,
		InactiveOpacity:     0.86,
		Dwindle: DwindleState{
			PreserveSplit: true,
			SmartSplit:    false,
			SmartResizing: true,
		},
		Master: MasterState{
			Mfact:       0.5,
			Orientation: "left",
			NewStatus:   "slave",
		},
		Scrolling: ScrollingState{
			ColumnWidth:           0.9,
			FullscreenOnOneColumn: true,
			FocusFitMethod:        0,
			FollowFocus:           true,
			FollowMinVisible:      0.0,
			ExplicitColumnWidths:  "0.35, 0.5, 0.65, 1.0",
			Direction:             "right",
		},
		Blur: BlurState{
			Enabled:          true,
			Size:             10,
			Passes:           3,
			Xray:             false,
			Special:          false,
			Popups:           true,
			InputMethods:     true,
			Noise:            0.04,
			Brightness:       1,
			Contrast:         0.89,
			Vibrancy:         0.2,
			VibrancyDarkness: 0.2,
		},
		Shadow: ShadowState{
			Enabled:     true,
			Range:       25,
			RenderPower: 4,
			Offset:      "0 0",
		},
		MotionBlur: MotionBlurState{
			Enabled: false,
			Samples: 7,
		},
		Wobble: WobbleState{
			Enabled:         true,
			Mesh:            12,
			Stiffness:       280,
			Damping:         20,
			Mass:            1,
			Intensity:       0.15,
			ValueEpsilon:    0.2,
			VelocityEpsilon: 0.2,
		},
	}
}

// Service manages Hyprland windows appearance overrides over the daemon IPC socket.
type Service struct {
	srv     *server.Server
	backend Backend
	mu      sync.Mutex
}

// New creates the windows service and registers its IPC handlers.
func New(srv *server.Server) *Service {
	return newWithBackend(srv, defaultBackend())
}

func newWithBackend(srv *server.Server, b Backend) *Service {
	if b.Query == nil {
		b.Query = hyprland.Query
	}

	s := &Service{
		srv:     srv,
		backend: b,
	}

	if srv != nil {
		srv.RegisterHandler("windows.get", s.handleGet)
		srv.RegisterHandler("windows.set", s.handleSet)
		srv.RegisterHandler("windows.reset", s.handleReset)
		srv.RegisterHandler("windows.reload", s.handleReload)
	}

	return s
}

// Close releases resources held by the service.
func (s *Service) Close() {}

func (s *Service) handleGet(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		res := s.Get()
		if err := s.srv.ReplyWithID(client, reqID, "windows", res); err != nil {
			logger.Warnf("Windows", "windows.get reply failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleSet(client net.Conn, raw []byte) error {
	var patch hyproverride.WindowsSpec
	if err := json.Unmarshal(raw, &patch); err != nil {
		return fmt.Errorf("parse windows.set request: %w", err)
	}
	reqID := server.RequestID(raw)

	s.srv.Go(func() {
		if err := s.Set(patch); err != nil {
			logger.Warnf("Windows", "windows.set failed: %v", err)
			res := s.Get()
			// Broadcast persisted state when reload failed after updating the file.
			if errors.Is(err, errReloadFailed) {
				s.srv.Broadcast("windows", res)
			} else if replyErr := s.srv.ReplyWithID(client, reqID, "windows", res); replyErr != nil {
				logger.Warnf("Windows", "windows.set state reply failed: %v", replyErr)
			}
			if replyErr := s.srv.ReplyWithID(client, reqID, "error", map[string]string{
				"action": "windows.set",
				"error":  err.Error(),
			}); replyErr != nil {
				logger.Warnf("Windows", "windows.set error reply failed: %v", replyErr)
			}
			return
		}
		res := s.Get()
		s.srv.Broadcast("windows", res)
	})
	return nil
}

func (s *Service) handleReset(client net.Conn, raw []byte) error {
	var req resetRequest
	if len(raw) > 0 {
		if err := json.Unmarshal(raw, &req); err != nil {
			return fmt.Errorf("parse windows.reset request: %w", err)
		}
	}
	reqID := server.RequestID(raw)

	s.srv.Go(func() {
		if err := s.Reset(req.Fields); err != nil {
			logger.Warnf("Windows", "windows.reset failed: %v", err)
			res := s.Get()
			// Broadcast persisted state when reload failed after updating the file.
			if errors.Is(err, errReloadFailed) {
				s.srv.Broadcast("windows", res)
			} else if replyErr := s.srv.ReplyWithID(client, reqID, "windows", res); replyErr != nil {
				logger.Warnf("Windows", "windows.reset state reply failed: %v", replyErr)
			}
			if replyErr := s.srv.ReplyWithID(client, reqID, "error", map[string]string{
				"action": "windows.reset",
				"error":  err.Error(),
			}); replyErr != nil {
				logger.Warnf("Windows", "windows.reset error reply failed: %v", replyErr)
			}
			return
		}
		res := s.Get()
		s.srv.Broadcast("windows", res)
	})
	return nil
}

func (s *Service) handleReload(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		if err := s.Reload(); err != nil {
			logger.Warnf("Windows", "windows.reload failed: %v", err)
			if replyErr := s.srv.ReplyWithID(client, reqID, "error", map[string]string{
				"action": "windows.reload",
				"error":  err.Error(),
			}); replyErr != nil {
				logger.Warnf("Windows", "windows.reload error reply failed: %v", replyErr)
			}
			return
		}
		res := s.Get()
		if err := s.srv.ReplyWithID(client, reqID, "windows", res); err != nil {
			logger.Warnf("Windows", "windows.reload reply failed: %v", err)
		}
	})
	return nil
}

func (s *Service) checkOverrideActive() bool {
	resp, err := s.backend.Query("repl return tostring(MATUSHELL_OVERRIDE or 0)")
	if err != nil {
		return false
	}
	val, err := strconv.Atoi(strings.TrimSpace(string(resp)))
	return err == nil && val >= 1
}

// Get returns the current override status, defaults, raw overrides, and merged state.
func (s *Service) Get() GetResult {
	active := s.checkOverrideActive()
	cfg, err := hyproverride.Load(s.backend.OverrideAt)
	if err != nil {
		logger.Warnf("Windows", "Failed to read shell-override.lua: %v", err)
	}

	defaults := DefaultState()
	overrides := cfg.Windows.Clone()
	state := mergeState(defaults, overrides)

	return GetResult{
		OverrideActive: active,
		HasOverrides:   !overrides.IsEmpty(),
		State:          state,
		Defaults:       defaults,
		Overrides:      overrides,
	}
}

var errReloadFailed = errors.New("reload failed")

// Set merges patch into M.windows in shell-override.lua and triggers a Hyprland reload.
func (s *Service) Set(patch hyproverride.WindowsSpec) error {
	if !s.checkOverrideActive() {
		return errors.New("MATUSHELL_OVERRIDE not active")
	}
	if err := validatePatch(patch); err != nil {
		return err
	}

	s.mu.Lock()
	defer s.mu.Unlock()

	if _, err := hyproverride.Update(s.backend.OverrideAt, func(cfg *hyproverride.Config) error {
		mergeWindowsSpec(&cfg.Windows, patch)
		return nil
	}); err != nil {
		return err
	}

	if _, err := s.backend.Query("reload"); err != nil {
		logger.Warnf("Windows", "reload after windows.set failed: %v", err)
		return fmt.Errorf("%w after windows.set: %w", errReloadFailed, err)
	}
	return nil
}

// Reset clears the specified dot-paths in M.windows, writes shell-override.lua,
// and triggers a Hyprland reload.
func (s *Service) Reset(fields []string) error {
	if !s.checkOverrideActive() {
		return errors.New("MATUSHELL_OVERRIDE not active")
	}
	if len(fields) == 0 {
		return errors.New("windows.reset requires at least one field")
	}

	s.mu.Lock()
	defer s.mu.Unlock()

	if _, err := hyproverride.Update(s.backend.OverrideAt, func(cfg *hyproverride.Config) error {
		for _, field := range fields {
			if err := clearField(&cfg.Windows, strings.TrimSpace(field)); err != nil {
				return err
			}
		}
		pruneEmptySubtables(&cfg.Windows)
		return nil
	}); err != nil {
		return err
	}

	if _, err := s.backend.Query("reload"); err != nil {
		logger.Warnf("Windows", "reload after windows.reset failed: %v", err)
		return fmt.Errorf("%w after windows.reset: %w", errReloadFailed, err)
	}
	return nil
}

// Reload runs hyprctl reload via Hyprland's IPC socket.
func (s *Service) Reload() error {
	_, err := s.backend.Query("reload")
	return err
}

func checkFinite(name string, v *float64) error {
	if v != nil && (math.IsNaN(*v) || math.IsInf(*v, 0)) {
		return fmt.Errorf("invalid %s: must be a finite number", name)
	}
	return nil
}

func checkRange(name string, v *float64, min, max float64) error {
	if v == nil {
		return nil
	}
	if err := checkFinite(name, v); err != nil {
		return err
	}
	if *v < min || *v > max {
		return fmt.Errorf("invalid %s: %v out of range [%v, %v]", name, *v, min, max)
	}
	return nil
}

func checkMinInt(name string, v *int, min int) error {
	if v != nil && *v < min {
		return fmt.Errorf("invalid %s: %d must be >= %d", name, *v, min)
	}
	return nil
}

func checkEnum(name string, v *string, allowed ...string) error {
	if v == nil {
		return nil
	}
	for _, a := range allowed {
		if *v == a {
			return nil
		}
	}
	return fmt.Errorf("invalid %s %q", name, *v)
}

type floatRangeCheck struct {
	name string
	val  *float64
	min  float64
	max  float64
}

type floatMinCheck struct {
	name      string
	val       *float64
	min       float64
	exclusive bool
}

type intMinCheck struct {
	name string
	val  *int
	min  int
}

func validatePatch(patch hyproverride.WindowsSpec) error {
	if err := checkEnum("animationProfile", patch.AnimationProfile, "m3-expressive", "m3-hybrid", "m3-emphasized", "m3-standard", "simple"); err != nil {
		return err
	}
	if err := checkEnum("workspaceStyle", patch.WorkspaceStyle, "slide", "slidevert", "slidefade", "slidefadevert"); err != nil {
		return err
	}
	if err := checkEnum("tilingLayout", patch.TilingLayout, "dwindle", "master", "scrolling"); err != nil {
		return err
	}

	intMins := []intMinCheck{
		{"gapsIn", patch.GapsIn, 0},
		{"gapsOut", patch.GapsOut, 0},
		{"gapsWorkspaces", patch.GapsWorkspaces, 0},
		{"singleWindowGapsOut", patch.SingleWindowGapsOut, 0},
		{"rounding", patch.Rounding, 0},
		{"borderSize", patch.BorderSize, 0},
	}
	floatRanges := []floatRangeCheck{
		{"roundingPower", patch.RoundingPower, 1, 10},
		{"activeOpacity", patch.ActiveOpacity, 0, 1},
		{"inactiveOpacity", patch.InactiveOpacity, 0, 1},
		{"singleWindowOpacity", patch.SingleWindowOpacity, 0, 1},
	}
	var floatMins []floatMinCheck

	if m := patch.Master; m != nil {
		if err := checkEnum("master.orientation", m.Orientation, "left", "right", "top", "bottom", "center"); err != nil {
			return err
		}
		if err := checkEnum("master.newStatus", m.NewStatus, "master", "slave", "inherit"); err != nil {
			return err
		}
		floatRanges = append(floatRanges, floatRangeCheck{"master.mfact", m.Mfact, 0.05, 0.95})
	}
	if sc := patch.Scrolling; sc != nil {
		if err := checkEnum("scrolling.direction", sc.Direction, "right", "left", "down", "up"); err != nil {
			return err
		}
		if sc.FocusFitMethod != nil && (*sc.FocusFitMethod < 0 || *sc.FocusFitMethod > 1) {
			return fmt.Errorf("scrolling.focusFitMethod must be 0 or 1, got %d", *sc.FocusFitMethod)
		}
		if sc.ExplicitColumnWidths != nil {
			if err := checkColumnWidths(*sc.ExplicitColumnWidths); err != nil {
				return err
			}
		}
		floatRanges = append(floatRanges,
			floatRangeCheck{"scrolling.columnWidth", sc.ColumnWidth, 0.1, 1},
			floatRangeCheck{"scrolling.followMinVisible", sc.FollowMinVisible, 0, 1},
		)
	}
	if b := patch.Blur; b != nil {
		intMins = append(intMins,
			intMinCheck{"blur.size", b.Size, 1},
			intMinCheck{"blur.passes", b.Passes, 0},
		)
		floatRanges = append(floatRanges,
			floatRangeCheck{"blur.noise", b.Noise, 0, 1},
			floatRangeCheck{"blur.brightness", b.Brightness, 0, 2},
			floatRangeCheck{"blur.contrast", b.Contrast, 0, 2},
			floatRangeCheck{"blur.vibrancy", b.Vibrancy, 0, 1},
			floatRangeCheck{"blur.vibrancyDarkness", b.VibrancyDarkness, 0, 1},
		)
	}
	if sh := patch.Shadow; sh != nil {
		intMins = append(intMins,
			intMinCheck{"shadow.range", sh.Range, 0},
			intMinCheck{"shadow.renderPower", sh.RenderPower, 1},
		)
		if sh.Offset != nil {
			if err := checkShadowOffset(*sh.Offset); err != nil {
				return err
			}
		}
	}
	if mb := patch.MotionBlur; mb != nil {
		intMins = append(intMins, intMinCheck{"motionBlur.samples", mb.Samples, 1})
	}
	if w := patch.Wobble; w != nil {
		intMins = append(intMins, intMinCheck{"wobble.mesh", w.Mesh, 1})
		floatMins = append(floatMins,
			floatMinCheck{"wobble.stiffness", w.Stiffness, 0, true},
			floatMinCheck{"wobble.damping", w.Damping, 0, false},
			floatMinCheck{"wobble.mass", w.Mass, 0, true},
			floatMinCheck{"wobble.intensity", w.Intensity, 0, false},
			floatMinCheck{"wobble.valueEpsilon", w.ValueEpsilon, 0, false},
			floatMinCheck{"wobble.velocityEpsilon", w.VelocityEpsilon, 0, false},
		)
	}

	for _, c := range intMins {
		if err := checkMinInt(c.name, c.val, c.min); err != nil {
			return err
		}
	}
	for _, c := range floatRanges {
		if err := checkRange(c.name, c.val, c.min, c.max); err != nil {
			return err
		}
	}
	for _, c := range floatMins {
		if c.val == nil {
			continue
		}
		if err := checkFinite(c.name, c.val); err != nil {
			return err
		}
		if c.exclusive && *c.val <= c.min {
			return fmt.Errorf("%s must be > %g, got %g", c.name, c.min, *c.val)
		}
		if !c.exclusive && *c.val < c.min {
			return fmt.Errorf("%s must be >= %g, got %g", c.name, c.min, *c.val)
		}
	}
	return nil
}

func checkColumnWidths(raw string) error {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return nil
	}
	for _, part := range strings.Split(trimmed, ",") {
		tok := strings.TrimSpace(part)
		v, err := strconv.ParseFloat(tok, 64)
		if err != nil || math.IsNaN(v) || math.IsInf(v, 0) || v <= 0 || v > 1 {
			return fmt.Errorf("scrolling.explicitColumnWidths entries must be numbers in (0, 1], got %q", tok)
		}
	}
	return nil
}

func checkShadowOffset(raw string) error {
	parts := strings.Fields(raw)
	if len(parts) != 2 {
		return fmt.Errorf("shadow.offset must be \"<x> <y>\", got %q", raw)
	}
	for _, tok := range parts {
		v, err := strconv.ParseFloat(tok, 64)
		if err != nil || math.IsNaN(v) || math.IsInf(v, 0) {
			return fmt.Errorf("shadow.offset coordinates must be finite numbers, got %q", tok)
		}
	}
	return nil
}

func mergeState(base WindowsState, ov hyproverride.WindowsSpec) WindowsState {
	out := base
	if ov.AnimationsEnabled != nil {
		out.AnimationsEnabled = *ov.AnimationsEnabled
	}
	if ov.AnimationProfile != nil {
		out.AnimationProfile = *ov.AnimationProfile
	}
	if ov.WorkspaceStyle != nil {
		out.WorkspaceStyle = *ov.WorkspaceStyle
	}
	if ov.TilingLayout != nil {
		out.TilingLayout = *ov.TilingLayout
	}
	if ov.GapsIn != nil {
		out.GapsIn = *ov.GapsIn
	}
	if ov.GapsOut != nil {
		out.GapsOut = *ov.GapsOut
	}
	if ov.GapsWorkspaces != nil {
		out.GapsWorkspaces = *ov.GapsWorkspaces
	}
	if ov.SingleWindowGapsOut != nil {
		out.SingleWindowGapsOut = *ov.SingleWindowGapsOut
	}
	if ov.Rounding != nil {
		out.Rounding = *ov.Rounding
	}
	if ov.RoundingPower != nil {
		out.RoundingPower = *ov.RoundingPower
	}
	if ov.BorderSize != nil {
		out.BorderSize = *ov.BorderSize
	}
	if ov.OpacitySingleMode != nil {
		out.OpacitySingleMode = *ov.OpacitySingleMode
	}
	if ov.SingleWindowOpacity != nil {
		out.SingleWindowOpacity = *ov.SingleWindowOpacity
	}
	if ov.ActiveOpacity != nil {
		out.ActiveOpacity = *ov.ActiveOpacity
	}
	if ov.InactiveOpacity != nil {
		out.InactiveOpacity = *ov.InactiveOpacity
	}

	if d := ov.Dwindle; d != nil {
		if d.PreserveSplit != nil {
			out.Dwindle.PreserveSplit = *d.PreserveSplit
		}
		if d.SmartSplit != nil {
			out.Dwindle.SmartSplit = *d.SmartSplit
		}
		if d.SmartResizing != nil {
			out.Dwindle.SmartResizing = *d.SmartResizing
		}
	}

	if m := ov.Master; m != nil {
		if m.Mfact != nil {
			out.Master.Mfact = *m.Mfact
		}
		if m.Orientation != nil {
			out.Master.Orientation = *m.Orientation
		}
		if m.NewStatus != nil {
			out.Master.NewStatus = *m.NewStatus
		}
	}

	if s := ov.Scrolling; s != nil {
		if s.ColumnWidth != nil {
			out.Scrolling.ColumnWidth = *s.ColumnWidth
		}
		if s.FullscreenOnOneColumn != nil {
			out.Scrolling.FullscreenOnOneColumn = *s.FullscreenOnOneColumn
		}
		if s.FocusFitMethod != nil {
			out.Scrolling.FocusFitMethod = *s.FocusFitMethod
		}
		if s.FollowFocus != nil {
			out.Scrolling.FollowFocus = *s.FollowFocus
		}
		if s.FollowMinVisible != nil {
			out.Scrolling.FollowMinVisible = *s.FollowMinVisible
		}
		if s.ExplicitColumnWidths != nil {
			out.Scrolling.ExplicitColumnWidths = *s.ExplicitColumnWidths
		}
		if s.Direction != nil {
			out.Scrolling.Direction = *s.Direction
		}
	}

	if b := ov.Blur; b != nil {
		if b.Enabled != nil {
			out.Blur.Enabled = *b.Enabled
		}
		if b.Size != nil {
			out.Blur.Size = *b.Size
		}
		if b.Passes != nil {
			out.Blur.Passes = *b.Passes
		}
		if b.Xray != nil {
			out.Blur.Xray = *b.Xray
		}
		if b.Special != nil {
			out.Blur.Special = *b.Special
		}
		if b.Popups != nil {
			out.Blur.Popups = *b.Popups
		}
		if b.InputMethods != nil {
			out.Blur.InputMethods = *b.InputMethods
		}
		if b.Noise != nil {
			out.Blur.Noise = *b.Noise
		}
		if b.Brightness != nil {
			out.Blur.Brightness = *b.Brightness
		}
		if b.Contrast != nil {
			out.Blur.Contrast = *b.Contrast
		}
		if b.Vibrancy != nil {
			out.Blur.Vibrancy = *b.Vibrancy
		}
		if b.VibrancyDarkness != nil {
			out.Blur.VibrancyDarkness = *b.VibrancyDarkness
		}
	}

	if sh := ov.Shadow; sh != nil {
		if sh.Enabled != nil {
			out.Shadow.Enabled = *sh.Enabled
		}
		if sh.Range != nil {
			out.Shadow.Range = *sh.Range
		}
		if sh.RenderPower != nil {
			out.Shadow.RenderPower = *sh.RenderPower
		}
		if sh.Offset != nil {
			out.Shadow.Offset = *sh.Offset
		}
	}

	if mb := ov.MotionBlur; mb != nil {
		if mb.Enabled != nil {
			out.MotionBlur.Enabled = *mb.Enabled
		}
		if mb.Samples != nil {
			out.MotionBlur.Samples = *mb.Samples
		}
	}

	if w := ov.Wobble; w != nil {
		if w.Enabled != nil {
			out.Wobble.Enabled = *w.Enabled
		}
		if w.Mesh != nil {
			out.Wobble.Mesh = *w.Mesh
		}
		if w.Stiffness != nil {
			out.Wobble.Stiffness = *w.Stiffness
		}
		if w.Damping != nil {
			out.Wobble.Damping = *w.Damping
		}
		if w.Mass != nil {
			out.Wobble.Mass = *w.Mass
		}
		if w.Intensity != nil {
			out.Wobble.Intensity = *w.Intensity
		}
		if w.ValueEpsilon != nil {
			out.Wobble.ValueEpsilon = *w.ValueEpsilon
		}
		if w.VelocityEpsilon != nil {
			out.Wobble.VelocityEpsilon = *w.VelocityEpsilon
		}
	}

	return out
}

func mergeWindowsSpec(dst *hyproverride.WindowsSpec, patch hyproverride.WindowsSpec) {
	if patch.AnimationsEnabled != nil {
		v := *patch.AnimationsEnabled
		dst.AnimationsEnabled = &v
	}
	if patch.AnimationProfile != nil {
		v := *patch.AnimationProfile
		dst.AnimationProfile = &v
	}
	if patch.WorkspaceStyle != nil {
		v := *patch.WorkspaceStyle
		dst.WorkspaceStyle = &v
	}
	if patch.TilingLayout != nil {
		v := *patch.TilingLayout
		dst.TilingLayout = &v
	}
	if patch.GapsIn != nil {
		v := *patch.GapsIn
		dst.GapsIn = &v
	}
	if patch.GapsOut != nil {
		v := *patch.GapsOut
		dst.GapsOut = &v
	}
	if patch.GapsWorkspaces != nil {
		v := *patch.GapsWorkspaces
		dst.GapsWorkspaces = &v
	}
	if patch.SingleWindowGapsOut != nil {
		v := *patch.SingleWindowGapsOut
		dst.SingleWindowGapsOut = &v
	}
	if patch.Rounding != nil {
		v := *patch.Rounding
		dst.Rounding = &v
	}
	if patch.RoundingPower != nil {
		v := *patch.RoundingPower
		dst.RoundingPower = &v
	}
	if patch.BorderSize != nil {
		v := *patch.BorderSize
		dst.BorderSize = &v
	}
	if patch.OpacitySingleMode != nil {
		v := *patch.OpacitySingleMode
		dst.OpacitySingleMode = &v
	}
	if patch.SingleWindowOpacity != nil {
		v := *patch.SingleWindowOpacity
		dst.SingleWindowOpacity = &v
	}
	if patch.ActiveOpacity != nil {
		v := *patch.ActiveOpacity
		dst.ActiveOpacity = &v
	}
	if patch.InactiveOpacity != nil {
		v := *patch.InactiveOpacity
		dst.InactiveOpacity = &v
	}

	if d := patch.Dwindle; !d.IsEmpty() {
		if dst.Dwindle == nil {
			dst.Dwindle = &hyproverride.DwindleSpec{}
		}
		if d.PreserveSplit != nil {
			v := *d.PreserveSplit
			dst.Dwindle.PreserveSplit = &v
		}
		if d.SmartSplit != nil {
			v := *d.SmartSplit
			dst.Dwindle.SmartSplit = &v
		}
		if d.SmartResizing != nil {
			v := *d.SmartResizing
			dst.Dwindle.SmartResizing = &v
		}
	}

	if m := patch.Master; !m.IsEmpty() {
		if dst.Master == nil {
			dst.Master = &hyproverride.MasterSpec{}
		}
		if m.Mfact != nil {
			v := *m.Mfact
			dst.Master.Mfact = &v
		}
		if m.Orientation != nil {
			v := *m.Orientation
			dst.Master.Orientation = &v
		}
		if m.NewStatus != nil {
			v := *m.NewStatus
			dst.Master.NewStatus = &v
		}
	}

	if s := patch.Scrolling; !s.IsEmpty() {
		if dst.Scrolling == nil {
			dst.Scrolling = &hyproverride.ScrollingSpec{}
		}
		if s.ColumnWidth != nil {
			v := *s.ColumnWidth
			dst.Scrolling.ColumnWidth = &v
		}
		if s.FullscreenOnOneColumn != nil {
			v := *s.FullscreenOnOneColumn
			dst.Scrolling.FullscreenOnOneColumn = &v
		}
		if s.FocusFitMethod != nil {
			v := *s.FocusFitMethod
			dst.Scrolling.FocusFitMethod = &v
		}
		if s.FollowFocus != nil {
			v := *s.FollowFocus
			dst.Scrolling.FollowFocus = &v
		}
		if s.FollowMinVisible != nil {
			v := *s.FollowMinVisible
			dst.Scrolling.FollowMinVisible = &v
		}
		if s.ExplicitColumnWidths != nil {
			v := *s.ExplicitColumnWidths
			dst.Scrolling.ExplicitColumnWidths = &v
		}
		if s.Direction != nil {
			v := *s.Direction
			dst.Scrolling.Direction = &v
		}
	}

	if b := patch.Blur; !b.IsEmpty() {
		if dst.Blur == nil {
			dst.Blur = &hyproverride.BlurSpec{}
		}
		if b.Enabled != nil {
			v := *b.Enabled
			dst.Blur.Enabled = &v
		}
		if b.Size != nil {
			v := *b.Size
			dst.Blur.Size = &v
		}
		if b.Passes != nil {
			v := *b.Passes
			dst.Blur.Passes = &v
		}
		if b.Xray != nil {
			v := *b.Xray
			dst.Blur.Xray = &v
		}
		if b.Special != nil {
			v := *b.Special
			dst.Blur.Special = &v
		}
		if b.Popups != nil {
			v := *b.Popups
			dst.Blur.Popups = &v
		}
		if b.InputMethods != nil {
			v := *b.InputMethods
			dst.Blur.InputMethods = &v
		}
		if b.Noise != nil {
			v := *b.Noise
			dst.Blur.Noise = &v
		}
		if b.Brightness != nil {
			v := *b.Brightness
			dst.Blur.Brightness = &v
		}
		if b.Contrast != nil {
			v := *b.Contrast
			dst.Blur.Contrast = &v
		}
		if b.Vibrancy != nil {
			v := *b.Vibrancy
			dst.Blur.Vibrancy = &v
		}
		if b.VibrancyDarkness != nil {
			v := *b.VibrancyDarkness
			dst.Blur.VibrancyDarkness = &v
		}
	}

	if sh := patch.Shadow; !sh.IsEmpty() {
		if dst.Shadow == nil {
			dst.Shadow = &hyproverride.ShadowSpec{}
		}
		if sh.Enabled != nil {
			v := *sh.Enabled
			dst.Shadow.Enabled = &v
		}
		if sh.Range != nil {
			v := *sh.Range
			dst.Shadow.Range = &v
		}
		if sh.RenderPower != nil {
			v := *sh.RenderPower
			dst.Shadow.RenderPower = &v
		}
		if sh.Offset != nil {
			v := *sh.Offset
			dst.Shadow.Offset = &v
		}
	}

	if mb := patch.MotionBlur; !mb.IsEmpty() {
		if dst.MotionBlur == nil {
			dst.MotionBlur = &hyproverride.MotionBlurSpec{}
		}
		if mb.Enabled != nil {
			v := *mb.Enabled
			dst.MotionBlur.Enabled = &v
		}
		if mb.Samples != nil {
			v := *mb.Samples
			dst.MotionBlur.Samples = &v
		}
	}

	if w := patch.Wobble; !w.IsEmpty() {
		if dst.Wobble == nil {
			dst.Wobble = &hyproverride.WobbleSpec{}
		}
		if w.Enabled != nil {
			v := *w.Enabled
			dst.Wobble.Enabled = &v
		}
		if w.Mesh != nil {
			v := *w.Mesh
			dst.Wobble.Mesh = &v
		}
		if w.Stiffness != nil {
			v := *w.Stiffness
			dst.Wobble.Stiffness = &v
		}
		if w.Damping != nil {
			v := *w.Damping
			dst.Wobble.Damping = &v
		}
		if w.Mass != nil {
			v := *w.Mass
			dst.Wobble.Mass = &v
		}
		if w.Intensity != nil {
			v := *w.Intensity
			dst.Wobble.Intensity = &v
		}
		if w.ValueEpsilon != nil {
			v := *w.ValueEpsilon
			dst.Wobble.ValueEpsilon = &v
		}
		if w.VelocityEpsilon != nil {
			v := *w.VelocityEpsilon
			dst.Wobble.VelocityEpsilon = &v
		}
	}
}

func clearField(w *hyproverride.WindowsSpec, field string) error {
	switch field {
	case "animationsEnabled":
		w.AnimationsEnabled = nil
	case "animationProfile":
		w.AnimationProfile = nil
	case "workspaceStyle":
		w.WorkspaceStyle = nil
	case "tilingLayout":
		w.TilingLayout = nil
	case "gapsIn":
		w.GapsIn = nil
	case "gapsOut":
		w.GapsOut = nil
	case "gapsWorkspaces":
		w.GapsWorkspaces = nil
	case "singleWindowGapsOut":
		w.SingleWindowGapsOut = nil
	case "rounding":
		w.Rounding = nil
	case "roundingPower":
		w.RoundingPower = nil
	case "borderSize":
		w.BorderSize = nil
	case "opacitySingleMode":
		w.OpacitySingleMode = nil
	case "singleWindowOpacity":
		w.SingleWindowOpacity = nil
	case "activeOpacity":
		w.ActiveOpacity = nil
	case "inactiveOpacity":
		w.InactiveOpacity = nil
	case "dwindle":
		w.Dwindle = nil
	case "dwindle.preserveSplit":
		if w.Dwindle != nil {
			w.Dwindle.PreserveSplit = nil
		}
	case "dwindle.smartSplit":
		if w.Dwindle != nil {
			w.Dwindle.SmartSplit = nil
		}
	case "dwindle.smartResizing":
		if w.Dwindle != nil {
			w.Dwindle.SmartResizing = nil
		}
	case "master":
		w.Master = nil
	case "master.mfact":
		if w.Master != nil {
			w.Master.Mfact = nil
		}
	case "master.orientation":
		if w.Master != nil {
			w.Master.Orientation = nil
		}
	case "master.newStatus":
		if w.Master != nil {
			w.Master.NewStatus = nil
		}
	case "scrolling":
		w.Scrolling = nil
	case "scrolling.columnWidth":
		if w.Scrolling != nil {
			w.Scrolling.ColumnWidth = nil
		}
	case "scrolling.fullscreenOnOneColumn":
		if w.Scrolling != nil {
			w.Scrolling.FullscreenOnOneColumn = nil
		}
	case "scrolling.focusFitMethod":
		if w.Scrolling != nil {
			w.Scrolling.FocusFitMethod = nil
		}
	case "scrolling.followFocus":
		if w.Scrolling != nil {
			w.Scrolling.FollowFocus = nil
		}
	case "scrolling.followMinVisible":
		if w.Scrolling != nil {
			w.Scrolling.FollowMinVisible = nil
		}
	case "scrolling.explicitColumnWidths":
		if w.Scrolling != nil {
			w.Scrolling.ExplicitColumnWidths = nil
		}
	case "scrolling.direction":
		if w.Scrolling != nil {
			w.Scrolling.Direction = nil
		}
	case "blur":
		w.Blur = nil
	case "blur.enabled":
		if w.Blur != nil {
			w.Blur.Enabled = nil
		}
	case "blur.size":
		if w.Blur != nil {
			w.Blur.Size = nil
		}
	case "blur.passes":
		if w.Blur != nil {
			w.Blur.Passes = nil
		}
	case "blur.xray":
		if w.Blur != nil {
			w.Blur.Xray = nil
		}
	case "blur.special":
		if w.Blur != nil {
			w.Blur.Special = nil
		}
	case "blur.popups":
		if w.Blur != nil {
			w.Blur.Popups = nil
		}
	case "blur.inputMethods":
		if w.Blur != nil {
			w.Blur.InputMethods = nil
		}
	case "blur.noise":
		if w.Blur != nil {
			w.Blur.Noise = nil
		}
	case "blur.brightness":
		if w.Blur != nil {
			w.Blur.Brightness = nil
		}
	case "blur.contrast":
		if w.Blur != nil {
			w.Blur.Contrast = nil
		}
	case "blur.vibrancy":
		if w.Blur != nil {
			w.Blur.Vibrancy = nil
		}
	case "blur.vibrancyDarkness":
		if w.Blur != nil {
			w.Blur.VibrancyDarkness = nil
		}
	case "shadow":
		w.Shadow = nil
	case "shadow.enabled":
		if w.Shadow != nil {
			w.Shadow.Enabled = nil
		}
	case "shadow.range":
		if w.Shadow != nil {
			w.Shadow.Range = nil
		}
	case "shadow.renderPower":
		if w.Shadow != nil {
			w.Shadow.RenderPower = nil
		}
	case "shadow.offset":
		if w.Shadow != nil {
			w.Shadow.Offset = nil
		}
	case "motionBlur":
		w.MotionBlur = nil
	case "motionBlur.enabled":
		if w.MotionBlur != nil {
			w.MotionBlur.Enabled = nil
		}
	case "motionBlur.samples":
		if w.MotionBlur != nil {
			w.MotionBlur.Samples = nil
		}
	case "wobble":
		w.Wobble = nil
	case "wobble.enabled":
		if w.Wobble != nil {
			w.Wobble.Enabled = nil
		}
	case "wobble.mesh":
		if w.Wobble != nil {
			w.Wobble.Mesh = nil
		}
	case "wobble.stiffness":
		if w.Wobble != nil {
			w.Wobble.Stiffness = nil
		}
	case "wobble.damping":
		if w.Wobble != nil {
			w.Wobble.Damping = nil
		}
	case "wobble.mass":
		if w.Wobble != nil {
			w.Wobble.Mass = nil
		}
	case "wobble.intensity":
		if w.Wobble != nil {
			w.Wobble.Intensity = nil
		}
	case "wobble.valueEpsilon":
		if w.Wobble != nil {
			w.Wobble.ValueEpsilon = nil
		}
	case "wobble.velocityEpsilon":
		if w.Wobble != nil {
			w.Wobble.VelocityEpsilon = nil
		}
	default:
		return fmt.Errorf("unknown windows override field %q", field)
	}
	return nil
}

func pruneEmptySubtables(w *hyproverride.WindowsSpec) {
	if w.Dwindle.IsEmpty() {
		w.Dwindle = nil
	}
	if w.Master.IsEmpty() {
		w.Master = nil
	}
	if w.Scrolling.IsEmpty() {
		w.Scrolling = nil
	}
	if w.Blur.IsEmpty() {
		w.Blur = nil
	}
	if w.Shadow.IsEmpty() {
		w.Shadow = nil
	}
	if w.MotionBlur.IsEmpty() {
		w.MotionBlur = nil
	}
	if w.Wobble.IsEmpty() {
		w.Wobble = nil
	}
}

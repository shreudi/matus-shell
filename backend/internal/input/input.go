package input

import (
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"net"
	"os"
	"strconv"
	"strings"
	"sync"

	"matus/internal/hyprland"
	"matus/internal/hyproverride"
	"matus/internal/logger"
	"matus/internal/server"
)

// Backend abstracts Hyprland IPC, filesystem paths, and command execution for testing.
type Backend struct {
	Query      func(cmd string) ([]byte, error)
	OverrideAt string
	HomeDir    string
	CacheDir   string
	IconRoots  []string
	XkbPaths   []string
	GetEnv     func(key string) string
	RunCmd     func(name string, args ...string) error
}

func defaultBackend() Backend {
	home, _ := os.UserHomeDir()
	return Backend{
		Query:      hyprland.Query,
		OverrideAt: hyproverride.DefaultPath(),
		HomeDir:    home,
		CacheDir:   defaultCursorCacheDir(),
		IconRoots:  defaultCursorRoots(),
		XkbPaths:   defaultXkbRulesPaths,
		GetEnv:     os.Getenv,
	}
}

// Service manages Hyprland input devices, keyboard layouts, and cursor themes
// over the daemon IPC socket.
type Service struct {
	srv     *server.Server
	backend Backend
	mu      sync.Mutex
}

// New creates the input service and registers its IPC handlers.
func New(srv *server.Server) *Service {
	return newWithBackend(srv, defaultBackend())
}

func newWithBackend(srv *server.Server, b Backend) *Service {
	if b.Query == nil {
		b.Query = hyprland.Query
	}
	if b.GetEnv == nil {
		b.GetEnv = os.Getenv
	}
	if len(b.XkbPaths) == 0 {
		b.XkbPaths = defaultXkbRulesPaths
	}

	s := &Service{
		srv:     srv,
		backend: b,
	}

	if srv != nil {
		srv.RegisterHandler("get_input", s.handleGet)
		srv.RegisterHandler("get_cursor_themes", s.handleGetCursorThemes)
		srv.RegisterHandler("get_xkb_layouts", s.handleGetXkbLayouts)
		srv.RegisterHandler("apply_input", s.handleApply)
		srv.RegisterHandler("reset_input", s.handleReset)
	}

	return s
}

// Close releases resources held by the service.
func (s *Service) Close() {}

func (s *Service) handleGet(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		state := s.ReadState()
		if err := s.srv.ReplyWithID(client, reqID, "input", state); err != nil {
			logger.Warnf("Input", "get_input reply failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleGetCursorThemes(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		themes, _ := ListCursorThemes(s.backend.IconRoots, s.backend.CacheDir)
		if err := s.srv.ReplyWithID(client, reqID, "cursor_themes", CursorThemesPayload{
			Themes: themes,
		}); err != nil {
			logger.Warnf("Input", "get_cursor_themes reply failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleGetXkbLayouts(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		layouts, err := ListXkbLayouts(s.backend.XkbPaths)
		if err != nil {
			logger.Warnf("Input", "get_xkb_layouts failed: %v", err)
		}
		if err := s.srv.ReplyWithID(client, reqID, "xkb_layouts", XkbLayoutsPayload{
			Layouts: layouts,
		}); err != nil {
			logger.Warnf("Input", "get_xkb_layouts reply failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleApply(client net.Conn, raw []byte) error {
	var req ApplyRequest
	if err := json.Unmarshal(raw, &req); err != nil {
		return fmt.Errorf("parse apply_input request: %w", err)
	}
	reqID := server.RequestID(raw)

	s.srv.Go(func() {
		if err := s.Apply(req); err != nil {
			logger.Warnf("Input", "apply_input failed: %v", err)
			state := s.ReadState()
			if err := s.srv.ReplyWithID(client, reqID, "input", state); err != nil {
				logger.Warnf("Input", "apply_input state reply failed: %v", err)
			}
			if replyErr := s.srv.ReplyWithID(client, reqID, "error", map[string]string{
				"action": "apply_input",
				"error":  err.Error(),
			}); replyErr != nil {
				logger.Warnf("Input", "apply_input error reply failed: %v", replyErr)
			}
			return
		}
		state := s.ReadState()
		s.srv.Broadcast("input", state)
	})
	return nil
}

func (s *Service) handleReset(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		if err := s.Reset(); err != nil {
			logger.Warnf("Input", "reset_input failed: %v", err)
			state := s.ReadState()
			if err := s.srv.ReplyWithID(client, reqID, "input", state); err != nil {
				logger.Warnf("Input", "reset_input state reply failed: %v", err)
			}
			if replyErr := s.srv.ReplyWithID(client, reqID, "error", map[string]string{
				"action": "reset_input",
				"error":  err.Error(),
			}); replyErr != nil {
				logger.Warnf("Input", "reset_input error reply failed: %v", replyErr)
			}
			return
		}
		state := s.ReadState()
		s.srv.Broadcast("input", state)
	})
	return nil
}

func (s *Service) checkSupported() bool {
	resp, err := s.backend.Query("repl return tostring(MATUSHELL_OVERRIDE or 0)")
	if err != nil {
		return false
	}
	val, err := strconv.Atoi(strings.TrimSpace(string(resp)))
	return err == nil && val >= 1
}

type hyprOptionJSON struct {
	Option string  `json:"option"`
	Int    int     `json:"int"`
	Float  float64 `json:"float"`
	Str    string  `json:"str"`
	Set    bool    `json:"set"`
}

func (s *Service) queryOption(name string) (hyprOptionJSON, bool) {
	resp, err := s.backend.Query("j/getoption " + name)
	if err != nil {
		return hyprOptionJSON{}, false
	}
	var opt hyprOptionJSON
	if err := json.Unmarshal(resp, &opt); err != nil {
		return hyprOptionJSON{}, false
	}
	if opt.Str == "[[EMPTY]]" {
		opt.Str = ""
	}
	return opt, true
}

func (s *Service) detectTouchpad() bool {
	resp, err := s.backend.Query("j/devices")
	if err != nil {
		return false
	}
	var devices struct {
		Mice []struct {
			Name string `json:"name"`
		} `json:"mice"`
	}
	if err := json.Unmarshal(resp, &devices); err != nil {
		return false
	}
	for _, m := range devices.Mice {
		name := strings.ToLower(m.Name)
		if strings.Contains(name, "touchpad") || strings.Contains(name, "trackpad") {
			return true
		}
	}
	return false
}

// ReadState reads effective input, touchpad, keyboard, and cursor state from
// Hyprland live values overlaid with shell-override.lua.
func (s *Service) ReadState() StatePayload {
	supported := s.checkSupported()
	cfg, err := hyproverride.Load(s.backend.OverrideAt)
	if err != nil {
		logger.Warnf("Input", "Failed to read shell-override.lua: %v", err)
	}

	state := StatePayload{
		Supported:      supported,
		OverrideActive: supported,
		HasTouchpad:    s.detectTouchpad(),
		HasOverrides:   cfg.HasInputOrCursorOverrides(),
		Cursor: CursorState{
			Theme: "Adwaita",
			Size:  24,
		},
		Mouse: MouseState{},
		Touchpad: TouchpadState{
			TapToClick:         true,
			NaturalScroll:      true,
			DisableWhileTyping: true,
			ScrollFactor:       1.0,
		},
		Keyboard: KeyboardState{
			Layouts:     []string{"us"},
			RepeatDelay: 250,
			RepeatRate:  35,
		},
	}

	// Cursor theme/size from env, fallback default/index.theme.
	if envTheme := strings.TrimSpace(s.backend.GetEnv("XCURSOR_THEME")); envTheme != "" {
		state.Cursor.Theme = envTheme
	} else if def := defaultThemeFromRoots(s.backend.IconRoots); def != "" {
		state.Cursor.Theme = def
	}
	if envSize := strings.TrimSpace(s.backend.GetEnv("XCURSOR_SIZE")); envSize != "" {
		if n, err := strconv.Atoi(envSize); err == nil && n > 0 {
			state.Cursor.Size = n
		}
	}

	// Live Hyprland options.
	if opt, ok := s.queryOption("cursor:inactive_timeout"); ok {
		if opt.Float > 0 {
			rounded := int(math.Round(opt.Float))
			if rounded == 0 {
				rounded = 1
			}
			state.Cursor.InactiveTimeout = rounded
		} else {
			state.Cursor.InactiveTimeout = opt.Int
		}
	}
	if opt, ok := s.queryOption("input:sensitivity"); ok {
		state.Mouse.Sensitivity = opt.Float
	}
	if opt, ok := s.queryOption("input:accel_profile"); ok {
		state.Mouse.AccelProfile = opt.Str
	}
	if opt, ok := s.queryOption("input:natural_scroll"); ok {
		state.Mouse.NaturalScroll = opt.Int != 0
	}
	if opt, ok := s.queryOption("input:left_handed"); ok {
		state.Mouse.LeftHanded = opt.Int != 0
	}
	if opt, ok := s.queryOption("input:touchpad:tap-to-click"); ok {
		state.Touchpad.TapToClick = opt.Int != 0
	}
	if opt, ok := s.queryOption("input:touchpad:natural_scroll"); ok {
		state.Touchpad.NaturalScroll = opt.Int != 0
	}
	if opt, ok := s.queryOption("input:touchpad:disable_while_typing"); ok {
		state.Touchpad.DisableWhileTyping = opt.Int != 0
	}
	if opt, ok := s.queryOption("input:touchpad:scroll_factor"); ok {
		if opt.Float > 0 {
			state.Touchpad.ScrollFactor = opt.Float
		}
	}
	if opt, ok := s.queryOption("input:kb_layout"); ok && strings.TrimSpace(opt.Str) != "" {
		state.Keyboard.Layouts = parseLayoutList(opt.Str)
	}
	if opt, ok := s.queryOption("input:kb_options"); ok {
		state.Keyboard.SwitchOption = ExtractSwitchOption(opt.Str)
	}
	if opt, ok := s.queryOption("input:repeat_delay"); ok && opt.Int > 0 {
		state.Keyboard.RepeatDelay = opt.Int
	}
	if opt, ok := s.queryOption("input:repeat_rate"); ok && opt.Int > 0 {
		state.Keyboard.RepeatRate = opt.Int
	}
	if opt, ok := s.queryOption("input:numlock_by_default"); ok {
		state.Keyboard.NumlockByDefault = opt.Int != 0
	}

	// Overlay persistent shell-override.lua values so UI always reflects saved intent.
	if cfg.Cursor.Theme != nil && *cfg.Cursor.Theme != "" {
		state.Cursor.Theme = *cfg.Cursor.Theme
	}
	if cfg.Cursor.Size != nil && *cfg.Cursor.Size > 0 {
		state.Cursor.Size = *cfg.Cursor.Size
	}
	if cfg.Cursor.InactiveTimeout != nil {
		state.Cursor.InactiveTimeout = *cfg.Cursor.InactiveTimeout
	}
	if cfg.Input.Sensitivity != nil {
		state.Mouse.Sensitivity = *cfg.Input.Sensitivity
	}
	if cfg.Input.AccelProfile != nil {
		state.Mouse.AccelProfile = *cfg.Input.AccelProfile
	}
	if cfg.Input.NaturalScroll != nil {
		state.Mouse.NaturalScroll = *cfg.Input.NaturalScroll
	}
	if cfg.Input.LeftHanded != nil {
		state.Mouse.LeftHanded = *cfg.Input.LeftHanded
	}
	if cfg.Input.Touchpad != nil {
		if cfg.Input.Touchpad.TapToClick != nil {
			state.Touchpad.TapToClick = *cfg.Input.Touchpad.TapToClick
		}
		if cfg.Input.Touchpad.NaturalScroll != nil {
			state.Touchpad.NaturalScroll = *cfg.Input.Touchpad.NaturalScroll
		}
		if cfg.Input.Touchpad.DisableWhileTyping != nil {
			state.Touchpad.DisableWhileTyping = *cfg.Input.Touchpad.DisableWhileTyping
		}
		if cfg.Input.Touchpad.ScrollFactor != nil {
			state.Touchpad.ScrollFactor = *cfg.Input.Touchpad.ScrollFactor
		}
	}
	if cfg.Input.KbLayout != nil && strings.TrimSpace(*cfg.Input.KbLayout) != "" {
		state.Keyboard.Layouts = parseLayoutList(*cfg.Input.KbLayout)
	}
	if cfg.Input.KbOptions != nil {
		state.Keyboard.SwitchOption = ExtractSwitchOption(*cfg.Input.KbOptions)
	}
	if cfg.Input.RepeatDelay != nil {
		state.Keyboard.RepeatDelay = *cfg.Input.RepeatDelay
	}
	if cfg.Input.RepeatRate != nil {
		state.Keyboard.RepeatRate = *cfg.Input.RepeatRate
	}
	if cfg.Input.NumlockByDefault != nil {
		state.Keyboard.NumlockByDefault = *cfg.Input.NumlockByDefault
	}

	return state
}

// Apply merges req into shell-override.lua (preserving monitors and untouched
// fields) and applies changes live to Hyprland and cursor config files.
func (s *Service) Apply(req ApplyRequest) error {
	s.mu.Lock()
	defer s.mu.Unlock()

	if !s.checkSupported() {
		return errors.New("MATUSHELL_OVERRIDE not active")
	}

	// Read current kb_options live if switchOption is changing so non-grp:* entries survive.
	var liveKbOptions string
	var hasLiveKbOptions bool
	if req.Keyboard != nil && req.Keyboard.SwitchOption != nil {
		if opt, ok := s.queryOption("input:kb_options"); ok {
			liveKbOptions = opt.Str
			hasLiveKbOptions = true
		}
	}

	var deltaInput hyproverride.InputSpec
	var deltaCursor hyproverride.CursorSpec
	var cursorThemeChanged bool
	var resetAccelProfile bool
	var effTheme string
	var effSize int

	updated, err := hyproverride.Update(s.backend.OverrideAt, func(cfg *hyproverride.Config) error {
		if req.Mouse != nil {
			if req.Mouse.Sensitivity != nil {
				v := *req.Mouse.Sensitivity
				if v < -1 {
					v = -1
				} else if v > 1 {
					v = 1
				}
				cfg.Input.Sensitivity = &v
				deltaInput.Sensitivity = &v
			}
			if req.Mouse.AccelProfile != nil {
				v := strings.TrimSpace(*req.Mouse.AccelProfile)
				if v == "" {
					cfg.Input.AccelProfile = nil
					resetAccelProfile = true
				} else {
					cfg.Input.AccelProfile = &v
					deltaInput.AccelProfile = &v
				}
			}
			if req.Mouse.NaturalScroll != nil {
				v := *req.Mouse.NaturalScroll
				cfg.Input.NaturalScroll = &v
				deltaInput.NaturalScroll = &v
			}
			if req.Mouse.LeftHanded != nil {
				v := *req.Mouse.LeftHanded
				cfg.Input.LeftHanded = &v
				deltaInput.LeftHanded = &v
			}
		}

		if req.Touchpad != nil {
			if cfg.Input.Touchpad == nil {
				cfg.Input.Touchpad = &hyproverride.TouchpadSpec{}
			}
			if deltaInput.Touchpad == nil {
				deltaInput.Touchpad = &hyproverride.TouchpadSpec{}
			}
			if req.Touchpad.TapToClick != nil {
				v := *req.Touchpad.TapToClick
				cfg.Input.Touchpad.TapToClick = &v
				deltaInput.Touchpad.TapToClick = &v
			}
			if req.Touchpad.NaturalScroll != nil {
				v := *req.Touchpad.NaturalScroll
				cfg.Input.Touchpad.NaturalScroll = &v
				deltaInput.Touchpad.NaturalScroll = &v
			}
			if req.Touchpad.DisableWhileTyping != nil {
				v := *req.Touchpad.DisableWhileTyping
				cfg.Input.Touchpad.DisableWhileTyping = &v
				deltaInput.Touchpad.DisableWhileTyping = &v
			}
			if req.Touchpad.ScrollFactor != nil {
				v := *req.Touchpad.ScrollFactor
				if v < 0.1 {
					v = 0.1
				}
				cfg.Input.Touchpad.ScrollFactor = &v
				deltaInput.Touchpad.ScrollFactor = &v
			}
		}

		if req.Keyboard != nil {
			if req.Keyboard.Layouts != nil {
				joined := strings.Join(parseLayoutList(strings.Join(*req.Keyboard.Layouts, ",")), ",")
				cfg.Input.KbLayout = &joined
				deltaInput.KbLayout = &joined
			}
			if req.Keyboard.SwitchOption != nil {
				existing := ""
				if cfg.Input.KbOptions != nil {
					existing = *cfg.Input.KbOptions
				} else if hasLiveKbOptions {
					existing = liveKbOptions
				}
				merged := MergeSwitchOption(existing, *req.Keyboard.SwitchOption)
				cfg.Input.KbOptions = &merged
				deltaInput.KbOptions = &merged
			}
			if req.Keyboard.RepeatDelay != nil {
				v := *req.Keyboard.RepeatDelay
				if v < 50 {
					v = 50
				}
				cfg.Input.RepeatDelay = &v
				deltaInput.RepeatDelay = &v
			}
			if req.Keyboard.RepeatRate != nil {
				v := *req.Keyboard.RepeatRate
				if v < 1 {
					v = 1
				}
				cfg.Input.RepeatRate = &v
				deltaInput.RepeatRate = &v
			}
			if req.Keyboard.NumlockByDefault != nil {
				v := *req.Keyboard.NumlockByDefault
				cfg.Input.NumlockByDefault = &v
				deltaInput.NumlockByDefault = &v
			}
		}

		if req.Cursor != nil {
			if req.Cursor.Theme != nil {
				v := sanitizeCursorTheme(*req.Cursor.Theme)
				cfg.Cursor.Theme = &v
				cursorThemeChanged = true
			}
			if req.Cursor.Size != nil {
				v := *req.Cursor.Size
				if v < 1 {
					v = 24
				}
				cfg.Cursor.Size = &v
				cursorThemeChanged = true
			}
			if req.Cursor.InactiveTimeout != nil {
				v := *req.Cursor.InactiveTimeout
				if v < 0 {
					v = 0
				}
				cfg.Cursor.InactiveTimeout = &v
				deltaCursor.InactiveTimeout = &v
			}
		}

		return nil
	})
	if err != nil {
		return err
	}

	if script := hyproverride.BuildInputEvalScript(deltaInput); script != "" {
		if _, err := s.backend.Query("eval " + script); err != nil {
			logger.Warnf("Input", "apply input eval failed: %v", err)
		}
	}
	if resetAccelProfile {
		if _, err := s.backend.Query("keyword input:accel_profile "); err != nil {
			logger.Warnf("Input", "reset accel_profile failed: %v", err)
		}
	}
	if script := hyproverride.BuildCursorEvalScript(deltaCursor); script != "" {
		if _, err := s.backend.Query("eval " + script); err != nil {
			logger.Warnf("Input", "apply cursor eval failed: %v", err)
		}
	}

	if cursorThemeChanged {
		effTheme = "Adwaita"
		if updated.Cursor.Theme != nil && *updated.Cursor.Theme != "" {
			effTheme = *updated.Cursor.Theme
		} else if envTheme := strings.TrimSpace(s.backend.GetEnv("XCURSOR_THEME")); envTheme != "" {
			effTheme = sanitizeCursorTheme(envTheme)
		} else if def := defaultThemeFromRoots(s.backend.IconRoots); def != "" {
			effTheme = sanitizeCursorTheme(def)
		}

		effSize = 24
		if updated.Cursor.Size != nil && *updated.Cursor.Size > 0 {
			effSize = *updated.Cursor.Size
		} else if envSize := strings.TrimSpace(s.backend.GetEnv("XCURSOR_SIZE")); envSize != "" {
			if n, err := strconv.Atoi(envSize); err == nil && n > 0 {
				effSize = n
			}
		}

		if _, err := s.backend.Query(fmt.Sprintf("setcursor %s %d", effTheme, effSize)); err != nil {
			logger.Warnf("Input", "setcursor failed: %v", err)
		}
		if err := applyCursorSystemFiles(s.backend.HomeDir, effTheme, effSize, s.backend.RunCmd); err != nil {
			logger.Warnf("Input", "apply cursor system files failed: %v", err)
		}
	}

	return nil
}

// Reset clears the input and cursor sections in shell-override.lua while
// preserving monitors, then triggers a full Hyprland reload.
func (s *Service) Reset() error {
	s.mu.Lock()
	defer s.mu.Unlock()

	_, err := hyproverride.Update(s.backend.OverrideAt, func(cfg *hyproverride.Config) error {
		cfg.Input = hyproverride.InputSpec{}
		cfg.Cursor = hyproverride.CursorSpec{}
		return nil
	})
	if err != nil {
		return err
	}

	if _, err := s.backend.Query("reload"); err != nil {
		logger.Warnf("Input", "reload after reset_input failed: %v", err)
	}
	return nil
}

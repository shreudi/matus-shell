package hyproverride

import (
	"path/filepath"
	"strings"
	"testing"
)

func f64p(v float64) *float64 { return &v }
func intp(v int) *int         { return &v }
func boolp(v bool) *bool      { return &v }
func strp(v string) *string   { return &v }

func TestSerializeAndParseRoundTrip(t *testing.T) {
	tests := []struct {
		name string
		cfg  Config
	}{
		{
			name: "empty config",
			cfg:  Config{Monitors: map[string]MonitorSpec{}},
		},
		{
			name: "monitors input touchpad and cursor",
			cfg: Config{
				Monitors: map[string]MonitorSpec{
					"DP-3": {
						Output:        "DP-3",
						Mode:          "1920x1080@200.00",
						Position:      "0x0",
						Scale:         f64p(1.25),
						Transform:     intp(0),
						Disabled:      boolp(false),
						Mirror:        strp(""),
						Vrr:           intp(2),
						Bitdepth:      intp(10),
						CM:            "hdr",
						SdrBrightness: f64p(1.15),
						SdrSaturation: f64p(1.05),
					},
				},
				Input: InputSpec{
					Sensitivity:      f64p(-0.25),
					AccelProfile:     strp("flat"),
					NaturalScroll:    boolp(false),
					LeftHanded:       boolp(true),
					KbLayout:         strp("us,de"),
					KbOptions:        strp("caps:escape,grp:alt_shift_toggle"),
					RepeatDelay:      intp(220),
					RepeatRate:       intp(40),
					NumlockByDefault: boolp(true),
					Touchpad: &TouchpadSpec{
						TapToClick:         boolp(true),
						NaturalScroll:      boolp(true),
						DisableWhileTyping: boolp(false),
						ScrollFactor:       f64p(0.5),
					},
				},
				Cursor: CursorSpec{
					Theme:           strp("Bibata-Modern-Ice"),
					Size:            intp(28),
					InactiveTimeout: intp(5),
				},
			},
		},
		{
			name: "input only with omitted accel profile",
			cfg: Config{
				Monitors: map[string]MonitorSpec{},
				Input: InputSpec{
					KbOptions: strp(""),
					Touchpad: &TouchpadSpec{
						TapToClick: boolp(false),
					},
				},
			},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			lua := Serialize(tc.cfg)
			if !strings.Contains(lua, "hl.monitor(mon)") {
				t.Fatalf("expected hl.monitor loop in serialized lua:\n%s", lua)
			}
			if !strings.Contains(lua, "hl.config({ input = M.input })") {
				t.Fatalf("expected hl.config input block in serialized lua:\n%s", lua)
			}
			if !strings.Contains(lua, "hl.config({ cursor = { inactive_timeout = M.cursor.inactive_timeout } })") {
				t.Fatalf("expected hl.config cursor block in serialized lua:\n%s", lua)
			}

			got := Parse(lua)
			if len(got.Monitors) != len(tc.cfg.Monitors) {
				t.Fatalf("monitors count mismatch: got %d, want %d\nlua:\n%s", len(got.Monitors), len(tc.cfg.Monitors), lua)
			}
			for k, wantMon := range tc.cfg.Monitors {
				gotMon, ok := got.Monitors[k]
				if !ok {
					t.Fatalf("missing monitor %q", k)
				}
				if gotMon.Mode != wantMon.Mode || gotMon.Position != wantMon.Position || gotMon.CM != wantMon.CM {
					t.Fatalf("monitor %q mismatch: got %+v, want %+v", k, gotMon, wantMon)
				}
			}

			assertFloatPtr(t, "input.sensitivity", got.Input.Sensitivity, tc.cfg.Input.Sensitivity)
			assertStrPtr(t, "input.accel_profile", got.Input.AccelProfile, tc.cfg.Input.AccelProfile)
			assertBoolPtr(t, "input.natural_scroll", got.Input.NaturalScroll, tc.cfg.Input.NaturalScroll)
			assertBoolPtr(t, "input.left_handed", got.Input.LeftHanded, tc.cfg.Input.LeftHanded)
			assertStrPtr(t, "input.kb_layout", got.Input.KbLayout, tc.cfg.Input.KbLayout)
			assertStrPtr(t, "input.kb_options", got.Input.KbOptions, tc.cfg.Input.KbOptions)
			assertIntPtr(t, "input.repeat_delay", got.Input.RepeatDelay, tc.cfg.Input.RepeatDelay)
			assertIntPtr(t, "input.repeat_rate", got.Input.RepeatRate, tc.cfg.Input.RepeatRate)
			assertBoolPtr(t, "input.numlock_by_default", got.Input.NumlockByDefault, tc.cfg.Input.NumlockByDefault)

			if tc.cfg.Input.Touchpad == nil {
				if got.Input.Touchpad != nil {
					t.Fatalf("expected nil touchpad, got %+v", got.Input.Touchpad)
				}
			} else {
				if got.Input.Touchpad == nil {
					t.Fatalf("expected non-nil touchpad")
				}
				assertBoolPtr(t, "touchpad.tap-to-click", got.Input.Touchpad.TapToClick, tc.cfg.Input.Touchpad.TapToClick)
				assertBoolPtr(t, "touchpad.natural_scroll", got.Input.Touchpad.NaturalScroll, tc.cfg.Input.Touchpad.NaturalScroll)
				assertBoolPtr(t, "touchpad.disable_while_typing", got.Input.Touchpad.DisableWhileTyping, tc.cfg.Input.Touchpad.DisableWhileTyping)
				assertFloatPtr(t, "touchpad.scroll_factor", got.Input.Touchpad.ScrollFactor, tc.cfg.Input.Touchpad.ScrollFactor)
			}

			assertStrPtr(t, "cursor.theme", got.Cursor.Theme, tc.cfg.Cursor.Theme)
			assertIntPtr(t, "cursor.size", got.Cursor.Size, tc.cfg.Cursor.Size)
			assertIntPtr(t, "cursor.inactive_timeout", got.Cursor.InactiveTimeout, tc.cfg.Cursor.InactiveTimeout)
		})
	}
}

func TestUpdatePreservesSiblingSections(t *testing.T) {
	path := filepath.Join(t.TempDir(), "shell-override.lua")

	_, err := Update(path, func(cfg *Config) error {
		cfg.Monitors["DP-1"] = MonitorSpec{Output: "DP-1", Mode: "2560x1440@144.00", Position: "0x0"}
		return nil
	})
	if err != nil {
		t.Fatalf("update monitors failed: %v", err)
	}

	_, err = Update(path, func(cfg *Config) error {
		cfg.Input.KbLayout = strp("us,de")
		cfg.Cursor.Theme = strp("Adwaita")
		cfg.Cursor.Size = intp(24)
		return nil
	})
	if err != nil {
		t.Fatalf("update input failed: %v", err)
	}

	// Update monitors again; input and cursor must survive.
	_, err = Update(path, func(cfg *Config) error {
		cfg.Monitors = map[string]MonitorSpec{
			"HDMI-A-1": {Output: "HDMI-A-1", Mode: "1920x1080@60.00", Position: "0x0"},
		}
		return nil
	})
	if err != nil {
		t.Fatalf("second monitor update failed: %v", err)
	}

	got, err := Load(path)
	if err != nil {
		t.Fatalf("Load failed: %v", err)
	}
	if _, ok := got.Monitors["HDMI-A-1"]; !ok {
		t.Fatalf("expected HDMI-A-1 in monitors: %+v", got.Monitors)
	}
	if _, ok := got.Monitors["DP-1"]; ok {
		t.Fatalf("expected DP-1 removed from monitors: %+v", got.Monitors)
	}
	assertStrPtr(t, "input.kb_layout", got.Input.KbLayout, strp("us,de"))
	assertStrPtr(t, "cursor.theme", got.Cursor.Theme, strp("Adwaita"))
	assertIntPtr(t, "cursor.size", got.Cursor.Size, intp(24))
}

func TestParseIgnoresCommentsAndStringsWithBraces(t *testing.T) {
	src := `-- input = { sensitivity = 0.99 }
--[[
cursor = { theme = "Wrong", size = 99 }
]]
local note = "input = { left_handed = true }"
local M = {
    monitors = {
        ["DP-1"] = {
            output = "DP-1",
            mirror = "a}b",
            mode = "1920x1080@60.00",
        },
    },
    input = {
        sensitivity = -0.25,
        -- left_handed = true,
    },
    cursor = {
        theme = "Bibata",
        size = 32,
    },
}
return M
`
	cfg := Parse(src)
	mon, ok := cfg.Monitors["DP-1"]
	if !ok {
		t.Fatalf("expected DP-1 monitor, got %+v", cfg.Monitors)
	}
	assertStrPtr(t, "monitor.mirror", mon.Mirror, strp("a}b"))
	if mon.Mode != "1920x1080@60.00" {
		t.Fatalf("monitor.mode = %q, want 1920x1080@60.00", mon.Mode)
	}
	assertFloatPtr(t, "input.sensitivity", cfg.Input.Sensitivity, func() *float64 { v := -0.25; return &v }())
	assertStrPtr(t, "cursor.theme", cfg.Cursor.Theme, strp("Bibata"))
	assertIntPtr(t, "cursor.size", cfg.Cursor.Size, intp(32))
}

func TestWindowsSpecRoundTrip(t *testing.T) {
	want := Config{
		Monitors: map[string]MonitorSpec{},
		Windows: WindowsSpec{
			AnimationsEnabled:   boolp(false),
			AnimationProfile:    strp("simple"),
			AnimationSpeed:      intp(6),
			WorkspaceStyle:      strp("slidefade"),
			TilingLayout:        strp("scrolling"),
			GapsIn:              intp(8),
			GapsOut:             intp(20),
			GapsWorkspaces:      intp(24),
			SingleWindowGapsOut: intp(40),
			Rounding:            intp(16),
			RoundingPower:       f64p(4.5),
			BorderSize:          intp(2),
			OpacitySingleMode:   boolp(true),
			SingleWindowOpacity: f64p(0.95),
			ActiveOpacity:       f64p(0.9),
			InactiveOpacity:     f64p(0.8),
			Dwindle: &DwindleSpec{
				PreserveSplit: boolp(false),
				SmartSplit:    boolp(true),
				SmartResizing: boolp(false),
			},
			Master: &MasterSpec{
				Mfact:       f64p(0.55),
				Orientation: strp("left"),
				NewStatus:   strp("slave"),
			},
			Scrolling: &ScrollingSpec{
				ColumnWidth:           f64p(0.75),
				FullscreenOnOneColumn: boolp(false),
				FocusFitMethod:        intp(1),
				FollowFocus:           boolp(false),
				FollowMinVisible:      f64p(0.25),
				ExplicitColumnWidths:  strp("0.33, 0.5, 0.67, 1.0"),
				Direction:             strp("right"),
			},
			Blur: &BlurSpec{
				Enabled:          boolp(true),
				Size:             intp(12),
				Passes:           intp(4),
				Xray:             boolp(true),
				Special:          boolp(true),
				Popups:           boolp(false),
				InputMethods:     boolp(false),
				Noise:            f64p(0.0117),
				Brightness:       f64p(0.95),
				Contrast:         f64p(0.91),
				Vibrancy:         f64p(0.25),
				VibrancyDarkness: f64p(0.15),
			},
			Shadow: &ShadowSpec{
				Enabled:     boolp(false),
				Range:       intp(30),
				RenderPower: intp(3),
				Offset:      strp("2 4"),
			},
			MotionBlur: &MotionBlurSpec{
				Enabled: boolp(true),
				Samples: intp(9),
			},
			Wobble: &WobbleSpec{
				Enabled:         boolp(false),
				Mesh:            intp(16),
				Stiffness:       f64p(320.5),
				Damping:         f64p(18.25),
				Mass:            f64p(1.2),
				Intensity:       f64p(0.22),
				ValueEpsilon:    f64p(0.05),
				VelocityEpsilon: f64p(0.08),
			},
		},
	}

	lua := Serialize(want)
	for _, key := range []string{
		"windows = {",
		"animations_enabled = false",
		`animation_profile = "simple"`,
		"animation_speed = 6",
		`workspace_style = "slidefade"`,
		`tiling_layout = "scrolling"`,
		"gaps_in = 8",
		"gaps_out = 20",
		"gaps_workspaces = 24",
		"single_window_gaps_out = 40",
		"rounding = 16",
		"rounding_power = 4.5",
		"border_size = 2",
		"opacity_single_mode = true",
		"single_window_opacity = 0.95",
		"active_opacity = 0.9",
		"inactive_opacity = 0.8",
		"dwindle = {",
		"master = {",
		"scrolling = {",
		"blur = {",
		"shadow = {",
		"motion_blur = {",
		"wobble = {",
		"vibrancy_darkness = 0.15",
		"value_epsilon = 0.05",
		"velocity_epsilon = 0.08",
	} {
		if !strings.Contains(lua, key) {
			t.Fatalf("expected %q in serialized lua:\n%s", key, lua)
		}
	}

	got := Parse(lua)
	w := got.Windows
	ww := want.Windows

	assertBoolPtr(t, "windows.animations_enabled", w.AnimationsEnabled, ww.AnimationsEnabled)
	assertStrPtr(t, "windows.animation_profile", w.AnimationProfile, ww.AnimationProfile)
	assertIntPtr(t, "windows.animation_speed", w.AnimationSpeed, ww.AnimationSpeed)
	assertStrPtr(t, "windows.workspace_style", w.WorkspaceStyle, ww.WorkspaceStyle)
	assertStrPtr(t, "windows.tiling_layout", w.TilingLayout, ww.TilingLayout)
	assertIntPtr(t, "windows.gaps_in", w.GapsIn, ww.GapsIn)
	assertIntPtr(t, "windows.gaps_out", w.GapsOut, ww.GapsOut)
	assertIntPtr(t, "windows.gaps_workspaces", w.GapsWorkspaces, ww.GapsWorkspaces)
	assertIntPtr(t, "windows.single_window_gaps_out", w.SingleWindowGapsOut, ww.SingleWindowGapsOut)
	assertIntPtr(t, "windows.rounding", w.Rounding, ww.Rounding)
	assertFloatPtr(t, "windows.rounding_power", w.RoundingPower, ww.RoundingPower)
	assertIntPtr(t, "windows.border_size", w.BorderSize, ww.BorderSize)
	assertBoolPtr(t, "windows.opacity_single_mode", w.OpacitySingleMode, ww.OpacitySingleMode)
	assertFloatPtr(t, "windows.single_window_opacity", w.SingleWindowOpacity, ww.SingleWindowOpacity)
	assertFloatPtr(t, "windows.active_opacity", w.ActiveOpacity, ww.ActiveOpacity)
	assertFloatPtr(t, "windows.inactive_opacity", w.InactiveOpacity, ww.InactiveOpacity)

	if w.Dwindle == nil {
		t.Fatalf("expected non-nil dwindle")
	}
	assertBoolPtr(t, "dwindle.preserve_split", w.Dwindle.PreserveSplit, ww.Dwindle.PreserveSplit)
	assertBoolPtr(t, "dwindle.smart_split", w.Dwindle.SmartSplit, ww.Dwindle.SmartSplit)
	assertBoolPtr(t, "dwindle.smart_resizing", w.Dwindle.SmartResizing, ww.Dwindle.SmartResizing)

	if w.Master == nil {
		t.Fatalf("expected non-nil master")
	}
	assertFloatPtr(t, "master.mfact", w.Master.Mfact, ww.Master.Mfact)
	assertStrPtr(t, "master.orientation", w.Master.Orientation, ww.Master.Orientation)
	assertStrPtr(t, "master.new_status", w.Master.NewStatus, ww.Master.NewStatus)

	if w.Scrolling == nil {
		t.Fatalf("expected non-nil scrolling")
	}
	assertFloatPtr(t, "scrolling.column_width", w.Scrolling.ColumnWidth, ww.Scrolling.ColumnWidth)
	assertBoolPtr(t, "scrolling.fullscreen_on_one_column", w.Scrolling.FullscreenOnOneColumn, ww.Scrolling.FullscreenOnOneColumn)
	assertIntPtr(t, "scrolling.focus_fit_method", w.Scrolling.FocusFitMethod, ww.Scrolling.FocusFitMethod)
	assertBoolPtr(t, "scrolling.follow_focus", w.Scrolling.FollowFocus, ww.Scrolling.FollowFocus)
	assertFloatPtr(t, "scrolling.follow_min_visible", w.Scrolling.FollowMinVisible, ww.Scrolling.FollowMinVisible)
	assertStrPtr(t, "scrolling.explicit_column_widths", w.Scrolling.ExplicitColumnWidths, ww.Scrolling.ExplicitColumnWidths)
	assertStrPtr(t, "scrolling.direction", w.Scrolling.Direction, ww.Scrolling.Direction)

	if w.Blur == nil {
		t.Fatalf("expected non-nil blur")
	}
	assertBoolPtr(t, "blur.enabled", w.Blur.Enabled, ww.Blur.Enabled)
	assertIntPtr(t, "blur.size", w.Blur.Size, ww.Blur.Size)
	assertIntPtr(t, "blur.passes", w.Blur.Passes, ww.Blur.Passes)
	assertBoolPtr(t, "blur.xray", w.Blur.Xray, ww.Blur.Xray)
	assertBoolPtr(t, "blur.special", w.Blur.Special, ww.Blur.Special)
	assertBoolPtr(t, "blur.popups", w.Blur.Popups, ww.Blur.Popups)
	assertBoolPtr(t, "blur.input_methods", w.Blur.InputMethods, ww.Blur.InputMethods)
	assertFloatPtr(t, "blur.noise", w.Blur.Noise, ww.Blur.Noise)
	assertFloatPtr(t, "blur.brightness", w.Blur.Brightness, ww.Blur.Brightness)
	assertFloatPtr(t, "blur.contrast", w.Blur.Contrast, ww.Blur.Contrast)
	assertFloatPtr(t, "blur.vibrancy", w.Blur.Vibrancy, ww.Blur.Vibrancy)
	assertFloatPtr(t, "blur.vibrancy_darkness", w.Blur.VibrancyDarkness, ww.Blur.VibrancyDarkness)

	if w.Shadow == nil {
		t.Fatalf("expected non-nil shadow")
	}
	assertBoolPtr(t, "shadow.enabled", w.Shadow.Enabled, ww.Shadow.Enabled)
	assertIntPtr(t, "shadow.range", w.Shadow.Range, ww.Shadow.Range)
	assertIntPtr(t, "shadow.render_power", w.Shadow.RenderPower, ww.Shadow.RenderPower)
	assertStrPtr(t, "shadow.offset", w.Shadow.Offset, ww.Shadow.Offset)

	if w.MotionBlur == nil {
		t.Fatalf("expected non-nil motion_blur")
	}
	assertBoolPtr(t, "motion_blur.enabled", w.MotionBlur.Enabled, ww.MotionBlur.Enabled)
	assertIntPtr(t, "motion_blur.samples", w.MotionBlur.Samples, ww.MotionBlur.Samples)

	if w.Wobble == nil {
		t.Fatalf("expected non-nil wobble")
	}
	assertBoolPtr(t, "wobble.enabled", w.Wobble.Enabled, ww.Wobble.Enabled)
	assertIntPtr(t, "wobble.mesh", w.Wobble.Mesh, ww.Wobble.Mesh)
	assertFloatPtr(t, "wobble.stiffness", w.Wobble.Stiffness, ww.Wobble.Stiffness)
	assertFloatPtr(t, "wobble.damping", w.Wobble.Damping, ww.Wobble.Damping)
	assertFloatPtr(t, "wobble.mass", w.Wobble.Mass, ww.Wobble.Mass)
	assertFloatPtr(t, "wobble.intensity", w.Wobble.Intensity, ww.Wobble.Intensity)
	assertFloatPtr(t, "wobble.value_epsilon", w.Wobble.ValueEpsilon, ww.Wobble.ValueEpsilon)
	assertFloatPtr(t, "wobble.velocity_epsilon", w.Wobble.VelocityEpsilon, ww.Wobble.VelocityEpsilon)
}

func TestWindowsSpecCloneAndIsEmpty(t *testing.T) {
	var empty WindowsSpec
	if !empty.IsEmpty() {
		t.Fatalf("expected zero WindowsSpec to be empty")
	}
	empty.Blur = &BlurSpec{}
	if !empty.IsEmpty() {
		t.Fatalf("expected WindowsSpec with empty BlurSpec to be empty")
	}

	orig := WindowsSpec{
		Rounding: intp(12),
		Blur:     &BlurSpec{Size: intp(10)},
	}
	cloned := orig.Clone()
	*cloned.Rounding = 24
	*cloned.Blur.Size = 20
	if *orig.Rounding != 12 || *orig.Blur.Size != 10 {
		t.Fatalf("Clone mutated original: %+v", orig)
	}
}

func TestQuoteUnquoteLuaRoundTrip(t *testing.T) {
	tests := []struct {
		name string
		in   string
	}{
		{name: "plain", in: "DP-3"},
		{name: "quote", in: `foo"bar`},
		{name: "backslash", in: `foo\bar`},
		{name: "escaped backslash before quote", in: `foo\"bar`},
		{name: "trailing backslash", in: `foo\`},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			quoted := QuoteLua(tc.in)
			inner := strings.TrimSuffix(strings.TrimPrefix(quoted, `"`), `"`)
			if got := UnquoteLua(inner); got != tc.in {
				t.Fatalf("round-trip %q -> %q -> %q, want %q", tc.in, quoted, got, tc.in)
			}
		})
	}
}

func assertBoolPtr(t *testing.T, label string, got, want *bool) {
	t.Helper()
	if (got == nil) != (want == nil) || (got != nil && *got != *want) {
		t.Fatalf("%s mismatch: got %v, want %v", label, fmtBool(got), fmtBool(want))
	}
}

func assertIntPtr(t *testing.T, label string, got, want *int) {
	t.Helper()
	if (got == nil) != (want == nil) || (got != nil && *got != *want) {
		t.Fatalf("%s mismatch: got %v, want %v", label, got, want)
	}
}

func assertFloatPtr(t *testing.T, label string, got, want *float64) {
	t.Helper()
	if (got == nil) != (want == nil) || (got != nil && *got != *want) {
		t.Fatalf("%s mismatch: got %v, want %v", label, got, want)
	}
}

func assertStrPtr(t *testing.T, label string, got, want *string) {
	t.Helper()
	if (got == nil) != (want == nil) || (got != nil && *got != *want) {
		t.Fatalf("%s mismatch: got %v, want %v", label, got, want)
	}
}

func fmtBool(b *bool) any {
	if b == nil {
		return nil
	}
	return *b
}

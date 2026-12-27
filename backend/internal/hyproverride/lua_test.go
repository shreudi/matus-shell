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

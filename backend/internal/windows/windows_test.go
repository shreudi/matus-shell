package windows

import (
	"errors"
	"math"
	"path/filepath"
	"slices"
	"sync"
	"testing"

	"matus/internal/hyproverride"
)

func boolp(v bool) *bool      { return &v }
func intp(v int) *int         { return &v }
func f64p(v float64) *float64 { return &v }
func strp(v string) *string   { return &v }

func TestGetDefaultsAndMergedOverrides(t *testing.T) {
	overridePath := filepath.Join(t.TempDir(), "shell-override.lua")
	if _, err := hyproverride.Update(overridePath, func(cfg *hyproverride.Config) error {
		cfg.Windows = hyproverride.WindowsSpec{
			Rounding: intp(24),
			Blur:     &hyproverride.BlurSpec{Size: intp(14)},
		}
		return nil
	}); err != nil {
		t.Fatalf("seed override: %v", err)
	}

	svc := newWithBackend(nil, Backend{
		OverrideAt: overridePath,
		Query: func(cmd string) ([]byte, error) {
			if cmd == "repl return tostring(MATUSHELL_OVERRIDE or 0)" {
				return []byte("1"), nil
			}
			return []byte("ok"), nil
		},
	})

	res := svc.Get()
	if !res.OverrideActive {
		t.Fatalf("expected overrideActive true")
	}
	if !res.HasOverrides {
		t.Fatalf("expected hasOverrides true")
	}
	if res.Defaults.Rounding != 18 {
		t.Fatalf("defaults.rounding = %d, want 18", res.Defaults.Rounding)
	}
	if res.State.Rounding != 24 {
		t.Fatalf("state.rounding = %d, want 24", res.State.Rounding)
	}
	if res.State.Blur.Size != 14 {
		t.Fatalf("state.blur.size = %d, want 14", res.State.Blur.Size)
	}
	if res.State.Blur.Passes != res.Defaults.Blur.Passes {
		t.Fatalf("state.blur.passes = %d, want default %d", res.State.Blur.Passes, res.Defaults.Blur.Passes)
	}
	if res.Overrides.Rounding == nil || *res.Overrides.Rounding != 24 {
		t.Fatalf("unexpected overrides.rounding: %v", res.Overrides.Rounding)
	}
}

func TestSetReloadsConfig(t *testing.T) {
	overridePath := filepath.Join(t.TempDir(), "shell-override.lua")

	// Seed a monitor so we verify sibling sections are preserved.
	if _, err := hyproverride.Update(overridePath, func(cfg *hyproverride.Config) error {
		cfg.Monitors["DP-1"] = hyproverride.MonitorSpec{Output: "DP-1", Mode: "2560x1440@144.00", Position: "0x0"}
		return nil
	}); err != nil {
		t.Fatalf("seed monitors: %v", err)
	}

	var mu sync.Mutex
	var cmds []string
	svc := newWithBackend(nil, Backend{
		OverrideAt: overridePath,
		Query: func(cmd string) ([]byte, error) {
			mu.Lock()
			cmds = append(cmds, cmd)
			mu.Unlock()
			if cmd == "repl return tostring(MATUSHELL_OVERRIDE or 0)" {
				return []byte("1"), nil
			}
			return []byte("ok"), nil
		},
	})

	if err := svc.Set(hyproverride.WindowsSpec{
		Rounding:      intp(12),
		ActiveOpacity: f64p(0.95),
		Blur:          &hyproverride.BlurSpec{Size: intp(8), Enabled: boolp(false)},
		Dwindle:       &hyproverride.DwindleSpec{PreserveSplit: boolp(false)},
	}); err != nil {
		t.Fatalf("Set live keywords failed: %v", err)
	}

	if !slices.Contains(cmds, "reload") {
		t.Fatalf("expected reload command in %v", cmds)
	}

	// Profile/style change must trigger reload.
	cmds = nil
	if err := svc.Set(hyproverride.WindowsSpec{
		AnimationProfile: strp("simple"),
	}); err != nil {
		t.Fatalf("Set reload failed: %v", err)
	}
	if !slices.Contains(cmds, "reload") {
		t.Fatalf("expected reload command in %v", cmds)
	}

	// Verify sibling monitor preserved and previous windows overrides retained.
	cfg, err := hyproverride.Load(overridePath)
	if err != nil {
		t.Fatalf("Load failed: %v", err)
	}
	if _, ok := cfg.Monitors["DP-1"]; !ok {
		t.Fatalf("expected DP-1 preserved")
	}
	if cfg.Windows.Rounding == nil || *cfg.Windows.Rounding != 12 {
		t.Fatalf("expected rounding 12 retained, got %v", cfg.Windows.Rounding)
	}
	if cfg.Windows.AnimationProfile == nil || *cfg.Windows.AnimationProfile != "simple" {
		t.Fatalf("expected animationProfile simple, got %v", cfg.Windows.AnimationProfile)
	}
}

func TestSetRejectedWhenOverrideInactive(t *testing.T) {
	overridePath := filepath.Join(t.TempDir(), "shell-override.lua")
	svc := newWithBackend(nil, Backend{
		OverrideAt: overridePath,
		Query: func(cmd string) ([]byte, error) {
			return []byte("0"), nil
		},
	})

	if err := svc.Set(hyproverride.WindowsSpec{Rounding: intp(10)}); err == nil {
		t.Fatalf("expected error when MATUSHELL_OVERRIDE is inactive")
	}
	if err := svc.Reset(nil); err == nil {
		t.Fatalf("expected Reset error when MATUSHELL_OVERRIDE is inactive")
	}
}

func TestSetValidation(t *testing.T) {
	tests := []struct {
		name    string
		patch   hyproverride.WindowsSpec
		wantErr bool
	}{
		{name: "valid patch", patch: hyproverride.WindowsSpec{AnimationProfile: strp("simple"), ActiveOpacity: f64p(0.95)}, wantErr: false},
		{name: "valid m3-emphasized", patch: hyproverride.WindowsSpec{AnimationProfile: strp("m3-emphasized")}, wantErr: false},
		{name: "nan opacity", patch: hyproverride.WindowsSpec{ActiveOpacity: f64p(math.NaN())}, wantErr: true},
		{name: "pos inf blur noise", patch: hyproverride.WindowsSpec{Blur: &hyproverride.BlurSpec{Noise: f64p(math.Inf(1))}}, wantErr: true},
		{name: "neg inf wobble stiffness", patch: hyproverride.WindowsSpec{Wobble: &hyproverride.WobbleSpec{Stiffness: f64p(math.Inf(-1))}}, wantErr: true},
		{name: "invalid animationProfile", patch: hyproverride.WindowsSpec{AnimationProfile: strp("bogus")}, wantErr: true},
		{name: "invalid workspaceStyle", patch: hyproverride.WindowsSpec{WorkspaceStyle: strp("flip")}, wantErr: true},
		{name: "invalid tilingLayout", patch: hyproverride.WindowsSpec{TilingLayout: strp("floating")}, wantErr: true},
		{name: "invalid master.orientation", patch: hyproverride.WindowsSpec{Master: &hyproverride.MasterSpec{Orientation: strp("diagonal")}}, wantErr: true},
		{name: "invalid master.newStatus", patch: hyproverride.WindowsSpec{Master: &hyproverride.MasterSpec{NewStatus: strp("other")}}, wantErr: true},
		{name: "invalid scrolling.direction", patch: hyproverride.WindowsSpec{Scrolling: &hyproverride.ScrollingSpec{Direction: strp("outward")}}, wantErr: true},
		{name: "opacity above 1", patch: hyproverride.WindowsSpec{ActiveOpacity: f64p(1.5)}, wantErr: true},
		{name: "opacity below 0", patch: hyproverride.WindowsSpec{InactiveOpacity: f64p(-0.1)}, wantErr: true},
		{name: "negative gapsIn", patch: hyproverride.WindowsSpec{GapsIn: intp(-1)}, wantErr: true},
		{name: "negative blur passes", patch: hyproverride.WindowsSpec{Blur: &hyproverride.BlurSpec{Passes: intp(-1)}}, wantErr: true},
		{name: "zero wobble mesh", patch: hyproverride.WindowsSpec{Wobble: &hyproverride.WobbleSpec{Mesh: intp(0)}}, wantErr: true},
		{name: "master.mfact too low", patch: hyproverride.WindowsSpec{Master: &hyproverride.MasterSpec{Mfact: f64p(0.01)}}, wantErr: true},
		{name: "master.mfact too high", patch: hyproverride.WindowsSpec{Master: &hyproverride.MasterSpec{Mfact: f64p(0.99)}}, wantErr: true},
		{name: "scrolling.columnWidth too low", patch: hyproverride.WindowsSpec{Scrolling: &hyproverride.ScrollingSpec{ColumnWidth: f64p(0.05)}}, wantErr: true},
		{name: "scrolling.followMinVisible above 1", patch: hyproverride.WindowsSpec{Scrolling: &hyproverride.ScrollingSpec{FollowMinVisible: f64p(1.2)}}, wantErr: true},
		{name: "scrolling.focusFitMethod invalid", patch: hyproverride.WindowsSpec{Scrolling: &hyproverride.ScrollingSpec{FocusFitMethod: intp(2)}}, wantErr: true},
		{name: "scrolling.focusFitMethod negative", patch: hyproverride.WindowsSpec{Scrolling: &hyproverride.ScrollingSpec{FocusFitMethod: intp(-1)}}, wantErr: true},
		{name: "blur.brightness negative", patch: hyproverride.WindowsSpec{Blur: &hyproverride.BlurSpec{Brightness: f64p(-0.1)}}, wantErr: true},
		{name: "blur.contrast above 2", patch: hyproverride.WindowsSpec{Blur: &hyproverride.BlurSpec{Contrast: f64p(2.5)}}, wantErr: true},
		{name: "motionBlur.samples zero", patch: hyproverride.WindowsSpec{MotionBlur: &hyproverride.MotionBlurSpec{Samples: intp(0)}}, wantErr: true},
		{name: "wobble.stiffness zero", patch: hyproverride.WindowsSpec{Wobble: &hyproverride.WobbleSpec{Stiffness: f64p(0)}}, wantErr: true},
		{name: "wobble.mass zero", patch: hyproverride.WindowsSpec{Wobble: &hyproverride.WobbleSpec{Mass: f64p(0)}}, wantErr: true},
		{name: "wobble.mass negative", patch: hyproverride.WindowsSpec{Wobble: &hyproverride.WobbleSpec{Mass: f64p(-1)}}, wantErr: true},
		{name: "wobble.damping negative", patch: hyproverride.WindowsSpec{Wobble: &hyproverride.WobbleSpec{Damping: f64p(-0.5)}}, wantErr: true},
		{name: "wobble.intensity negative", patch: hyproverride.WindowsSpec{Wobble: &hyproverride.WobbleSpec{Intensity: f64p(-0.1)}}, wantErr: true},
		{name: "wobble.valueEpsilon negative", patch: hyproverride.WindowsSpec{Wobble: &hyproverride.WobbleSpec{ValueEpsilon: f64p(-0.001)}}, wantErr: true},
		{name: "wobble.velocityEpsilon negative", patch: hyproverride.WindowsSpec{Wobble: &hyproverride.WobbleSpec{VelocityEpsilon: f64p(-0.001)}}, wantErr: true},
		{name: "valid new bounds", patch: hyproverride.WindowsSpec{
			Master:     &hyproverride.MasterSpec{Mfact: f64p(0.55)},
			Scrolling:  &hyproverride.ScrollingSpec{ColumnWidth: f64p(0.5), FollowMinVisible: f64p(0.4), FocusFitMethod: intp(1)},
			Blur:       &hyproverride.BlurSpec{Brightness: f64p(0.8), Contrast: f64p(0.9)},
			MotionBlur: &hyproverride.MotionBlurSpec{Samples: intp(4)},
			Wobble:     &hyproverride.WobbleSpec{Stiffness: f64p(180), Damping: f64p(18), Mass: f64p(1), Intensity: f64p(1), ValueEpsilon: f64p(0.001), VelocityEpsilon: f64p(0.001)},
		}, wantErr: false},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			svc := newWithBackend(nil, Backend{
				OverrideAt: filepath.Join(t.TempDir(), "shell-override.lua"),
				Query: func(cmd string) ([]byte, error) {
					if cmd == "repl return tostring(MATUSHELL_OVERRIDE or 0)" {
						return []byte("1"), nil
					}
					return []byte("ok"), nil
				},
			})
			err := svc.Set(tc.patch)
			if tc.wantErr && err == nil {
				t.Fatalf("expected error, got nil")
			}
			if !tc.wantErr && err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
		})
	}
}

func TestResetFieldsAndAll(t *testing.T) {
	overridePath := filepath.Join(t.TempDir(), "shell-override.lua")
	if _, err := hyproverride.Update(overridePath, func(cfg *hyproverride.Config) error {
		cfg.Monitors["DP-1"] = hyproverride.MonitorSpec{Output: "DP-1", Mode: "1920x1080@60.00", Position: "0x0"}
		cfg.Windows = hyproverride.WindowsSpec{
			Rounding: intp(24),
			GapsIn:   intp(8),
			Blur:     &hyproverride.BlurSpec{Size: intp(16)},
			Dwindle:  &hyproverride.DwindleSpec{PreserveSplit: boolp(false), SmartSplit: boolp(true)},
		}
		return nil
	}); err != nil {
		t.Fatalf("seed override: %v", err)
	}

	var cmds []string
	svc := newWithBackend(nil, Backend{
		OverrideAt: overridePath,
		Query: func(cmd string) ([]byte, error) {
			cmds = append(cmds, cmd)
			if cmd == "repl return tostring(MATUSHELL_OVERRIDE or 0)" {
				return []byte("1"), nil
			}
			return []byte("ok"), nil
		},
	})

	if err := svc.Reset([]string{"rounding", "blur.size", "dwindle.preserveSplit"}); err != nil {
		t.Fatalf("partial Reset failed: %v", err)
	}

	cfg, err := hyproverride.Load(overridePath)
	if err != nil {
		t.Fatalf("Load after partial Reset failed: %v", err)
	}
	if cfg.Windows.Rounding != nil {
		t.Fatalf("expected rounding cleared")
	}
	if cfg.Windows.Blur != nil {
		t.Fatalf("expected empty blur subtable pruned, got %+v", cfg.Windows.Blur)
	}
	if cfg.Windows.Dwindle == nil || cfg.Windows.Dwindle.PreserveSplit != nil || cfg.Windows.Dwindle.SmartSplit == nil {
		t.Fatalf("expected only dwindle.preserveSplit cleared, got %+v", cfg.Windows.Dwindle)
	}
	if cfg.Windows.GapsIn == nil || *cfg.Windows.GapsIn != 8 {
		t.Fatalf("expected gapsIn retained")
	}
	if !slices.Contains(cmds, "reload") {
		t.Fatalf("expected reload after partial Reset")
	}

	if err := svc.Reset([]string{"nonexistent.field"}); err == nil {
		t.Fatalf("expected error on unknown field")
	}

	if err := svc.Reset(nil); err == nil {
		t.Fatalf("expected error on empty fields reset")
	}
	cfg, err = hyproverride.Load(overridePath)
	if err != nil {
		t.Fatalf("Load after rejected empty Reset failed: %v", err)
	}
	if cfg.Windows.GapsIn == nil || *cfg.Windows.GapsIn != 8 {
		t.Fatalf("expected gapsIn retained after rejected empty Reset")
	}
	if _, ok := cfg.Monitors["DP-1"]; !ok {
		t.Fatalf("expected monitors preserved after rejected empty Reset")
	}
}

func TestReload(t *testing.T) {
	var cmds []string
	svc := newWithBackend(nil, Backend{
		OverrideAt: filepath.Join(t.TempDir(), "shell-override.lua"),
		Query: func(cmd string) ([]byte, error) {
			cmds = append(cmds, cmd)
			return []byte("ok"), nil
		},
	})
	if err := svc.Reload(); err != nil {
		t.Fatalf("Reload failed: %v", err)
	}
	if !slices.Contains(cmds, "reload") {
		t.Fatalf("expected reload command in %v", cmds)
	}
}

func TestSetReloadFailureWrapsBothErrors(t *testing.T) {
	sentinel := errors.New("socket down")
	overridePath := filepath.Join(t.TempDir(), "shell-override.lua")
	svc := newWithBackend(nil, Backend{
		OverrideAt: overridePath,
		Query: func(cmd string) ([]byte, error) {
			if cmd == "repl return tostring(MATUSHELL_OVERRIDE or 0)" {
				return []byte("1"), nil
			}
			return nil, sentinel
		},
	})
	err := svc.Set(hyproverride.WindowsSpec{Rounding: intp(12)})
	if !errors.Is(err, errReloadFailed) {
		t.Fatalf("expected errReloadFailed, got %v", err)
	}
	if !errors.Is(err, sentinel) {
		t.Fatalf("expected wrapped sentinel %v, got %v", sentinel, err)
	}
}

func TestValidatePatchStrings(t *testing.T) {
	strp := func(s string) *string { return &s }
	cases := []struct {
		name    string
		patch   hyproverride.WindowsSpec
		wantErr bool
	}{
		{
			name:  "valid explicit column widths",
			patch: hyproverride.WindowsSpec{Scrolling: &hyproverride.ScrollingSpec{ExplicitColumnWidths: strp("0.35, 0.5, 0.65, 1.0")}},
		},
		{
			name:  "empty explicit column widths allowed",
			patch: hyproverride.WindowsSpec{Scrolling: &hyproverride.ScrollingSpec{ExplicitColumnWidths: strp("")}},
		},
		{
			name:    "out-of-range column width rejected",
			patch:   hyproverride.WindowsSpec{Scrolling: &hyproverride.ScrollingSpec{ExplicitColumnWidths: strp("0.5, 1.5")}},
			wantErr: true,
		},
		{
			name:    "non-numeric column width rejected",
			patch:   hyproverride.WindowsSpec{Scrolling: &hyproverride.ScrollingSpec{ExplicitColumnWidths: strp("0.5, wide")}},
			wantErr: true,
		},
		{
			name:  "valid shadow offset",
			patch: hyproverride.WindowsSpec{Shadow: &hyproverride.ShadowSpec{Offset: strp("-4 8")}},
		},
		{
			name:    "shadow offset wrong arity rejected",
			patch:   hyproverride.WindowsSpec{Shadow: &hyproverride.ShadowSpec{Offset: strp("4")}},
			wantErr: true,
		},
		{
			name:    "shadow offset non-numeric rejected",
			patch:   hyproverride.WindowsSpec{Shadow: &hyproverride.ShadowSpec{Offset: strp("0 abc")}},
			wantErr: true,
		},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			err := validatePatch(tc.patch)
			if tc.wantErr && err == nil {
				t.Fatalf("expected error, got nil")
			}
			if !tc.wantErr && err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
		})
	}
}

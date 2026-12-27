package monitors

import (
	"errors"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
)

func f64p(v float64) *float64 { return &v }
func intp(v int) *int         { return &v }
func boolp(v bool) *bool      { return &v }
func strp(v string) *string   { return &v }

func TestSerializeAndParseOverrideLua(t *testing.T) {
	tests := []struct {
		name     string
		monitors map[string]MonitorSpec
	}{
		{
			name:     "empty",
			monitors: map[string]MonitorSpec{},
		},
		{
			name: "single full spec",
			monitors: map[string]MonitorSpec{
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
		},
		{
			name: "multiple monitors sorted",
			monitors: map[string]MonitorSpec{
				"HDMI-A-1": {
					Output:   "HDMI-A-1",
					Mode:     "2560x1440@144.00",
					Position: "1920x0",
					Scale:    f64p(1),
					Disabled: boolp(true),
				},
				"DP-1": {
					Output:   "DP-1",
					Mode:     "3840x2160@120.00",
					Position: "0x0",
					Scale:    f64p(1.5),
					Mirror:   strp("DP-3"),
				},
			},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			lua := SerializeOverrideLua(tc.monitors)
			if !strings.Contains(lua, "hl.monitor(mon)") {
				t.Fatalf("expected hl.monitor loop in serialized lua:\n%s", lua)
			}
			parsed := ParseOverrideLua(lua)
			if len(parsed) != len(tc.monitors) {
				t.Fatalf("got %d parsed monitors, want %d\nlua:\n%s", len(parsed), len(tc.monitors), lua)
			}
			for k, want := range tc.monitors {
				got, ok := parsed[k]
				if !ok {
					t.Fatalf("missing monitor %q in parsed output", k)
				}
				if got.Mode != want.Mode || got.Position != want.Position || got.CM != want.CM {
					t.Fatalf("monitor %q mismatch: got %+v, want %+v", k, got, want)
				}
				if want.Scale != nil && (got.Scale == nil || *got.Scale != *want.Scale) {
					t.Fatalf("monitor %q scale mismatch: got %v, want %v", k, got.Scale, want.Scale)
				}
				if want.Vrr != nil && (got.Vrr == nil || *got.Vrr != *want.Vrr) {
					t.Fatalf("monitor %q vrr mismatch: got %v, want %v", k, got.Vrr, want.Vrr)
				}
				if want.Bitdepth != nil && (got.Bitdepth == nil || *got.Bitdepth != *want.Bitdepth) {
					t.Fatalf("monitor %q bitdepth mismatch: got %v, want %v", k, got.Bitdepth, want.Bitdepth)
				}
				if want.Disabled != nil && (got.Disabled == nil || *got.Disabled != *want.Disabled) {
					t.Fatalf("monitor %q disabled mismatch: got %v, want %v", k, got.Disabled, want.Disabled)
				}
				if want.Mirror != nil && (got.Mirror == nil || *got.Mirror != *want.Mirror) {
					t.Fatalf("monitor %q mirror mismatch: got %v, want %v", k, got.Mirror, want.Mirror)
				}
			}
		})
	}
}

func TestNormalizeOrigin(t *testing.T) {
	tests := []struct {
		name string
		in   map[string]MonitorSpec
		want map[string]string
	}{
		{
			name: "shifts negative origin to zero",
			in: map[string]MonitorSpec{
				"DP-1": {Output: "DP-1", Position: "-1920x-100"},
				"DP-2": {Output: "DP-2", Position: "0x0"},
			},
			want: map[string]string{
				"DP-1": "0x0",
				"DP-2": "1920x100",
			},
		},
		{
			name: "ignores disabled and mirrored monitors",
			in: map[string]MonitorSpec{
				"DP-1":     {Output: "DP-1", Position: "200x50"},
				"DP-2":     {Output: "DP-2", Position: "-500x-500", Disabled: boolp(true)},
				"HDMI-A-1": {Output: "HDMI-A-1", Position: "-300x-200", Mirror: strp("DP-1")},
			},
			want: map[string]string{
				"DP-1":     "0x0",
				"DP-2":     "-500x-500",
				"HDMI-A-1": "-300x-200",
			},
		},
		{
			name: "already normalized stays unchanged",
			in: map[string]MonitorSpec{
				"DP-1": {Output: "DP-1", Position: "0x0"},
				"DP-2": {Output: "DP-2", Position: "1920x0"},
			},
			want: map[string]string{
				"DP-1": "0x0",
				"DP-2": "1920x0",
			},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := NormalizeOrigin(tc.in)
			for k, wantPos := range tc.want {
				if got[k].Position != wantPos {
					t.Fatalf("%s: got position %q, want %q", k, got[k].Position, wantPos)
				}
			}
		})
	}
}

func TestApplyConfirmRevertAndReset(t *testing.T) {
	tmpDir := t.TempDir()
	overrideFile := filepath.Join(tmpDir, "shell-override.lua")

	var mu sync.Mutex
	var cmds []string

	mockJSON := `[{"name":"DP-3","model":"24G11ZE","width":1920,"height":1080,"refreshRate":200,"x":0,"y":0,"scale":1,"transform":0,"disabled":false,"currentFormat":"XRGB8888","mirrorOf":"none","colorManagementPreset":"srgb","availableModes":["1920x1080@200.00Hz","1920x1080@144.00Hz"],"hardwareDetails":{"hdr":true,"bt2020":true,"vrrCapable":true}}]`

	svc := newWithBackend(nil, Backend{
		OverrideAt: overrideFile,
		Query: func(cmd string) ([]byte, error) {
			mu.Lock()
			cmds = append(cmds, cmd)
			mu.Unlock()
			switch cmd {
			case "repl return tostring(MATUSHELL_OVERRIDE or 0)":
				return []byte("1"), nil
			case "j/monitors all":
				return []byte(mockJSON), nil
			default:
				return []byte("ok"), nil
			}
		},
	}, false)
	defer svc.Close()

	// Apply draft changes
	if err := svc.Apply([]MonitorSpec{
		{
			Output:   "DP-3",
			Mode:     "1920x1080@144.00",
			Position: "100x0",
			Scale:    f64p(1),
		},
	}); err != nil {
		t.Fatalf("Apply failed: %v", err)
	}
	if cs := svc.ConfirmState(); !cs.Active || cs.SecondsLeft != confirmDuration {
		t.Fatalf("expected active confirm timer at %ds, got %+v", confirmDuration, cs)
	}

	// Revert clears pending state and restores before live
	if err := svc.Revert(); err != nil {
		t.Fatalf("Revert failed: %v", err)
	}
	if cs := svc.ConfirmState(); cs.Active || cs.SecondsLeft != 0 {
		t.Fatalf("expected inactive confirm timer after revert, got %+v", cs)
	}

	// Apply again and confirm to persist
	if err := svc.Apply([]MonitorSpec{
		{
			Output:   "DP-3",
			Mode:     "1920x1080@144.00",
			Position: "0x0",
			Vrr:      intp(2),
			Bitdepth: intp(10),
			CM:       "hdr",
		},
	}); err != nil {
		t.Fatalf("second Apply failed: %v", err)
	}
	if err := svc.Confirm(); err != nil {
		t.Fatalf("Confirm failed: %v", err)
	}

	data, err := os.ReadFile(overrideFile)
	if err != nil {
		t.Fatalf("expected override file to exist: %v", err)
	}
	text := string(data)
	if !strings.Contains(text, `["DP-3"]`) || !strings.Contains(text, `mode = "1920x1080@144.00"`) {
		t.Fatalf("unexpected override file content:\n%s", text)
	}

	mu.Lock()
	foundReloadConfigOnly := false
	for _, c := range cmds {
		if c == "reload config-only" {
			foundReloadConfigOnly = true
		}
	}
	mu.Unlock()
	if !foundReloadConfigOnly {
		t.Fatalf("expected reload config-only command after confirm")
	}

	// Reset monitor removes it and sends full reload
	if err := svc.ResetMonitor("DP-3"); err != nil {
		t.Fatalf("ResetMonitor failed: %v", err)
	}
	data, _ = os.ReadFile(overrideFile)
	if strings.Contains(string(data), `["DP-3"]`) {
		t.Fatalf("expected DP-3 to be removed after ResetMonitor:\n%s", string(data))
	}

	mu.Lock()
	foundReload := false
	for _, c := range cmds {
		if c == "reload" {
			foundReload = true
		}
	}
	mu.Unlock()
	if !foundReload {
		t.Fatalf("expected full reload command after ResetMonitor")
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
			quoted := quoteLua(tc.in)
			inner := strings.TrimSuffix(strings.TrimPrefix(quoted, `"`), `"`)
			if got := unquoteLua(inner); got != tc.in {
				t.Fatalf("round-trip %q -> %q -> %q, want %q", tc.in, quoted, got, tc.in)
			}
		})
	}
}

func TestApplyEvalFailureRollsBackState(t *testing.T) {
	mockJSON := `[{"name":"DP-3","model":"24G11ZE","width":1920,"height":1080,"refreshRate":200,"x":0,"y":0,"scale":1,"transform":0,"disabled":false,"currentFormat":"XRGB8888","mirrorOf":"none","colorManagementPreset":"srgb","availableModes":["1920x1080@200.00Hz"],"hardwareDetails":{"hdr":false,"bt2020":false,"vrrCapable":false}}]`
	svc := newWithBackend(nil, Backend{
		OverrideAt: filepath.Join(t.TempDir(), "shell-override.lua"),
		Query: func(cmd string) ([]byte, error) {
			switch cmd {
			case "repl return tostring(MATUSHELL_OVERRIDE or 0)":
				return []byte("1"), nil
			case "j/monitors all":
				return []byte(mockJSON), nil
			default:
				return nil, errors.New("eval boom")
			}
		},
	}, false)
	defer svc.Close()

	err := svc.Apply([]MonitorSpec{{Output: "DP-3", Mode: "1920x1080@200.00"}})
	if err == nil {
		t.Fatal("expected Apply to return eval error")
	}
	if cs := svc.ConfirmState(); cs.Active || cs.SecondsLeft != 0 {
		t.Fatalf("expected inactive confirm state after rollback, got %+v", cs)
	}
}

func TestApplyEvalFailureWhilePendingResumesTimer(t *testing.T) {
	mockJSON := `[{"name":"DP-3","model":"24G11ZE","width":1920,"height":1080,"refreshRate":200,"x":0,"y":0,"scale":1,"transform":0,"disabled":false,"currentFormat":"XRGB8888","mirrorOf":"none","colorManagementPreset":"srgb","availableModes":["1920x1080@200.00Hz"],"hardwareDetails":{"hdr":false,"bt2020":false,"vrrCapable":false}}]`
	failEval := false
	svc := newWithBackend(nil, Backend{
		OverrideAt: filepath.Join(t.TempDir(), "shell-override.lua"),
		Query: func(cmd string) ([]byte, error) {
			switch cmd {
			case "repl return tostring(MATUSHELL_OVERRIDE or 0)":
				return []byte("1"), nil
			case "j/monitors all":
				return []byte(mockJSON), nil
			default:
				if failEval {
					return nil, errors.New("eval boom")
				}
				return []byte("ok"), nil
			}
		},
	}, false)
	defer svc.Close()

	if err := svc.Apply([]MonitorSpec{{Output: "DP-3", Mode: "1920x1080@200.00"}}); err != nil {
		t.Fatalf("initial Apply failed: %v", err)
	}
	failEval = true
	if err := svc.Apply([]MonitorSpec{{Output: "DP-3", Mode: "1920x1080@200.00", Position: "100x0"}}); err == nil {
		t.Fatal("expected second Apply to return eval error")
	}
	if cs := svc.ConfirmState(); !cs.Active || cs.SecondsLeft <= 0 {
		t.Fatalf("expected pending state preserved after second Apply failure, got %+v", cs)
	}
	svc.mu.Lock()
	hasTimer := svc.tickStop != nil
	svc.mu.Unlock()
	if !hasTimer {
		t.Fatal("expected revert timer resumed after second Apply eval failure")
	}
}

func TestConfirmWriteFailureKeepsPending(t *testing.T) {
	tmpDir := t.TempDir()
	badPath := filepath.Join(tmpDir, "blocker")
	if err := os.WriteFile(badPath, []byte("x"), 0o600); err != nil {
		t.Fatal(err)
	}
	// Using a regular file as a parent directory forces writeAtomic to fail.
	overrideFile := filepath.Join(badPath, "shell-override.lua")
	mockJSON := `[{"name":"DP-3","model":"24G11ZE","width":1920,"height":1080,"refreshRate":200,"x":0,"y":0,"scale":1,"transform":0,"disabled":false,"currentFormat":"XRGB8888","mirrorOf":"none","colorManagementPreset":"srgb","availableModes":["1920x1080@200.00Hz"],"hardwareDetails":{"hdr":false,"bt2020":false,"vrrCapable":false}}]`

	svc := newWithBackend(nil, Backend{
		OverrideAt: overrideFile,
		Query: func(cmd string) ([]byte, error) {
			switch cmd {
			case "repl return tostring(MATUSHELL_OVERRIDE or 0)":
				return []byte("1"), nil
			case "j/monitors all":
				return []byte(mockJSON), nil
			default:
				return []byte("ok"), nil
			}
		},
	}, false)
	defer svc.Close()

	if err := svc.Apply([]MonitorSpec{{Output: "DP-3", Mode: "1920x1080@200.00"}}); err != nil {
		t.Fatalf("Apply failed: %v", err)
	}
	if err := svc.Confirm(); err == nil {
		t.Fatal("expected Confirm to fail when override path is unwritable")
	}
	if cs := svc.ConfirmState(); !cs.Active {
		t.Fatalf("expected pending state to remain active after Confirm write failure, got %+v", cs)
	}
	svc.mu.Lock()
	hasTimer := svc.tickStop != nil
	svc.mu.Unlock()
	if !hasTimer {
		t.Fatal("expected revert timer to stay alive after Confirm write failure")
	}
}

func TestResetAllAndUnsupportedApply(t *testing.T) {
	tmpDir := t.TempDir()
	overrideFile := filepath.Join(tmpDir, "shell-override.lua")

	supported := "0"
	reloaded := false
	svc := newWithBackend(nil, Backend{
		OverrideAt: overrideFile,
		Query: func(cmd string) ([]byte, error) {
			switch cmd {
			case "repl return tostring(MATUSHELL_OVERRIDE or 0)":
				return []byte(supported), nil
			case "reload":
				reloaded = true
				return []byte("ok"), nil
			default:
				return []byte("ok"), nil
			}
		},
	}, false)
	defer svc.Close()

	if err := svc.Apply([]MonitorSpec{{Output: "DP-3", Mode: "1920x1080@200.00"}}); err == nil {
		t.Fatal("expected Apply to fail when MATUSHELL_OVERRIDE is unsupported")
	}

	svc.mu.Lock()
	svc.overrides = map[string]MonitorSpec{"DP-3": {Output: "DP-3", Mode: "1920x1080@200.00"}}
	svc.mu.Unlock()

	if err := svc.ResetAll(); err != nil {
		t.Fatalf("ResetAll failed: %v", err)
	}
	if !reloaded {
		t.Fatal("expected full reload after ResetAll")
	}
	data, err := os.ReadFile(overrideFile)
	if err != nil {
		t.Fatalf("expected override file after ResetAll: %v", err)
	}
	if strings.Contains(string(data), `["DP-3"]`) {
		t.Fatalf("expected overrides cleared after ResetAll:\n%s", string(data))
	}
}

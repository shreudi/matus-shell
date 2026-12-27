package input

import (
	"bytes"
	"encoding/binary"
	"image/png"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"

	"matus/internal/hyproverride"
)

func strp(s string) *string   { return &s }
func intp(v int) *int         { return &v }
func boolp(v bool) *bool      { return &v }
func f64p(v float64) *float64 { return &v }

func buildSyntheticXcursor(sizes []int) []byte {
	var buf bytes.Buffer
	headerLen := 16
	tocLen := len(sizes) * 12

	// File header
	buf.WriteString("Xcur")
	_ = binary.Write(&buf, binary.LittleEndian, uint32(headerLen))
	_ = binary.Write(&buf, binary.LittleEndian, uint32(0x10000))
	_ = binary.Write(&buf, binary.LittleEndian, uint32(len(sizes)))

	// Calculate positions
	pos := uint32(headerLen + tocLen)
	for _, sz := range sizes {
		_ = binary.Write(&buf, binary.LittleEndian, uint32(xcursorImageChunk))
		_ = binary.Write(&buf, binary.LittleEndian, uint32(sz))
		_ = binary.Write(&buf, binary.LittleEndian, pos)
		pos += uint32(36 + sz*sz*4)
	}

	// Image chunks: premultiplied BGRA pixel (half-transparent red: a=128, r_premul=64, g=0, b=0)
	for _, sz := range sizes {
		_ = binary.Write(&buf, binary.LittleEndian, uint32(36))
		_ = binary.Write(&buf, binary.LittleEndian, uint32(xcursorImageChunk))
		_ = binary.Write(&buf, binary.LittleEndian, uint32(sz))
		_ = binary.Write(&buf, binary.LittleEndian, uint32(1))
		_ = binary.Write(&buf, binary.LittleEndian, uint32(sz)) // width
		_ = binary.Write(&buf, binary.LittleEndian, uint32(sz)) // height
		_ = binary.Write(&buf, binary.LittleEndian, uint32(0))  // xhot
		_ = binary.Write(&buf, binary.LittleEndian, uint32(0))  // yhot
		_ = binary.Write(&buf, binary.LittleEndian, uint32(0))  // delay
		for i := 0; i < sz*sz; i++ {
			buf.Write([]byte{0, 0, 64, 128})
		}
	}
	return buf.Bytes()
}

func TestParseXcursorAndCache(t *testing.T) {
	img, err := parseXcursor(buildSyntheticXcursor([]int{24, 48, 96}), 48)
	if err != nil {
		t.Fatalf("parseXcursor failed: %v", err)
	}
	if img.Bounds().Dx() != 48 || img.Bounds().Dy() != 48 {
		t.Fatalf("expected 48x48 frame, got %dx%d", img.Bounds().Dx(), img.Bounds().Dy())
	}
	c := img.NRGBAAt(0, 0)
	if c.R < 126 || c.R > 128 || c.G != 0 || c.B != 0 || c.A != 128 {
		t.Fatalf("unexpected un-premultiplied pixel: %+v", c)
	}

	// Test theme scanning & caching
	root := t.TempDir()
	cacheDir := t.TempDir()

	// default/index.theme provides fallback Inherits
	defDir := filepath.Join(root, "default")
	if err := os.MkdirAll(defDir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(defDir, "index.theme"), []byte("[Icon Theme]\nInherits=Test-Cursor\n"), 0o644); err != nil {
		t.Fatal(err)
	}

	themeDir := filepath.Join(root, "Test-Cursor")
	cursorsDir := filepath.Join(themeDir, "cursors")
	if err := os.MkdirAll(cursorsDir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(themeDir, "index.theme"), []byte("[Icon Theme]\nName=Test-Cursor\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	xcur := buildSyntheticXcursor([]int{24, 48})
	if err := os.WriteFile(filepath.Join(cursorsDir, "left_ptr"), xcur, 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(cursorsDir, "hand2"), xcur, 0o644); err != nil {
		t.Fatal(err)
	}

	themes, defInherit := ListCursorThemes([]string{root}, cacheDir)
	if defInherit != "Test-Cursor" {
		t.Fatalf("got default inherit %q, want Test-Cursor", defInherit)
	}
	if len(themes) != 1 {
		t.Fatalf("got %d themes, want 1", len(themes))
	}
	if themes[0].ID != "Test-Cursor" || themes[0].Name != "Test Cursor" {
		t.Fatalf("unexpected theme metadata: %+v", themes[0])
	}
	pngPath, ok := themes[0].Shapes["default"]
	if !ok {
		t.Fatalf("expected default shape cached")
	}
	if _, ok := themes[0].Shapes["pointer"]; !ok {
		t.Fatalf("expected pointer shape cached")
	}
	f, err := os.Open(pngPath)
	if err != nil {
		t.Fatalf("open cached png: %v", err)
	}
	defer f.Close()
	decoded, err := png.Decode(f)
	if err != nil {
		t.Fatalf("decode cached png: %v", err)
	}
	if decoded.Bounds().Dx() != 48 || decoded.Bounds().Dy() != 48 {
		t.Fatalf("unexpected cached png dimensions: %v", decoded.Bounds())
	}
}

func TestParseXkbLayouts(t *testing.T) {
	sample := `! model
  pc104           Generic 104-key PC

! layout
  us              English (US)
  de              German
  fr              French
  us              Duplicate US

! variant
  dvorak          us: English (Dvorak)
`
	got := ParseXkbLayouts(sample)
	want := []XkbLayout{
		{Code: "us", Name: "English (US)"},
		{Code: "fr", Name: "French"},
		{Code: "de", Name: "German"},
	}
	if len(got) != len(want) {
		t.Fatalf("got %d layouts, want %d: %+v", len(got), len(want), got)
	}
	for i := range want {
		if got[i] != want[i] {
			t.Fatalf("layout[%d] = %+v, want %+v", i, got[i], want[i])
		}
	}
}

func TestKbOptionsSwitchMerge(t *testing.T) {
	tests := []struct {
		name     string
		existing string
		newSw    string
		want     string
	}{
		{
			name:     "preserve non-grp and add switch",
			existing: "caps:escape,compose:ralt",
			newSw:    "grp:alt_shift_toggle",
			want:     "caps:escape,compose:ralt,grp:alt_shift_toggle",
		},
		{
			name:     "replace existing grp option",
			existing: "caps:escape,grp:win_space_toggle,compose:ralt",
			newSw:    "grp:ctrl_shift_toggle",
			want:     "caps:escape,compose:ralt,grp:ctrl_shift_toggle",
		},
		{
			name:     "clear grp option keeping others",
			existing: "caps:escape,grp:caps_toggle",
			newSw:    "",
			want:     "caps:escape",
		},
		{
			name:     "empty to switch",
			existing: "",
			newSw:    "grp:alt_shift_toggle",
			want:     "grp:alt_shift_toggle",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := MergeSwitchOption(tc.existing, tc.newSw); got != tc.want {
				t.Fatalf("MergeSwitchOption(%q, %q) = %q, want %q", tc.existing, tc.newSw, got, tc.want)
			}
		})
	}
}

func TestApplyAndResetPreservesMonitors(t *testing.T) {
	tmp := t.TempDir()
	overridePath := filepath.Join(tmp, "shell-override.lua")
	homeDir := filepath.Join(tmp, "home")

	// Seed monitors section first.
	if _, err := hyproverride.Update(overridePath, func(cfg *hyproverride.Config) error {
		cfg.Monitors["DP-1"] = hyproverride.MonitorSpec{Output: "DP-1", Mode: "2560x1440@144.00", Position: "0x0"}
		return nil
	}); err != nil {
		t.Fatalf("seed monitors: %v", err)
	}

	var mu sync.Mutex
	var cmds []string
	var ran []string

	svc := newWithBackend(nil, Backend{
		OverrideAt: overridePath,
		HomeDir:    homeDir,
		CacheDir:   filepath.Join(tmp, "cache"),
		IconRoots:  []string{},
		GetEnv:     func(string) string { return "" },
		RunCmd: func(name string, args ...string) error {
			ran = append(ran, name+" "+strings.Join(args, " "))
			return nil
		},
		Query: func(cmd string) ([]byte, error) {
			mu.Lock()
			cmds = append(cmds, cmd)
			mu.Unlock()
			switch cmd {
			case "repl return tostring(MATUSHELL_OVERRIDE or 0)":
				return []byte("1"), nil
			case "j/devices":
				return []byte(`{"mice":[{"name":"elan-touchpad"}]}`), nil
			case "j/getoption input:kb_options":
				return []byte(`{"option":"input:kb_options","str":"caps:escape,grp:win_space_toggle","set":true}`), nil
			case "j/getoption input:kb_layout":
				return []byte(`{"option":"input:kb_layout","str":"us","set":true}`), nil
			default:
				return []byte("ok"), nil
			}
		},
	})

	layouts := []string{"us", "de"}
	if err := svc.Apply(ApplyRequest{
		Cursor: &CursorPatch{
			Theme:           strp("Bibata Modern Ice"),
			Size:            intp(28),
			InactiveTimeout: intp(3),
		},
		Mouse: &MousePatch{
			Sensitivity:  f64p(-0.2),
			AccelProfile: strp("flat"),
		},
		Touchpad: &TouchpadPatch{
			TapToClick:   boolp(true),
			ScrollFactor: f64p(0.6),
		},
		Keyboard: &KeyboardPatch{
			Layouts:      &layouts,
			SwitchOption: strp("grp:alt_shift_toggle"),
		},
	}); err != nil {
		t.Fatalf("Apply failed: %v", err)
	}

	cfg, err := hyproverride.Load(overridePath)
	if err != nil {
		t.Fatalf("Load failed: %v", err)
	}
	if _, ok := cfg.Monitors["DP-1"]; !ok {
		t.Fatalf("expected monitors section preserved: %+v", cfg.Monitors)
	}
	if cfg.Input.KbOptions == nil || *cfg.Input.KbOptions != "caps:escape,grp:alt_shift_toggle" {
		t.Fatalf("unexpected kb_options: %v", cfg.Input.KbOptions)
	}
	if cfg.Cursor.Theme == nil || *cfg.Cursor.Theme != "BibataModernIce" {
		t.Fatalf("expected sanitized cursor theme, got %v", cfg.Cursor.Theme)
	}

	// Verify cursor system files were written.
	for _, rel := range []string{
		".Xresources",
		".config/gtk-3.0/settings.ini",
		".config/gtk-4.0/settings.ini",
		".local/share/icons/default/index.theme",
	} {
		if _, err := os.Stat(filepath.Join(homeDir, rel)); err != nil {
			t.Fatalf("expected %s to exist: %v", rel, err)
		}
	}

	state := svc.ReadState()
	if !state.HasTouchpad || !state.HasOverrides || !state.Supported || !state.OverrideActive {
		t.Fatalf("unexpected state flags: %+v", state)
	}
	if state.Keyboard.SwitchOption != "grp:alt_shift_toggle" {
		t.Fatalf("unexpected switchOption: %q", state.Keyboard.SwitchOption)
	}

	if err := svc.Reset(); err != nil {
		t.Fatalf("Reset failed: %v", err)
	}
	cfg, err = hyproverride.Load(overridePath)
	if err != nil {
		t.Fatalf("Load after reset: %v", err)
	}
	if _, ok := cfg.Monitors["DP-1"]; !ok {
		t.Fatalf("expected monitors preserved after Reset")
	}
	if cfg.HasInputOrCursorOverrides() {
		t.Fatalf("expected input/cursor cleared after Reset: %+v", cfg)
	}
	foundReload := false
	foundSetCursor := false
	for _, c := range cmds {
		if c == "reload" {
			foundReload = true
		}
		if strings.HasPrefix(c, "setcursor BibataModernIce 28") {
			foundSetCursor = true
		}
	}
	if !foundReload {
		t.Fatalf("expected reload command after Reset, got %v", cmds)
	}
	if !foundSetCursor {
		t.Fatalf("expected setcursor command after Apply, got %v", cmds)
	}
	if len(ran) == 0 {
		t.Fatalf("expected xrdb/gsettings commands invoked")
	}
}

func TestSanitizeCursorTheme(t *testing.T) {
	tests := []struct {
		name string
		in   string
		want string
	}{
		{name: "plain", in: "Adwaita", want: "Adwaita"},
		{name: "spaces and quotes", in: `Bibata "Modern" 'Ice'`, want: "BibataModernIce"},
		{name: "path and control chars", in: "foo/bar\\baz\x00\v\f\u00a0", want: "foobarbaz"},
		{name: "ini and xres metachars", in: "a;b:c=d[e]f", want: "abcdef"},
		{name: "all stripped falls back", in: " /\\\"\n ", want: "Adwaita"},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := sanitizeCursorTheme(tc.in); got != tc.want {
				t.Fatalf("sanitizeCursorTheme(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestParseXkbLayoutsEmptyIsNonNilSlice(t *testing.T) {
	got := ParseXkbLayouts("! model\n  pc105  Generic\n")
	if got == nil || len(got) != 0 {
		t.Fatalf("expected non-nil empty slice, got %#v", got)
	}
}

func TestReadStateInactiveTimeoutRounding(t *testing.T) {
	tests := []struct {
		name    string
		optJSON string
		want    int
	}{
		{name: "sub-second clamps to 1", optJSON: `{"float": 0.4, "set": true}`, want: 1},
		{name: "rounds up", optJSON: `{"float": 2.6, "set": true}`, want: 3},
		{name: "rounds down", optJSON: `{"float": 2.2, "set": true}`, want: 2},
		{name: "zero stays zero", optJSON: `{"float": 0, "int": 0, "set": true}`, want: 0},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			svc := newWithBackend(nil, Backend{
				OverrideAt: filepath.Join(t.TempDir(), "shell-override.lua"),
				GetEnv:     func(string) string { return "" },
				Query: func(cmd string) ([]byte, error) {
					if cmd == "j/getoption cursor:inactive_timeout" {
						return []byte(tc.optJSON), nil
					}
					return []byte("0"), nil
				},
			})
			state := svc.ReadState()
			if state.Cursor.InactiveTimeout != tc.want {
				t.Fatalf("InactiveTimeout = %d, want %d", state.Cursor.InactiveTimeout, tc.want)
			}
		})
	}
}

func TestExtractThemeShapesEmptyCacheDir(t *testing.T) {
	root := t.TempDir()
	cursorsDir := filepath.Join(root, "TestTheme", "cursors")
	if err := os.MkdirAll(cursorsDir, 0o755); err != nil {
		t.Fatal(err)
	}
	if got := extractThemeShapes(filepath.Join(root, "TestTheme"), "TestTheme", ""); len(got) != 0 {
		t.Fatalf("expected empty map when cacheDir is empty, got %+v", got)
	}
}

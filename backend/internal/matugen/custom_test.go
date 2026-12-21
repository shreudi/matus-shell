package matugen

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
)

func TestListCustomSchemesEmbedded(t *testing.T) {
	s := &Service{themesDir: t.TempDir()}
	schemes := s.ListCustomSchemes()
	if len(schemes) != len(builtinPresetOrder) {
		t.Fatalf("got %d embedded schemes, want %d", len(schemes), len(builtinPresetOrder))
	}

	byID := make(map[string]CustomSchemeInfo, len(schemes))
	for _, sc := range schemes {
		byID[sc.ID] = sc
		if sc.Name == "" {
			t.Errorf("scheme %q has empty name", sc.ID)
		}
		if !sc.HasDark && !sc.HasLight {
			t.Errorf("scheme %q has neither dark nor light variant", sc.ID)
		}
		if sc.HasDark && len(sc.Swatch.Dark) != 3 {
			t.Errorf("scheme %q dark swatch len = %d, want 3", sc.ID, len(sc.Swatch.Dark))
		}
		if sc.HasLight && len(sc.Swatch.Light) != 3 {
			t.Errorf("scheme %q light swatch len = %d, want 3", sc.ID, len(sc.Swatch.Light))
		}
	}

	if tn := byID["tokyo-night"]; !tn.HasDark || !tn.HasLight {
		t.Errorf("tokyo-night should have both dark and light: %+v", tn)
	}
	if latte := byID["catppuccin-latte"]; latte.HasDark || !latte.HasLight {
		t.Errorf("catppuccin-latte should be light-only: %+v", latte)
	}
	if drac := byID["dracula"]; !drac.HasDark || drac.HasLight {
		t.Errorf("dracula should be dark-only: %+v", drac)
	}
}

func TestParseCustomThemeJSONFormats(t *testing.T) {
	tests := []struct {
		name      string
		id        string
		payload   string
		wantDark  bool
		wantLight bool
		wantErr   bool
	}{
		{
			name:      "flat dark json",
			id:        "my_dark",
			payload:   `{"background":"#1a1b26","surface":"#1a1b26","primary":"#7aa2f7","primary_container":"#415178","surface_container":"#292e42"}`,
			wantDark:  true,
			wantLight: false,
		},
		{
			name:      "flat light json",
			id:        "my_light",
			payload:   `{"background":"#eff1f5","surface":"#eff1f5","primary":"#1e66f5","primary_container":"#dce4ff","surface_container":"#e6e9ef"}`,
			wantDark:  false,
			wantLight: true,
		},
		{
			name:      "structured dual mode",
			id:        "dual",
			payload:   `{"id":"dual","name":"Dual Theme","colors":{"dark":{"background":"#111111","primary":"#aabbcc"},"light":{"background":"#eeeeee","primary":"#334455"}}}`,
			wantDark:  true,
			wantLight: true,
		},
		{
			name:    "invalid missing background",
			id:      "broken",
			payload: `{"primary":"#7aa2f7"}`,
			wantErr: true,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			theme, err := parseCustomThemeJSON(tc.id, []byte(tc.payload), true)
			if tc.wantErr {
				if err == nil {
					t.Fatalf("expected error, got theme %+v", theme)
				}
				return
			}
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if (len(theme.Dark) > 0) != tc.wantDark {
				t.Errorf("hasDark = %v, want %v", len(theme.Dark) > 0, tc.wantDark)
			}
			if (len(theme.Light) > 0) != tc.wantLight {
				t.Errorf("hasLight = %v, want %v", len(theme.Light) > 0, tc.wantLight)
			}
		})
	}
}

func TestUserDropInOverridesEmbedded(t *testing.T) {
	dir := t.TempDir()
	// Override built-in tokyo-night and add a brand-new flat drop-in.
	overrideJSON := `{"id":"tokyo-night","name":"My Tokyo Night","description":"Customised","colors":{"dark":{"background":"#101018","surface":"#101018","primary":"#ff00aa","primary_container":"#440033","surface_container":"#181822"}}}`
	if err := os.WriteFile(filepath.Join(dir, "tokyo-night.json"), []byte(overrideJSON), 0644); err != nil {
		t.Fatal(err)
	}
	dropInJSON := `{"background":"#1e1e1e","surface":"#1e1e1e","primary":"#00ff88","primary_container":"#004422","surface_container":"#252525"}`
	if err := os.WriteFile(filepath.Join(dir, "custom_neon.json"), []byte(dropInJSON), 0644); err != nil {
		t.Fatal(err)
	}

	s := &Service{themesDir: dir}
	schemes := s.ListCustomSchemes()
	if len(schemes) != len(builtinPresetOrder)+1 {
		t.Fatalf("got %d schemes, want %d", len(schemes), len(builtinPresetOrder)+1)
	}
	if schemes[0].ID != "tokyo-night" || schemes[0].Name != "My Tokyo Night" || !schemes[0].UserDefined {
		t.Errorf("expected overridden tokyo-night first, got %+v", schemes[0])
	}
	last := schemes[len(schemes)-1]
	if last.ID != "custom_neon" || last.Name != "Custom Neon" || !last.UserDefined || !last.HasDark || last.HasLight {
		t.Errorf("unexpected drop-in scheme: %+v", last)
	}
}

func TestMaterializeMatugenInput(t *testing.T) {
	s := &Service{themesDir: t.TempDir()}
	themes, _ := s.loadCustomThemes()

	tests := []struct {
		name          string
		schemeID      string
		requestedMode string
		wantMode      string
		wantBG        string
	}{
		{
			name:          "dual theme dark",
			schemeID:      "tokyo-night",
			requestedMode: "dark",
			wantMode:      "dark",
			wantBG:        themes["tokyo-night"].Dark["background"],
		},
		{
			name:          "dual theme light",
			schemeID:      "tokyo-night",
			requestedMode: "light",
			wantMode:      "light",
			wantBG:        themes["tokyo-night"].Light["background"],
		},
		{
			name:          "dual theme smart resolves to dark",
			schemeID:      "tokyo-night",
			requestedMode: "smart",
			wantMode:      "dark",
			wantBG:        themes["tokyo-night"].Dark["background"],
		},
		{
			name:          "light-only theme ignores dark request",
			schemeID:      "catppuccin-latte",
			requestedMode: "dark",
			wantMode:      "light",
			wantBG:        themes["catppuccin-latte"].Light["background"],
		},
		{
			name:          "dark-only theme ignores light request",
			schemeID:      "dracula",
			requestedMode: "light",
			wantMode:      "dark",
			wantBG:        themes["dracula"].Dark["background"],
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			data, resolved, seedHex, err := materializeMatugenInput(themes[tc.schemeID], tc.requestedMode, "/tmp/wall.png")
			if err != nil {
				t.Fatalf("materializeMatugenInput failed: %v", err)
			}
			if resolved != tc.wantMode {
				t.Errorf("resolved mode = %q, want %q", resolved, tc.wantMode)
			}
			if !hexColorRegex.MatchString(seedHex) {
				t.Errorf("invalid seedHex = %q", seedHex)
			}
			var doc matugenInputDoc
			if err := json.Unmarshal(data, &doc); err != nil {
				t.Fatalf("unmarshal materialized doc: %v", err)
			}
			if doc.Image != "/tmp/wall.png" {
				t.Errorf("image = %q, want /tmp/wall.png", doc.Image)
			}
			if got := doc.Colors["background"]["default"].Color; got != tc.wantBG {
				t.Errorf("default background = %q, want %q", got, tc.wantBG)
			}
			if len(doc.Base16) != 16 {
				t.Errorf("base16 len = %d, want 16", len(doc.Base16))
			}
			if _, ok := doc.Base16["base0a"]; !ok {
				t.Errorf("expected lowercase base0a key in base16")
			}
		})
	}
}

func TestRecolorCustomRejectsOledOnLightOnly(t *testing.T) {
	dir := t.TempDir()
	s := &Service{
		themesDir:       dir,
		colorsPath:      filepath.Join(dir, "colors.json"),
		customInputPath: filepath.Join(dir, "custom-input.json"),
	}
	err := s.Recolor(RecolorRequest{
		Source:       "custom",
		CustomScheme: "catppuccin-latte",
		Mode:         "dark",
		Oled:         true,
	})
	if err == nil {
		t.Fatal("expected error when applying light-only palette with OLED mode")
	}
}

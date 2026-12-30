package icontheme

import (
	"encoding/json"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
)

func writeTheme(t *testing.T, root, id, indexContent string, files map[string]string) string {
	t.Helper()
	folder := filepath.Join(root, id)
	if err := os.MkdirAll(folder, 0o755); err != nil {
		t.Fatalf("mkdir theme %s: %v", id, err)
	}
	if err := os.WriteFile(filepath.Join(folder, "index.theme"), []byte(indexContent), 0o644); err != nil {
		t.Fatalf("write index.theme %s: %v", id, err)
	}
	for rel, content := range files {
		full := filepath.Join(folder, rel)
		if err := os.MkdirAll(filepath.Dir(full), 0o755); err != nil {
			t.Fatalf("mkdir %s: %v", rel, err)
		}
		if err := os.WriteFile(full, []byte(content), 0o644); err != nil {
			t.Fatalf("write %s: %v", rel, err)
		}
	}
	return folder
}

func makeSampleIndex(name, comment, inherits string) string {
	b := "[Icon Theme]\nName=" + name + "\n"
	if comment != "" {
		b += "Comment=" + comment + "\n"
	}
	if inherits != "" {
		b += "Inherits=" + inherits + "\n"
	}
	b += "Directories=16x16/apps,64x64/apps,scalable/apps,scalable/places,scalable/apps-symbolic\n\n"
	b += "[16x16/apps]\nSize=16\nType=Fixed\n\n"
	b += "[64x64/apps]\nSize=64\nType=Fixed\n\n"
	b += "[scalable/apps]\nSize=64\nType=Scalable\n\n"
	b += "[scalable/places]\nSize=64\nType=Scalable\n\n"
	b += "[scalable/apps-symbolic]\nSize=16\nType=Scalable\n"
	return b
}

func TestListThemesFilteringAndRanking(t *testing.T) {
	root := t.TempDir()
	cfgDir := filepath.Join(t.TempDir(), "config")
	cacheDir := filepath.Join(t.TempDir(), "cache")

	// Valid theme with scalable/64x64/16x16/symbolic icons.
	writeTheme(t, root, "Alpha", makeSampleIndex("Alpha Icons", "Clean pack", "hicolor"), map[string]string{
		"16x16/apps/utilities-terminal.png":         "16",
		"64x64/apps/utilities-terminal.png":         "64",
		"scalable/apps/utilities-terminal.svg":      "svg",
		"scalable/apps/firefox.svg":                 "svg",
		"scalable/apps/code.svg":                    "svg",
		"scalable/apps/system-file-manager.svg":     "svg",
		"scalable/apps-symbolic/code-symbolic.svg":  "sym",
		"scalable/places/folder.svg":                "place",
		"scalable/apps/custom-cool-app.svg":         "extra",
	})

	// Skipped standard themes.
	for _, skip := range []string{"hicolor", "default", "locolor"} {
		writeTheme(t, root, skip, makeSampleIndex(skip, "", ""), map[string]string{
			"scalable/apps/a.svg": "a",
			"scalable/apps/b.svg": "b",
			"scalable/apps/c.svg": "c",
			"scalable/apps/d.svg": "d",
		})
	}

	// Empty / cursor-like theme with < 4 unique icons.
	writeTheme(t, root, "Sparse", makeSampleIndex("Sparse", "", ""), map[string]string{
		"scalable/apps/a.svg": "a",
		"scalable/apps/b.svg": "b",
		"scalable/apps/c.svg": "c",
	})

	// Hidden theme (not active).
	writeTheme(t, root, "HiddenInactive", "[Icon Theme]\nName=HiddenInactive\nHidden=true\nDirectories=scalable/apps\n\n[scalable/apps]\nSize=64\nType=Scalable\n", map[string]string{
		"scalable/apps/a.svg": "a",
		"scalable/apps/b.svg": "b",
		"scalable/apps/c.svg": "c",
		"scalable/apps/d.svg": "d",
	})

	// Hidden theme (matches active system theme -> must be included).
	writeTheme(t, root, "HiddenActive", "[Icon Theme]\nName=HiddenActive\nHidden=true\nDirectories=scalable/apps\n\n[scalable/apps]\nSize=64\nType=Scalable\n", map[string]string{
		"scalable/apps/a.svg": "a",
		"scalable/apps/b.svg": "b",
		"scalable/apps/c.svg": "c",
		"scalable/apps/d.svg": "d",
	})

	svc := newWithBackend(nil, Backend{
		ConfigDir: cfgDir,
		CacheDir:  cacheDir,
		IconRoots: []string{root},
		GetEnv: func(key string) string {
			if key == "QS_ICON_THEME" {
				return "HiddenActive"
			}
			return ""
		},
		RunOutput: func(name string, args ...string) (string, error) { return "", nil },
	})

	payload := svc.List()
	if payload.SystemTheme != "HiddenActive" {
		t.Fatalf("SystemTheme = %q, want HiddenActive", payload.SystemTheme)
	}
	if payload.MatugenManaged {
		t.Fatalf("MatugenManaged = true, want false")
	}

	gotIDs := make([]string, 0, len(payload.Themes))
	for _, th := range payload.Themes {
		gotIDs = append(gotIDs, th.ID)
	}
	wantIDs := []string{"Alpha", "HiddenActive"}
	if !reflect.DeepEqual(gotIDs, wantIDs) {
		t.Fatalf("theme IDs = %v, want %v", gotIDs, wantIDs)
	}

	alpha := payload.Themes[0]
	if alpha.Count != 7 {
		t.Fatalf("Alpha.Count = %d, want 7", alpha.Count)
	}
	if len(alpha.Samples) != 4 {
		t.Fatalf("len(Alpha.Samples) = %d, want 4", len(alpha.Samples))
	}
	if !strings.HasSuffix(alpha.Samples[0], "scalable/apps/utilities-terminal.svg") {
		t.Fatalf("expected scalable utilities-terminal.svg to win ranking, got %q", alpha.Samples[0])
	}
	if len(alpha.Showcase) == 0 || len(alpha.Showcase) > maxShowcase {
		t.Fatalf("len(Alpha.Showcase) = %d, want 1..%d", len(alpha.Showcase), maxShowcase)
	}
	if alpha.Showcase[0].Label != "Terminal" {
		t.Fatalf("Alpha.Showcase[0].Label = %q, want Terminal", alpha.Showcase[0].Label)
	}
}

func TestResolveInheritsChain(t *testing.T) {
	root := t.TempDir()

	writeTheme(t, root, "Child", makeSampleIndex("Child", "", "Parent,hicolor"), map[string]string{
		"scalable/apps/Firefox.svg":                 "child-firefox",
		"scalable/apps-symbolic/chat-symbolic.svg":  "sym-only",
		"scalable/apps/only-child-symbolic.svg":     "sym-stem",
	})
	writeTheme(t, root, "Parent", makeSampleIndex("Parent", "", "GrandParent"), map[string]string{
		"scalable/apps/Firefox.svg":        "parent-firefox",
		"scalable/apps/kitty.svg":          "parent-kitty",
		"scalable/places/user-home.svg":    "parent-home",
	})
	writeTheme(t, root, "GrandParent", makeSampleIndex("GrandParent", "", "Child"), map[string]string{
		"scalable/apps/vlc.svg": "grand-vlc",
	})

	svc := newWithBackend(nil, Backend{
		IconRoots: []string{root},
	})

	icons := svc.Resolve("Child")
	if got := icons["Firefox"]; !strings.Contains(got, "/Child/scalable/apps/Firefox.svg") {
		t.Fatalf("Firefox = %q, want Child override", got)
	}
	if got := icons["firefox"]; got != icons["Firefox"] {
		t.Fatalf("lowercase firefox = %q, want %q", got, icons["Firefox"])
	}
	if got := icons["kitty"]; !strings.Contains(got, "/Parent/scalable/apps/kitty.svg") {
		t.Fatalf("kitty = %q, want Parent icon", got)
	}
	if got := icons["user-home"]; !strings.Contains(got, "/Parent/scalable/places/user-home.svg") {
		t.Fatalf("user-home = %q, want Parent place icon", got)
	}
	if got := icons["vlc"]; !strings.Contains(got, "/GrandParent/scalable/apps/vlc.svg") {
		t.Fatalf("vlc = %q, want GrandParent icon", got)
	}
	if _, ok := icons["chat-symbolic"]; ok {
		t.Fatalf("unexpected symbolic dir icon in Resolve output")
	}
	if _, ok := icons["only-child-symbolic"]; ok {
		t.Fatalf("unexpected -symbolic stem icon in Resolve output")
	}
}

func TestResolveVariant(t *testing.T) {
	root := t.TempDir()
	for _, id := range []string{"Papirus-Dark", "Papirus-Light", "custom-dark", "custom-light", "Solo-Dark"} {
		writeTheme(t, root, id, makeSampleIndex(id, "", ""), nil)
	}

	svc := newWithBackend(nil, Backend{
		IconRoots: []string{root},
	})

	tests := []struct {
		name    string
		themeID string
		isDark  bool
		want    string
	}{
		{name: "empty dark", themeID: "", isDark: true, want: "Papirus-Dark"},
		{name: "empty light", themeID: "", isDark: false, want: "Papirus-Light"},
		{name: "papirus dark to light", themeID: "Papirus-Dark", isDark: false, want: "Papirus-Light"},
		{name: "papirus light to dark", themeID: "Papirus-Light", isDark: true, want: "Papirus-Dark"},
		{name: "papirus dark stays dark", themeID: "Papirus-Dark", isDark: true, want: "Papirus-Dark"},
		{name: "lowercase dark to light", themeID: "custom-dark", isDark: false, want: "custom-light"},
		{name: "lowercase light to dark", themeID: "custom-light", isDark: true, want: "custom-dark"},
		{name: "missing sibling kept", themeID: "Solo-Dark", isDark: false, want: "Solo-Dark"},
		{name: "neutral theme kept", themeID: "Adwaita", isDark: true, want: "Adwaita"},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := svc.ResolveVariant(tc.themeID, tc.isDark); got != tc.want {
				t.Fatalf("ResolveVariant(%q, %v) = %q, want %q", tc.themeID, tc.isDark, got, tc.want)
			}
		})
	}

	t.Run("empty falls back to system theme when papirus absent", func(t *testing.T) {
		noPapirusRoot := t.TempDir()
		writeTheme(t, noPapirusRoot, "Breeze-Dark", makeSampleIndex("Breeze-Dark", "", ""), nil)
		writeTheme(t, noPapirusRoot, "Breeze-Light", makeSampleIndex("Breeze-Light", "", ""), nil)
		svcNoPapirus := newWithBackend(nil, Backend{
			IconRoots: []string{noPapirusRoot},
			GetEnv:    func(string) string { return "" },
			RunOutput: func(name string, args ...string) (string, error) {
				if name == "gsettings" {
					return "'Breeze-Dark'\n", nil
				}
				return "", os.ErrNotExist
			},
		})
		if got := svcNoPapirus.ResolveVariant("", false); got != "Breeze-Light" {
			t.Fatalf("ResolveVariant(\"\", false) = %q, want Breeze-Light", got)
		}
	})
}

func TestIsMatugenManaged(t *testing.T) {
	tests := []struct {
		name       string
		configTOML string
		hasScript  bool
		want       bool
	}{
		{name: "nothing present", want: false},
		{name: "unrelated config", configTOML: "[config]\nreload_apps = false\n", want: false},
		{name: "references apply-gtk.sh", configTOML: "post_hook = 'bash ~/.config/matugen/scripts/apply-gtk.sh {{ is_dark_mode }}'\n", want: true},
		{name: "references qtengine", configTOML: "[templates.qtengine-config]\noutput_path = '~/.config/qtengine/config.json'\n", want: true},
		{name: "script exists only", hasScript: true, want: true},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			cfgDir := t.TempDir()
			if tc.configTOML != "" {
				p := filepath.Join(cfgDir, "matugen", "config.toml")
				if err := os.MkdirAll(filepath.Dir(p), 0o755); err != nil {
					t.Fatal(err)
				}
				if err := os.WriteFile(p, []byte(tc.configTOML), 0o644); err != nil {
					t.Fatal(err)
				}
			}
			if tc.hasScript {
				p := filepath.Join(cfgDir, "matugen", "scripts", "apply-gtk.sh")
				if err := os.MkdirAll(filepath.Dir(p), 0o755); err != nil {
					t.Fatal(err)
				}
				if err := os.WriteFile(p, []byte("#!/bin/bash\n"), 0o755); err != nil {
					t.Fatal(err)
				}
			}
			svc := newWithBackend(nil, Backend{ConfigDir: cfgDir})
			if got := svc.IsMatugenManaged(); got != tc.want {
				t.Fatalf("IsMatugenManaged() = %v, want %v", got, tc.want)
			}
		})
	}
}

func TestApplyManagedAndUnmanaged(t *testing.T) {
	t.Run("unmanaged does not write files", func(t *testing.T) {
		tmp := t.TempDir()
		cfgDir := filepath.Join(tmp, "config")
		cacheDir := filepath.Join(tmp, "cache")
		root := filepath.Join(tmp, "icons")
		writeTheme(t, root, "Papirus-Dark", makeSampleIndex("Papirus-Dark", "", ""), nil)
		writeTheme(t, root, "Papirus-Light", makeSampleIndex("Papirus-Light", "", ""), nil)

		called := false
		svc := newWithBackend(nil, Backend{
			ConfigDir:      cfgDir,
			CacheDir:       cacheDir,
			QtEngineConfig: filepath.Join(cfgDir, "qtengine", "config.json"),
			IconRoots:      []string{root},
			RunCmd: func(name string, args ...string) error {
				called = true
				return nil
			},
		})

		res := svc.Apply("Papirus-Dark", false)
		if res.MatugenManaged {
			t.Fatalf("MatugenManaged = true, want false")
		}
		if res.AppliedTheme != "Papirus-Light" {
			t.Fatalf("AppliedTheme = %q, want Papirus-Light", res.AppliedTheme)
		}
		if called {
			t.Fatalf("RunCmd should not be called when unmanaged")
		}
		if _, err := os.Stat(filepath.Join(cfgDir, "gtk-3.0", "settings.ini")); !os.IsNotExist(err) {
			t.Fatalf("gtk-3.0 settings.ini should not be created when unmanaged")
		}
		if _, err := os.Stat(filepath.Join(cacheDir, "matushell", "icon-theme")); !os.IsNotExist(err) {
			t.Fatalf("state file should not be created when unmanaged")
		}
	})

	t.Run("managed updates state gsettings gtk and qtengine", func(t *testing.T) {
		tmp := t.TempDir()
		cfgDir := filepath.Join(tmp, "config")
		cacheDir := filepath.Join(tmp, "cache")
		root := filepath.Join(tmp, "icons")
		writeTheme(t, root, "Papirus-Dark", makeSampleIndex("Papirus-Dark", "", ""), nil)
		writeTheme(t, root, "Papirus-Light", makeSampleIndex("Papirus-Light", "", ""), nil)

		scriptPath := filepath.Join(cfgDir, "matugen", "scripts", "apply-gtk.sh")
		if err := os.MkdirAll(filepath.Dir(scriptPath), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(scriptPath, []byte("#!/bin/bash\n"), 0o755); err != nil {
			t.Fatal(err)
		}

		gtk3Path := filepath.Join(cfgDir, "gtk-3.0", "settings.ini")
		if err := os.MkdirAll(filepath.Dir(gtk3Path), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(gtk3Path, []byte("[Settings]\ngtk-font-name=Sans 11\ngtk-icon-theme-name=Old\n"), 0o644); err != nil {
			t.Fatal(err)
		}

		qtPath := filepath.Join(cfgDir, "qtengine", "config.json")
		if err := os.MkdirAll(filepath.Dir(qtPath), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(qtPath, []byte(`{"theme":{"style":"Darkly","iconTheme":"Old"},"misc":{"menusHaveIcons":true}}`), 0o644); err != nil {
			t.Fatal(err)
		}

		var gotCmd []string
		svc := newWithBackend(nil, Backend{
			ConfigDir:      cfgDir,
			CacheDir:       cacheDir,
			QtEngineConfig: qtPath,
			IconRoots:      []string{root},
			RunCmd: func(name string, args ...string) error {
				gotCmd = append([]string{name}, args...)
				return nil
			},
		})

		res := svc.Apply("Papirus-Dark", false)
		if !res.MatugenManaged {
			t.Fatalf("MatugenManaged = false, want true")
		}
		if res.AppliedTheme != "Papirus-Light" {
			t.Fatalf("AppliedTheme = %q, want Papirus-Light", res.AppliedTheme)
		}
		wantCmd := []string{"gsettings", "set", "org.gnome.desktop.interface", "icon-theme", "Papirus-Light"}
		if !reflect.DeepEqual(gotCmd, wantCmd) {
			t.Fatalf("RunCmd = %v, want %v", gotCmd, wantCmd)
		}

		stateData, err := os.ReadFile(filepath.Join(cacheDir, "matushell", "icon-theme"))
		if err != nil {
			t.Fatalf("read state file: %v", err)
		}
		if strings.TrimSpace(string(stateData)) != "Papirus-Dark" {
			t.Fatalf("state file = %q, want Papirus-Dark", strings.TrimSpace(string(stateData)))
		}

		gtk3Data, err := os.ReadFile(gtk3Path)
		if err != nil {
			t.Fatal(err)
		}
		if !strings.Contains(string(gtk3Data), "gtk-font-name=Sans 11") || !strings.Contains(string(gtk3Data), "gtk-icon-theme-name=Papirus-Light") {
			t.Fatalf("unexpected gtk-3.0 settings.ini:\n%s", gtk3Data)
		}

		gtk4Data, err := os.ReadFile(filepath.Join(cfgDir, "gtk-4.0", "settings.ini"))
		if err != nil {
			t.Fatal(err)
		}
		if !strings.Contains(string(gtk4Data), "gtk-icon-theme-name=Papirus-Light") {
			t.Fatalf("unexpected gtk-4.0 settings.ini:\n%s", gtk4Data)
		}

		qtData, err := os.ReadFile(qtPath)
		if err != nil {
			t.Fatal(err)
		}
		var qtCfg struct {
			Theme struct {
				Style     string `json:"style"`
				IconTheme string `json:"iconTheme"`
			} `json:"theme"`
			Misc struct {
				MenusHaveIcons bool `json:"menusHaveIcons"`
			} `json:"misc"`
		}
		if err := json.Unmarshal(qtData, &qtCfg); err != nil {
			t.Fatalf("unmarshal qtengine config: %v", err)
		}
		if qtCfg.Theme.IconTheme != "Papirus-Light" || qtCfg.Theme.Style != "Darkly" || !qtCfg.Misc.MenusHaveIcons {
			t.Fatalf("unexpected qtengine config: %+v", qtCfg)
		}

		// Clearing theme removes the persisted state file and falls back to Papirus variant.
		clearRes := svc.Apply("", true)
		if clearRes.AppliedTheme != "Papirus-Dark" {
			t.Fatalf("clear AppliedTheme = %q, want Papirus-Dark", clearRes.AppliedTheme)
		}
		if _, err := os.Stat(filepath.Join(cacheDir, "matushell", "icon-theme")); !os.IsNotExist(err) {
			t.Fatalf("state file should be removed when applying empty theme")
		}
	})

	t.Run("non_matugen_empty_falls_back_to_system_theme", func(t *testing.T) {
		tmp := t.TempDir()
		svc := newWithBackend(nil, Backend{
			ConfigDir: filepath.Join(tmp, "config"),
			CacheDir:  filepath.Join(tmp, "cache"),
			IconRoots: []string{filepath.Join(tmp, "icons")},
			GetEnv: func(key string) string {
				if key == "QS_ICON_THEME" {
					return "Breeze"
				}
				return ""
			},
			RunCmd: func(name string, args ...string) error {
				t.Fatalf("unexpected RunCmd %s %v when not matugen-managed", name, args)
				return nil
			},
		})

		res := svc.Apply("", true)
		if res.MatugenManaged {
			t.Fatalf("MatugenManaged = true, want false")
		}
		if res.AppliedTheme != "Breeze" {
			t.Fatalf("AppliedTheme = %q, want Breeze", res.AppliedTheme)
		}
	})
}

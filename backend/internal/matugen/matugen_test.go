package matugen

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
)

func TestCleanPath(t *testing.T) {
	testCases := []struct {
		input    string
		expected string
	}{
		{"file:///home/user/wall.png", "/home/user/wall.png"},
		{"/home/user/wall.png/", "/home/user/wall.png"},
		{"file:///home/user/wall.png/", "/home/user/wall.png"},
		{"file:///home/user/my%20wall.png", "/home/user/my wall.png"},
		{"/home/user/my%20wall.png/", "/home/user/my wall.png"},
	}

	for _, tc := range testCases {
		res := CleanPath(tc.input)
		if res != tc.expected {
			t.Errorf("CleanPath(%q) = %q; want %q", tc.input, res, tc.expected)
		}
	}
}

func TestParseMatugenRaw(t *testing.T) {
	rawJSON := []byte(`{
  "base16": {
    "base00": { "dark": "#150b09", "default": "#150b09", "light": "#bc918d" }
  },
  "colors": {
    "background": { "dark": "#1a1110", "default": "#1a1110", "light": "#fff8f7" },
    "primary": { "dark": "#ffb3ad", "default": "#ffb3ad", "light": "#904a45" },
    "primary_container": { "dark": "#73332f", "default": "#73332f", "light": "#ffdad6" }
  }
}`)

	s := &Service{}
	palette, err := s.parseMatugenRaw(rawJSON)
	if err != nil {
		t.Fatalf("parseMatugenRaw failed: %v", err)
	}

	if palette.Current != "#1a1110" {
		t.Errorf("Current = %q; want #1a1110", palette.Current)
	}
	if palette.Colors["dark"]["primary"] != "#ffb3ad" {
		t.Errorf("dark primary = %q; want #ffb3ad", palette.Colors["dark"]["primary"])
	}
	if palette.Colors["light"]["primary"] != "#904a45" {
		t.Errorf("light primary = %q; want #904a45", palette.Colors["light"]["primary"])
	}
	if palette.Base16["base00"] != "#150b09" {
		t.Errorf("base00 = %q; want #150b09", palette.Base16["base00"])
	}
}

func TestOledImportJSON(t *testing.T) {
	// Shape contract with matugen --import-json-string: per-mode color overrides
	// merge into the generated scheme before the JSON dump (see matugen example
	// custom.json). Surface must land as pure black in every mode.
	var parsed struct {
		Colors map[string]struct {
			Dark struct {
				Color string `json:"color"`
			} `json:"dark"`
			Default struct {
				Color string `json:"color"`
			} `json:"default"`
			Light struct {
				Color string `json:"color"`
			} `json:"light"`
		} `json:"colors"`
	}
	if err := json.Unmarshal([]byte(oledImportJSON), &parsed); err != nil {
		t.Fatalf("oledImportJSON is not valid JSON: %v", err)
	}
	surface, ok := parsed.Colors["surface"]
	if !ok {
		t.Fatal("oledImportJSON missing surface role")
	}
	for _, tc := range []struct {
		name string
		got  string
	}{
		{"dark", surface.Dark.Color},
		{"default", surface.Default.Color},
		{"light", surface.Light.Color},
	} {
		if tc.got != "#000000" {
			t.Errorf("surface %s = %q; want #000000", tc.name, tc.got)
		}
	}
}

func TestUpdateCurrentLink(t *testing.T) {
	tmpDir := t.TempDir()
	linkPath := filepath.Join(tmpDir, "matushell", "current")
	targetPath := filepath.Join(tmpDir, "wall.png")

	_ = os.WriteFile(targetPath, []byte("dummy image"), 0644)

	s := &Service{
		currentLink: linkPath,
	}

	s.updateCurrentLink(targetPath)

	resolved, err := os.Readlink(linkPath)
	if err != nil {
		t.Fatalf("Failed to read symlink %s: %v", linkPath, err)
	}

	if resolved != targetPath {
		t.Errorf("Symlink target = %q; want %q", resolved, targetPath)
	}

	// Update to a new target
	targetPath2 := filepath.Join(tmpDir, "wall2.png")
	_ = os.WriteFile(targetPath2, []byte("dummy image 2"), 0644)

	s.updateCurrentLink(targetPath2)

	resolved2, err := os.Readlink(linkPath)
	if err != nil {
		t.Fatalf("Failed to read updated symlink %s: %v", linkPath, err)
	}

	if resolved2 != targetPath2 {
		t.Errorf("Updated symlink target = %q; want %q", resolved2, targetPath2)
	}
}

func TestResolveTarget(t *testing.T) {
	cases := []struct {
		name     string
		resolver ImageResolver
		input    string
		want     string
		wantArg  string
	}{
		{
			name: "stub resolver returns thumbnail",
			resolver: func(path string) string {
				return "/cache/thumbs-sm/wall.webp"
			},
			input:   "file:///home/user/wall.png",
			want:    "/cache/thumbs-sm/wall.webp",
			wantArg: "/home/user/wall.png",
		},
		{
			name: "stub resolver signals extraction failure",
			resolver: func(path string) string {
				return ""
			},
			input:   "/home/user/clip.mp4",
			want:    "",
			wantArg: "/home/user/clip.mp4",
		},
		{
			name:     "nil resolver falls back to cleaned path",
			resolver: nil,
			input:    "file:///home/user/my%20wall.png/",
			want:     "/home/user/my wall.png",
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			var gotArg string
			var r ImageResolver
			if tc.resolver != nil {
				r = func(p string) string {
					gotArg = p
					return tc.resolver(p)
				}
			}
			s := &Service{resolveImage: r}
			if got := s.resolveTarget(tc.input); got != tc.want {
				t.Errorf("resolveTarget(%q) = %q, want %q", tc.input, got, tc.want)
			}
			if tc.resolver != nil && gotArg != tc.wantArg {
				t.Errorf("resolver received %q, want %q", gotArg, tc.wantArg)
			}
		})
	}
}

func TestClearMatugenCache(t *testing.T) {
	dir := t.TempDir()
	files := []string{
		"clip.mp4.cache",
		"vid--clip.webp.cache",
		"other.png.cache",
	}
	for _, f := range files {
		if err := os.WriteFile(filepath.Join(dir, f), []byte("x"), 0644); err != nil {
			t.Fatalf("write %s: %v", f, err)
		}
	}

	s := &Service{matugenImgDir: dir}
	s.clearMatugenCache("/home/user/clip.mp4", "/cache/thumbs-sm/vid--clip.webp")

	for _, removed := range []string{"clip.mp4.cache", "vid--clip.webp.cache"} {
		if _, err := os.Stat(filepath.Join(dir, removed)); !os.IsNotExist(err) {
			t.Errorf("expected %s to be removed, stat err = %v", removed, err)
		}
	}
	if _, err := os.Stat(filepath.Join(dir, "other.png.cache")); err != nil {
		t.Errorf("expected other.png.cache to remain, stat err = %v", err)
	}
}

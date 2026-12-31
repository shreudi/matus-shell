package skwd

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
)

func TestSanitizeTransitionColors(t *testing.T) {
	raw := map[string]map[string]string{
		"paper-heart": {
			"source":   "CUSTOM",
			"backdrop": "#1B1824",
			"heart":    "e94b42",
			"invalid":  "#ffffff",
		},
		"fadecolor": {
			"source": "palette",
			"colour": "not-hex",
		},
		"unknown-shader": {
			"source": "custom",
		},
	}

	got := sanitizeTransitionColors(raw)
	if len(got) != 2 {
		t.Fatalf("expected 2 sanitized transitions, got %d: %+v", len(got), got)
	}

	ph, ok := got["paper-heart"].(map[string]any)
	if !ok {
		t.Fatalf("expected paper-heart entry, got %+v", got["paper-heart"])
	}
	if ph["source"] != "custom" || ph["backdrop"] != "#1b1824" || ph["heart"] != "#e94b42" {
		t.Errorf("unexpected paper-heart map: %+v", ph)
	}
	if _, exists := ph["invalid"]; exists {
		t.Errorf("invalid slot key should be stripped")
	}

	fc, ok := got["fadecolor"].(map[string]any)
	if !ok {
		t.Fatalf("expected fadecolor entry, got %+v", got["fadecolor"])
	}
	if fc["source"] != "palette" {
		t.Errorf("fadecolor source = %v, want palette", fc["source"])
	}
	if _, exists := fc["colour"]; exists {
		t.Errorf("invalid hex colour should be stripped")
	}
}

func TestSyncSkwdPalette(t *testing.T) {
	cacheDir := t.TempDir()
	t.Setenv("SKWD_WALL_V2_CACHE", cacheDir)

	err := SyncSkwdPalette(map[string]string{
		"primary":          "#B9C8FF",
		"primaryText":      "001a41",
		"surface":          "#1b1824ff",
		"unknownRole":      "#123456",
		"surfaceContainer": "bad-hex",
	})
	if err != nil {
		t.Fatalf("SyncSkwdPalette failed: %v", err)
	}

	data, err := os.ReadFile(filepath.Join(cacheDir, "colors.json"))
	if err != nil {
		t.Fatalf("read colors.json: %v", err)
	}
	var parsed map[string]string
	if err := json.Unmarshal(data, &parsed); err != nil {
		t.Fatalf("unmarshal colors.json: %v", err)
	}
	if parsed["primary"] != "#b9c8ff" {
		t.Errorf("primary = %q, want #b9c8ff", parsed["primary"])
	}
	if parsed["primaryText"] != "#001a41" {
		t.Errorf("primaryText = %q, want #001a41", parsed["primaryText"])
	}
	if parsed["surface"] != "#1b1824" {
		t.Errorf("surface = %q, want #1b1824 (alpha stripped)", parsed["surface"])
	}
	if _, exists := parsed["unknownRole"]; exists {
		t.Errorf("unknownRole should not be written")
	}
	if _, exists := parsed["surfaceContainer"]; exists {
		t.Errorf("invalid hex should not be written")
	}
}

func TestEnsureSkwdConfig_TransitionColors(t *testing.T) {
	cfgHome := t.TempDir()
	t.Setenv("XDG_CONFIG_HOME", cfgHome)

	// Write explicit transition.colors
	ensureSkwdConfig(false, nil, map[string]map[string]string{
		"sunlit-arcade": {
			"source":  "custom",
			"columns": "#AABBCC",
		},
	})

	cfgPath := filepath.Join(cfgHome, "matushell", "skwd", "config.json")
	data, err := os.ReadFile(cfgPath)
	if err != nil {
		t.Fatalf("read config.json: %v", err)
	}
	var root map[string]any
	if err := json.Unmarshal(data, &root); err != nil {
		t.Fatalf("unmarshal config.json: %v", err)
	}
	tr, ok := root["transition"].(map[string]any)
	if !ok {
		t.Fatalf("expected transition object in config.json")
	}
	colors, ok := tr["colors"].(map[string]any)
	if !ok {
		t.Fatalf("expected transition.colors object in config.json")
	}
	arcade, ok := colors["sunlit-arcade"].(map[string]any)
	if !ok || arcade["source"] != "custom" || arcade["columns"] != "#aabbcc" {
		t.Fatalf("unexpected sunlit-arcade colors: %+v", arcade)
	}

	// Clearing with empty map removes transition.colors cleanly
	ensureSkwdConfig(false, nil, map[string]map[string]string{})
	data, err = os.ReadFile(cfgPath)
	if err != nil {
		t.Fatalf("read config.json after clear: %v", err)
	}
	root = nil
	if err := json.Unmarshal(data, &root); err != nil {
		t.Fatalf("unmarshal config.json after clear: %v", err)
	}
	if tr, ok := root["transition"].(map[string]any); ok {
		if _, exists := tr["colors"]; exists {
			t.Errorf("expected transition.colors to be deleted when cleared")
		}
	}
}

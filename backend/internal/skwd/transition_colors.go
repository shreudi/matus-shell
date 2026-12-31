package skwd

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"time"

	"matus/internal/logger"
)

// colourableTransitionSlots maps each of the 9 colourable skwd transitions to
// its valid slot keys (mirroring upstream paper-control/src/transitions/colours.rs).
var colourableTransitionSlots = map[string]map[string]bool{
	"photo-cutout":       {"backdrop": true, "panel": true, "second-panel": true},
	"slat-turn":          {"backdrop": true},
	"sunlit-arcade":      {"backdrop": true, "floor": true, "columns": true},
	"paper-heart":        {"backdrop": true, "heart": true},
	"circle-crop":        {"backdrop": true},
	"fadecolor":          {"colour": true},
	"ink-splash":         {"ink": true},
	"directional-scaled": {"backdrop": true},
	"puzzle-right":       {"backdrop": true},
}

// validPaletteKeys are the camelCase role keys accepted by skwd-config's RolePalette.
var validPaletteKeys = map[string]bool{
	"primary":          true,
	"primaryText":      true,
	"primaryContainer": true,
	"tertiary":         true,
	"surface":          true,
	"surfaceText":      true,
	"surfaceVariant":   true,
	"surfaceContainer": true,
	"background":       true,
	"outline":          true,
}

// skwdColorsPath resolves the colors.json path read by skwd-walld and skwd-paper.
func skwdColorsPath() string {
	if cacheDir := os.Getenv("SKWD_WALL_V2_CACHE"); cacheDir != "" {
		return filepath.Join(cacheDir, "colors.json")
	}
	cacheHome := os.Getenv("XDG_CACHE_HOME")
	if cacheHome == "" {
		cacheHome = filepath.Join(userHomeDir(), ".cache")
	}
	return filepath.Join(cacheHome, "skwd-wall-v2", "colors.json")
}

// writeJSONAtomic marshals v as indented JSON and atomically replaces path via
// a temp file + rename so readers never observe a half-written file.
func writeJSONAtomic(path string, v any) error {
	if err := os.MkdirAll(filepath.Dir(path), 0700); err != nil {
		return err
	}
	out, err := json.MarshalIndent(v, "", "  ")
	if err != nil {
		return err
	}
	tmp := fmt.Sprintf("%s.tmp.%d.%d", path, os.Getpid(), time.Now().UnixNano())
	defer os.Remove(tmp)
	if err := os.WriteFile(tmp, out, 0600); err != nil {
		return err
	}
	return os.Rename(tmp, path)
}

// normalizeHexColor validates a 6- or 8-digit hex colour string and returns
// a canonical lowercase "#rrggbb" or "#rrggbbaa" value.
func normalizeHexColor(raw string) (string, bool) {
	s := strings.TrimSpace(strings.TrimPrefix(raw, "#"))
	if len(s) != 6 && len(s) != 8 {
		return "", false
	}
	for _, c := range s {
		isHex := (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F')
		if !isHex {
			return "", false
		}
	}
	return "#" + strings.ToLower(s), true
}

// sanitizeTransitionColors filters and normalizes per-transition colour settings
// into the exact schema expected by skwd-wall-v2/config.json under transition.colors.
func sanitizeTransitionColors(raw map[string]map[string]string) map[string]any {
	if len(raw) == 0 {
		return nil
	}
	out := make(map[string]any)
	for id, entry := range raw {
		slots, ok := colourableTransitionSlots[id]
		if !ok || len(entry) == 0 {
			continue
		}
		clean := make(map[string]any)
		for k, v := range entry {
			if k == "source" {
				src := strings.ToLower(strings.TrimSpace(v))
				if src == "original" || src == "palette" || src == "custom" {
					clean["source"] = src
				}
				continue
			}
			if !slots[k] {
				continue
			}
			if hex, valid := normalizeHexColor(v); valid {
				clean[k] = hex
			}
		}
		if len(clean) > 0 {
			out[id] = clean
		}
	}
	if len(out) == 0 {
		return nil
	}
	return out
}

// SyncSkwdPalette atomically writes Matushell's active Material 3 palette into
// ~/.cache/skwd-wall-v2/colors.json so skwd's "palette" transition colour mode
// matches the active Matugen theme.
func SyncSkwdPalette(palette map[string]string) error {
	if len(palette) == 0 {
		return nil
	}
	clean := make(map[string]string, len(palette))
	for k, v := range palette {
		if !validPaletteKeys[k] {
			continue
		}
		hex, ok := normalizeHexColor(v)
		if !ok {
			continue
		}
		// RolePalette expects 6-digit #rrggbb; strip alpha if 8-digit.
		if len(hex) == 9 {
			hex = hex[:7]
		}
		clean[k] = hex
	}
	if len(clean) == 0 {
		return nil
	}

	colorsPath := skwdColorsPath()
	if err := writeJSONAtomic(colorsPath, clean); err != nil {
		return err
	}
	logger.Debugf("SKWD", "Synced M3 palette to %s", colorsPath)
	return nil
}

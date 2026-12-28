package skwd

import (
	"context"
	"encoding/json"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"time"

	"matus/internal/logger"
)

func readMatusConfig() (*minimalConfig, error) {
	configHome := os.Getenv("XDG_CONFIG_HOME")
	if configHome == "" {
		home, err := os.UserHomeDir()
		if err != nil {
			home = os.Getenv("HOME")
		}
		configHome = filepath.Join(home, ".config")
	}

	configPath := filepath.Join(configHome, "matushell", "config.json")
	data, err := os.ReadFile(configPath)
	if err != nil {
		return nil, err
	}

	var cfg minimalConfig
	if err := json.Unmarshal(data, &cfg); err != nil {
		return nil, err
	}
	return &cfg, nil
}

// cleanPath normalises a wallpaper path for walld and for cache-key agreement
// with matugen (hash.go CleanPath) and QML (MatusWallpaperService.cleanPath):
// strip file://, percent-decode, strip trailing slashes.
func cleanPath(p string) string {
	p = strings.TrimPrefix(p, "file://")
	if decoded, err := url.PathUnescape(p); err == nil {
		p = decoded
	}
	return strings.TrimRight(p, "/")
}

// Reconcile checks the active wallpaper in ~/.config/matushell/config.json against walld state.
// Walld is wanted for ANY wallpaper type while parallax is off (stills, GIFs, and Videos)
func (s *Service) Reconcile() {
	if !s.client.IsConnected() {
		return
	}

	cfg, err := readMatusConfig()
	if err != nil {
		logger.Debugf("SKWD", "Reconcile: could not read matushell config: %v", err)
		return
	}

	// Absent keys fall back to the QML defaults (enabled=true, parallax=true).
	enabled := cfg.Wallpaper.Enabled == nil || *cfg.Wallpaper.Enabled
	parallax := cfg.Wallpaper.ParallaxEnabled == nil || *cfg.Wallpaper.ParallaxEnabled
	wpPath := cleanPath(cfg.Wallpaper.Path)

	s.lastApplyMu.Lock()
	recentApply := time.Since(s.lastApplyAt) < 5*time.Second
	samePathRecent := s.lastApplyPath == wpPath && recentApply
	lastApplied := s.lastApplyPath
	s.lastApplyMu.Unlock()

	if walldWanted(cfg) {
		s.supervisor.Resume()

		if samePathRecent {
			logger.Debugf("SKWD", "Reconcile: %s freshly applied, skipping duplicate", wpPath)
			return
		}

		ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
		defer cancel()

		wType := wallpaperType(wpPath)
		logger.Infof("SKWD", "Reconciling %s wallpaper: %s", wType, wpPath)
		walldParams := map[string]any{
			"type":          wType,
			"path":          wpPath,
			"output":        "*",
			"mute":          true,
			"no_transition": true,
			"notify":        false,
		}
		if wType == wallKindWE {
			walldParams["we_id"] = ExtractWeID(wpPath)
		}
		_, err := s.client.Call(ctx, "wall.apply", walldParams)
		if err != nil {
			logger.Warnf("SKWD", "Reconcile apply failed: %v", err)
		}
		return
	}

	if recentApply {
		logger.Debugf("SKWD", "Reconcile: apply recently triggered (%s), skipping unload", lastApplied)
		return
	}

	if s.isIndexSessionActive() {
		logger.Debugf("SKWD", "Reconcile: index-only session active, keeping walld alive without apply")
		return
	}

	if !enabled {
		s.unloadWalld("wallpaper disabled")
	} else if parallax {
		s.unloadWalld("parallax active (stills only)")
	}
}

// walldWanted is the delegation predicate shared by the boot gate and
// Reconcile
func walldWanted(cfg *minimalConfig) bool {
	if cfg.Wallpaper.Enabled != nil && !*cfg.Wallpaper.Enabled {
		return false
	}
	if cfg.Wallpaper.ParallaxEnabled == nil || *cfg.Wallpaper.ParallaxEnabled {
		return false
	}
	return cleanPath(cfg.Wallpaper.Path) != ""
}

// unloadWalld stops the supervised walld and suppresses respawns
func (s *Service) unloadWalld(reason string) {
	logger.Infof("SKWD", "Unloading walld: %s", reason)
	s.supervisor.StopTemporarily()
	if s.client.IsConnected() {
		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
		defer cancel()
		_, _ = s.client.Call(ctx, "wall.set_paused", map[string]any{
			"paused": true,
			"output": "*",
		})
	}
}

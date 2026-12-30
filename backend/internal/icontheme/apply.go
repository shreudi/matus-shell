package icontheme

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"matus/internal/logger"
)

// IsMatugenManaged reports whether Matushell's matugen integration is active.
func (s *Service) IsMatugenManaged() bool {
	if s.backend.ConfigDir == "" {
		return false
	}
	configPath := filepath.Join(s.backend.ConfigDir, "matugen", "config.toml")
	if data, err := os.ReadFile(configPath); err == nil {
		content := string(data)
		if strings.Contains(content, "apply-gtk.sh") || strings.Contains(content, "qtengine") {
			return true
		}
	}
	scriptPath := filepath.Join(s.backend.ConfigDir, "matugen", "scripts", "apply-gtk.sh")
	if info, err := os.Stat(scriptPath); err == nil && !info.IsDir() {
		return true
	}
	return false
}

func (s *Service) stateFilePath() string {
	if s.backend.CacheDir == "" {
		return ""
	}
	return filepath.Join(s.backend.CacheDir, "matushell", "icon-theme")
}

// Apply resolves the dark/light variant for themeID and, when matugen manages
// icon theming, persists the configured theme and updates gsettings, GTK 3/4,
// and qtengine configuration atomically.
func (s *Service) Apply(themeID string, isDark bool) ApplyResult {
	s.mu.Lock()
	defer s.mu.Unlock()

	themeID = strings.TrimSpace(themeID)
	managed := s.IsMatugenManaged()

	if !managed {
		effective := themeID
		if effective == "" {
			effective = s.detectSystemTheme()
		}
		return ApplyResult{
			AppliedTheme:   s.ResolveVariant(effective, isDark),
			MatugenManaged: false,
		}
	}

	applied := s.ResolveVariant(themeID, isDark)

	if statePath := s.stateFilePath(); statePath != "" {
		if themeID == "" {
			if err := os.Remove(statePath); err != nil && !os.IsNotExist(err) {
				logger.Warnf("IconTheme", "failed to remove icon-theme state %s: %v", statePath, err)
			}
		} else {
			if err := writeFileAtomic(statePath, []byte(themeID+"\n"), 0o644); err != nil {
				logger.Warnf("IconTheme", "failed to persist icon-theme state %s: %v", statePath, err)
			}
		}
	}

	if err := s.backend.RunCmd("gsettings", "set", "org.gnome.desktop.interface", "icon-theme", applied); err != nil {
		logger.Debugf("IconTheme", "gsettings icon-theme apply skipped: %v", err)
	}

	if s.backend.ConfigDir != "" {
		for _, ver := range []string{"gtk-3.0", "gtk-4.0"} {
			iniPath := filepath.Join(s.backend.ConfigDir, ver, "settings.ini")
			if err := updateINIKey(iniPath, "Settings", "gtk-icon-theme-name", applied, true); err != nil {
				logger.Warnf("IconTheme", "failed to update %s: %v", iniPath, err)
			}
		}
	}

	if s.backend.QtEngineConfig != "" {
		if err := updateQtEngineConfig(s.backend.QtEngineConfig, applied); err != nil {
			logger.Warnf("IconTheme", "failed to update qtengine config: %v", err)
		}
	}

	return ApplyResult{
		AppliedTheme:   applied,
		MatugenManaged: true,
	}
}

func writeFileAtomic(path string, content []byte, perm os.FileMode) error {
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	tmp, err := os.CreateTemp(dir, ".matus-icontheme-*.tmp")
	if err != nil {
		return err
	}
	tmpName := tmp.Name()
	ok := false
	defer func() {
		if !ok {
			_ = os.Remove(tmpName)
		}
	}()
	if _, err := tmp.Write(content); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Chmod(perm); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	if err := os.Rename(tmpName, path); err != nil {
		return err
	}
	ok = true
	return nil
}

func updateINIKey(path, section, key, value string, createIfMissing bool) error {
	data, err := os.ReadFile(path)
	if err != nil {
		if !os.IsNotExist(err) {
			return err
		}
		if !createIfMissing {
			return nil
		}
		content := fmt.Sprintf("[%s]\n%s=%s\n", section, key, value)
		return writeFileAtomic(path, []byte(content), 0o644)
	}

	trimmedContent := strings.TrimRight(string(data), "\n")
	var lines []string
	if trimmedContent != "" {
		lines = strings.Split(trimmedContent, "\n")
	}

	secHdr := "[" + section + "]"
	inSec := false
	foundSec := false
	written := false
	out := make([]string, 0, len(lines)+3)

	for _, line := range lines {
		stripped := strings.TrimSpace(line)
		if strings.HasPrefix(stripped, "[") && strings.HasSuffix(stripped, "]") {
			if inSec && !written {
				out = append(out, key+"="+value)
				written = true
			}
			inSec = stripped == secHdr
			if inSec {
				foundSec = true
			}
			out = append(out, line)
			continue
		}
		if inSec {
			if k, _, ok := strings.Cut(stripped, "="); ok && strings.TrimSpace(k) == key {
				if !written {
					out = append(out, key+"="+value)
					written = true
				}
				continue
			}
		}
		out = append(out, line)
	}

	if !foundSec {
		if len(out) > 0 && strings.TrimSpace(out[len(out)-1]) != "" {
			out = append(out, "")
		}
		out = append(out, secHdr, key+"="+value)
	} else if inSec && !written {
		out = append(out, key+"="+value)
	}

	return writeFileAtomic(path, []byte(strings.Join(out, "\n")+"\n"), 0o644)
}

func updateQtEngineConfig(cfgPath, themeID string) error {
	info, err := os.Lstat(cfgPath)
	if err != nil {
		if os.IsNotExist(err) {
			return nil
		}
		return err
	}
	target := cfgPath
	if info.Mode()&os.ModeSymlink != 0 {
		resolved, err := filepath.EvalSymlinks(cfgPath)
		if err != nil {
			return err
		}
		target = resolved
		info, err = os.Stat(target)
		if err != nil {
			return err
		}
	}
	data, err := os.ReadFile(target)
	if err != nil {
		return err
	}
	var root map[string]any
	if err := json.Unmarshal(data, &root); err != nil {
		return err
	}
	if root == nil {
		root = make(map[string]any)
	}
	themeObj, ok := root["theme"].(map[string]any)
	if !ok || themeObj == nil {
		themeObj = make(map[string]any)
		root["theme"] = themeObj
	}
	themeObj["iconTheme"] = themeID
	encoded, err := json.MarshalIndent(root, "", "  ")
	if err != nil {
		return err
	}
	encoded = append(encoded, '\n')
	return writeFileAtomic(target, encoded, info.Mode().Perm())
}

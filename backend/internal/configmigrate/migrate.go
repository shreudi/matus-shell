package configmigrate

import (
	"fmt"
	"os"
	"path/filepath"

	"matus/internal/logger"
)

// ConfigHome returns $XDG_CONFIG_HOME or ~/.config.
func ConfigHome() string {
	if cfgDir := os.Getenv("XDG_CONFIG_HOME"); cfgDir != "" {
		return cfgDir
	}
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}
	return filepath.Join(home, ".config")
}

// MigrateLegacyConfigDir moves ~/.config/matushell to ~/.config/matus and
// removes the legacy directory. Safe to call on every startup.
func MigrateLegacyConfigDir() error {
	cfgHome := ConfigHome()
	return MigrateDir(
		filepath.Join(cfgHome, "matushell"),
		filepath.Join(cfgHome, "matus"),
	)
}

// MigrateDir moves oldDir to newDir if oldDir exists, merging into newDir when
// both exist, and removes oldDir afterward.
func MigrateDir(oldDir, newDir string) error {
	oldInfo, err := os.Lstat(oldDir)
	if err != nil {
		if os.IsNotExist(err) {
			return nil
		}
		return fmt.Errorf("stat legacy config dir: %w", err)
	}

	if _, err := os.Lstat(newDir); os.IsNotExist(err) {
		if err := os.MkdirAll(filepath.Dir(newDir), 0755); err != nil {
			return fmt.Errorf("create config parent dir: %w", err)
		}
		if err := os.Rename(oldDir, newDir); err != nil {
			return fmt.Errorf("rename legacy config dir: %w", err)
		}
		logger.Infof("Cfg", "Migrated legacy config directory %s -> %s", oldDir, newDir)
		return nil
	} else if err != nil {
		return fmt.Errorf("stat new config dir: %w", err)
	}

	if oldInfo.Mode()&os.ModeSymlink != 0 {
		logger.Warnf("Cfg", "Skipping legacy config directory %s: path is a symlink and %s already exists", oldDir, newDir)
		return nil
	}

	if err := mergeDir(oldDir, newDir); err != nil {
		return fmt.Errorf("merge legacy config dir: %w", err)
	}
	if err := os.RemoveAll(oldDir); err != nil {
		return fmt.Errorf("remove legacy config dir: %w", err)
	}
	logger.Infof("Cfg", "Merged legacy config directory %s -> %s and removed old directory", oldDir, newDir)
	return nil
}

func mergeDir(srcDir, dstDir string) error {
	entries, err := os.ReadDir(srcDir)
	if err != nil {
		return err
	}
	for _, entry := range entries {
		src := filepath.Join(srcDir, entry.Name())
		dst := filepath.Join(dstDir, entry.Name())

		dstInfo, dstErr := os.Lstat(dst)
		if os.IsNotExist(dstErr) {
			if err := os.Rename(src, dst); err != nil {
				return err
			}
			continue
		}
		if dstErr != nil {
			return dstErr
		}

		srcInfo, err := os.Lstat(src)
		if err != nil {
			return err
		}
		if srcInfo.IsDir() && dstInfo.IsDir() {
			if err := mergeDir(src, dst); err != nil {
				return err
			}
			continue
		}
		logger.Warnf("Cfg", "Skipping legacy config entry %s (destination %s already exists)", src, dst)
	}
	return nil
}

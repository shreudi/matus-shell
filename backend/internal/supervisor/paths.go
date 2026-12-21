package supervisor

import (
	"os"
	"path/filepath"
)

// DefaultSocketPath returns the default Unix domain socket path for matus.
func DefaultSocketPath() string {
	if runtimeDir := os.Getenv("XDG_RUNTIME_DIR"); runtimeDir != "" {
		return filepath.Join(runtimeDir, "matus.sock")
	}
	return filepath.Join(os.TempDir(), "matus.sock")
}

// CacheDir returns (and ensures) the matushell cache directory.
func CacheDir() string {
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}
	cacheDir := filepath.Join(home, ".cache", "matushell")
	_ = os.MkdirAll(cacheDir, 0755)
	return cacheDir
}

// LogPath returns the path to the active daemon log file.
func LogPath() string {
	return filepath.Join(CacheDir(), "matus.log")
}

// PidPath returns the path to the daemon PID file.
func PidPath() string {
	return filepath.Join(CacheDir(), "matus.pid")
}

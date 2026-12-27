package supervisor

import (
	"fmt"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"time"

	"matus/internal/hyproverride"
	"matus/internal/logger"
)

// Supervisor runs and manages the Quickshell child process.
type Supervisor struct {
	Verbose   bool
	ShellArgs []string
}

// New creates a new Supervisor instance.
func New(verbose bool, shellArgs []string) *Supervisor {
	return &Supervisor{
		Verbose:   verbose,
		ShellArgs: shellArgs,
	}
}

// childEnvWithout returns a copy of base with any entry matching key removed.
func childEnvWithout(base []string, key string) []string {
	prefix := key + "="
	out := make([]string, 0, len(base))
	for _, entry := range base {
		if strings.HasPrefix(entry, prefix) {
			continue
		}
		out = append(out, entry)
	}
	return out
}

// return with a custom QT_LOGGING_RULES
func childEnvWithLoggingRule(base []string, rule string) []string {
	for i, entry := range base {
		if strings.HasPrefix(entry, "QT_LOGGING_RULES=") {
			base[i] = entry + ";" + rule
			return base
		}
	}
	return append(base, "QT_LOGGING_RULES="+rule)
}

// childEnvWithQMLImportPath prepends dir to QML_IMPORT_PATH when dir exists as
// a directory, preserving any existing entries without duplicating dir.
func childEnvWithQMLImportPath(base []string, dir string) []string {
	if dir == "" {
		return base
	}
	info, err := os.Stat(dir)
	if err != nil || !info.IsDir() {
		return base
	}

	cleanDir := filepath.Clean(dir)
	for i, entry := range base {
		if !strings.HasPrefix(entry, "QML_IMPORT_PATH=") {
			continue
		}
		existing := strings.TrimPrefix(entry, "QML_IMPORT_PATH=")
		if existing == "" {
			base[i] = "QML_IMPORT_PATH=" + dir
			return base
		}
		for _, part := range strings.Split(existing, ":") {
			if part != "" && filepath.Clean(part) == cleanDir {
				return base
			}
		}
		base[i] = "QML_IMPORT_PATH=" + dir + ":" + existing
		return base
	}
	return append(base, "QML_IMPORT_PATH="+dir)
}

func setEnvVar(base []string, key, value string) []string {
	prefix := key + "="
	for i, entry := range base {
		if strings.HasPrefix(entry, prefix) {
			base[i] = prefix + value
			return base
		}
	}
	return append(base, prefix+value)
}

// childEnvWithCursorOverrides applies cursor theme/size overrides from
// shell-override.lua so restarted Quickshell instances don't inherit stale
// session XCURSOR_*/HYPRCURSOR_* values.
func childEnvWithCursorOverrides(base []string, overridePath string) []string {
	if overridePath == "" {
		return base
	}
	cfg, err := hyproverride.Load(overridePath)
	if err != nil {
		logger.Warnf("Supervisor", "Failed to load cursor overrides from %s: %v", overridePath, err)
		return base
	}
	if cfg.Cursor.Theme != nil && *cfg.Cursor.Theme != "" {
		base = setEnvVar(base, "XCURSOR_THEME", *cfg.Cursor.Theme)
		base = setEnvVar(base, "HYPRCURSOR_THEME", *cfg.Cursor.Theme)
	}
	if cfg.Cursor.Size != nil && *cfg.Cursor.Size > 0 {
		sz := strconv.Itoa(*cfg.Cursor.Size)
		base = setEnvVar(base, "XCURSOR_SIZE", sz)
		base = setEnvVar(base, "HYPRCURSOR_SIZE", sz)
	}
	return base
}

// Run executes the quickshell process with optimal environment flags and supervises its lifecycle.
func (s *Supervisor) Run() error {
	qsBin, err := exec.LookPath("qs")
	if err != nil {
		return fmt.Errorf("qs executable not found in PATH: %w", err)
	}

	cmd := exec.Command(qsBin, s.ShellArgs...)
	cmd.Stdin = os.Stdin
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr

	// Inherit environment without MATUS_DETACHED (so child processes such as
	// keybind-invoked `matus restart` don't skip detachment); ignore Qt 6.12
	// added qCWarnings on redundant text-input enable/disable calls.
	env := childEnvWithout(os.Environ(), "MATUS_DETACHED")
	env = childEnvWithLoggingRule(env, "qt.qpa.wayland.textinput.warning=false")
	if home, err := os.UserHomeDir(); err == nil && home != "" {
		env = childEnvWithQMLImportPath(env, filepath.Join(home, ".local", "lib", "qt6", "qml"))
	}
	env = childEnvWithCursorOverrides(env, hyproverride.DefaultPath())

	cmd.Env = env

	if s.Verbose {
		logger.Debugf("Supervisor", "Starting Quickshell: %s %v", qsBin, s.ShellArgs)
	}

	if err := cmd.Start(); err != nil {
		return fmt.Errorf("failed to start quickshell: %w", err)
	}

	// Capture OS signals and forward to child process
	sigChan := make(chan os.Signal, 1)
	signal.Notify(sigChan, os.Interrupt, syscall.SIGTERM, syscall.SIGHUP)

	done := make(chan error, 1)
	go func() {
		done <- cmd.Wait()
	}()

	select {
	case sig := <-sigChan:
		logger.Infof("Supervisor", "Received signal %v, shutting down Quickshell...", sig)
		if cmd.Process != nil {
			_ = cmd.Process.Signal(sig)

			// Wait briefly for graceful exit, then force kill if necessary
			select {
			case err = <-done:
				return err
			case <-time.After(3 * time.Second):
				logger.Warnf("Supervisor", "Quickshell did not exit in time; killing process...")
				_ = cmd.Process.Kill()
				return <-done
			}
		}
	case err = <-done:
		if err != nil {
			logger.Errorf("Supervisor", "Quickshell exited with error: %v", err)
			return err
		}
		logger.Infof("Supervisor", "Quickshell exited cleanly")
	}

	return nil
}

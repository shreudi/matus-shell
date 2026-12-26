package about

import (
	"context"
	"encoding/json"
	"fmt"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"

	"matus/internal/logger"
	"matus/internal/server"
)

var fallbackTerminals = []string{
	"kitty",
	"foot",
	"alacritty",
	"ghostty",
	"wezterm",
	"konsole",
	"gnome-terminal",
}

type updateStartResult struct {
	OK       bool   `json:"ok"`
	Terminal string `json:"terminal,omitempty"`
	Error    string `json:"error,omitempty"`
}

// Service exposes the get_about_info and run_update IPC handlers on the daemon socket server.
type Service struct {
	srv *server.Server
	cfg Config
}

// New registers the About IPC handlers on srv.
func New(srv *server.Server, cfg Config) *Service {
	s := &Service{
		srv: srv,
		cfg: cfg,
	}
	s.registerHandlers()
	return s
}

func (s *Service) registerHandlers() {
	s.srv.RegisterHandler("get_about_info", func(client net.Conn, raw []byte) error {
		var req struct {
			CheckRemote bool `json:"checkRemote"`
		}
		if len(raw) > 0 {
			if err := json.Unmarshal(raw, &req); err != nil {
				return fmt.Errorf("invalid get_about_info payload: %w", err)
			}
		}
		reqID := server.RequestID(raw)
		cfg := s.cfg
		s.srv.Go(func() {
			ctx, cancel := context.WithCancel(context.Background())
			defer cancel()
			go func() {
				select {
				case <-s.srv.Done():
					cancel()
				case <-ctx.Done():
				}
			}()
			info := Collect(ctx, cfg, req.CheckRemote)
			if err := s.srv.ReplyWithID(client, reqID, "about_info", info); err != nil {
				logger.Debugf("About", "Failed to send about_info reply: %v", err)
			}
		})
		return nil
	})

	s.srv.RegisterHandler("run_update", func(client net.Conn, raw []byte) error {
		reqID := server.RequestID(raw)
		s.srv.Go(func() {
			res := launchUpdateTerminal()
			if err := s.srv.ReplyWithID(client, reqID, "update_started", res); err != nil {
				logger.Debugf("About", "Failed to send update_started reply: %v", err)
			}
		})
		return nil
	})
}

func launchUpdateTerminal() updateStartResult {
	termPath, err := findTerminal(os.Getenv("TERMINAL"), exec.LookPath)
	if err != nil {
		logger.Warnf("About", "Cannot launch matus update: %v", err)
		return updateStartResult{
			OK:    false,
			Error: err.Error(),
		}
	}

	matusBin, err := resolveMatusBinary(os.Executable, exec.LookPath)
	if err != nil {
		logger.Warnf("About", "Cannot resolve matus binary: %v", err)
		return updateStartResult{
			OK:    false,
			Error: err.Error(),
		}
	}

	args := buildTerminalArgs(termPath, os.Getenv("SHELL"))
	cmd := exec.Command(termPath, args...)
	cmd.Env = append(os.Environ(), "MATUS_BIN="+matusBin)
	// Detach into its own session so `matus update` restarting the daemon
	// cannot terminate the interactive terminal mid-update.
	cmd.SysProcAttr = &syscall.SysProcAttr{Setsid: true}
	if err := cmd.Start(); err != nil {
		logger.Errorf("About", "Failed to launch %s for matus update: %v", termPath, err)
		return updateStartResult{
			OK:    false,
			Error: fmt.Sprintf("Failed to launch %s: %v", filepath.Base(termPath), err),
		}
	}

	// Reap asynchronously without blocking daemon shutdown on a long-lived terminal.
	go func() {
		_ = cmd.Wait()
	}()

	name := filepath.Base(termPath)
	logger.Infof("About", "Launched matus update in %s", name)
	return updateStartResult{
		OK:       true,
		Terminal: name,
	}
}

func findTerminal(envTerm string, lookPath func(string) (string, error)) (string, error) {
	candidates := make([]string, 0, len(fallbackTerminals)+1)
	if t := strings.TrimSpace(envTerm); t != "" {
		candidates = append(candidates, t)
	}
	candidates = append(candidates, fallbackTerminals...)

	for _, c := range candidates {
		if path, err := lookPath(c); err == nil && path != "" {
			return path, nil
		}
	}
	return "", fmt.Errorf("No terminal emulator found (set $TERMINAL or install kitty/foot/alacritty/ghostty)")
}

func resolveMatusBinary(executable func() (string, error), lookPath func(string) (string, error)) (string, error) {
	if exe, err := executable(); err == nil && exe != "" && !strings.HasSuffix(exe, " (deleted)") {
		return exe, nil
	}
	if path, err := lookPath("matus"); err == nil && path != "" {
		return path, nil
	}
	return "", fmt.Errorf("Could not find matus executable")
}

func buildShellArgs(userShell string) []string {
	shellPath := strings.TrimSpace(userShell)
	base := filepath.Base(shellPath)
	switch base {
	case "fish":
		return []string{shellPath, "-C", `"$MATUS_BIN" update`}
	case "bash", "zsh":
		return []string{
			"sh", "-c",
			`"$MATUS_BIN" update; exec "$1" -i`,
			"_", shellPath,
		}
	default:
		return []string{
			"sh", "-c",
			`"$MATUS_BIN" update; status=$?; printf '\nFinished (exit %d). Press Enter to close... ' "$status"; read -r _`,
		}
	}
}

func buildTerminalArgs(termPath, userShell string) []string {
	const (
		appID = "matus-update"
		title = "Matus Update"
	)
	shellCmd := buildShellArgs(userShell)

	switch filepath.Base(termPath) {
	case "foot":
		return append([]string{"-a", appID, "-T", title}, shellCmd...)
	case "kitty":
		return append([]string{"--class", appID, "--title", title}, shellCmd...)
	case "alacritty":
		return append([]string{"--class", appID, "--title", title, "-e"}, shellCmd...)
	case "ghostty":
		return append([]string{"--class=dev.matus.update", "--title=" + title, "-e"}, shellCmd...)
	case "wezterm":
		return append([]string{"start", "--class", appID, "--"}, shellCmd...)
	case "konsole":
		return append([]string{"--qwindowtitle", title, "-e"}, shellCmd...)
	case "gnome-terminal":
		return append([]string{"--title=" + title, "--"}, shellCmd...)
	default:
		return append([]string{"-e"}, shellCmd...)
	}
}

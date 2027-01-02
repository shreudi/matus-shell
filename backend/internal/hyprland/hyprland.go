package hyprland

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"os"
	"path/filepath"
	"strings"
	"time"

	"matus/internal/logger"
	"matus/internal/server"
)

const defaultTimeout = 2 * time.Second

// ErrNoSignature is returned when HYPRLAND_INSTANCE_SIGNATURE is not set in the environment.
var ErrNoSignature = errors.New("HYPRLAND_INSTANCE_SIGNATURE is not set")

// SocketPath returns the path to the active Hyprland IPC command socket
// ($XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock).
func SocketPath() (string, error) {
	return socketFile(".socket.sock")
}

// EventSocketPath returns the path to the active Hyprland IPC event socket
// ($XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock).
func EventSocketPath() (string, error) {
	return socketFile(".socket2.sock")
}

func socketFile(name string) (string, error) {
	sig := os.Getenv("HYPRLAND_INSTANCE_SIGNATURE")
	if sig == "" {
		return "", ErrNoSignature
	}
	runtimeDir := os.Getenv("XDG_RUNTIME_DIR")
	if runtimeDir == "" {
		return "", errors.New("XDG_RUNTIME_DIR is not set")
	}
	return filepath.Join(runtimeDir, "hypr", sig, name), nil
}

// Query sends a raw Hyprland IPC command (e.g. "eval ...", "reload", "j/monitors",
// "j/getoption decoration:rounding") over .socket.sock and returns the response bytes.
func Query(cmd string) ([]byte, error) {
	sockPath, err := SocketPath()
	if err != nil {
		return nil, err
	}
	return querySocket(sockPath, cmd, defaultTimeout)
}

func querySocket(sockPath, cmd string, timeout time.Duration) ([]byte, error) {
	conn, err := net.DialTimeout("unix", sockPath, timeout)
	if err != nil {
		return nil, fmt.Errorf("dial hyprland socket %s: %w", sockPath, err)
	}
	defer conn.Close()

	if err := conn.SetDeadline(time.Now().Add(timeout)); err != nil {
		return nil, fmt.Errorf("set hyprland socket deadline: %w", err)
	}

	if _, err := conn.Write([]byte(cmd)); err != nil {
		return nil, fmt.Errorf("write hyprland command: %w", err)
	}

	resp, err := io.ReadAll(conn)
	if err != nil {
		return nil, fmt.Errorf("read hyprland response: %w", err)
	}
	return resp, nil
}

// ActiveWindowClass queries Hyprland over .socket.sock for the active window's class.
// Returns an empty string on error or when no window is focused.
func ActiveWindowClass() string {
	resp, err := Query("j/activewindow")
	if err != nil || len(resp) == 0 {
		return ""
	}
	var win struct {
		Class string `json:"class"`
	}
	if err := json.Unmarshal(resp, &win); err != nil {
		return ""
	}
	return win.Class
}

type evalRequest struct {
	Script string `json:"script"`
}

type getOptionRequest struct {
	Option string `json:"option"`
}

// OptionReply is the payload sent for "hypr_option" responses.
type OptionReply struct {
	Option string `json:"option"`
	Value  any    `json:"value"`
}

// Service bridges daemon IPC actions to Hyprland's native Unix domain socket.
type Service struct {
	srv *server.Server
}

// New creates a Hyprland IPC service and registers its daemon actions.
func New(srv *server.Server) *Service {
	s := &Service{srv: srv}
	if srv != nil {
		srv.RegisterHandler("hypr_eval", s.handleEval)
		srv.RegisterHandler("hypr_reload", s.handleReload)
		srv.RegisterHandler("hypr_getoption", s.handleGetOption)
	}
	return s
}

// Close releases resources held by the service.
func (s *Service) Close() {}

func (s *Service) handleEval(_ net.Conn, raw []byte) error {
	var req evalRequest
	if err := json.Unmarshal(raw, &req); err != nil {
		return fmt.Errorf("parse hypr_eval request: %w", err)
	}
	script := strings.TrimSpace(req.Script)
	if script == "" {
		return errors.New("hypr_eval: empty script")
	}

	s.srv.Go(func() {
		if _, err := Query("eval " + script); err != nil {
			logger.Warnf("Hyprland", "hypr_eval failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleReload(_ net.Conn, _ []byte) error {
	s.srv.Go(func() {
		if _, err := Query("reload"); err != nil {
			logger.Warnf("Hyprland", "hypr_reload failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleGetOption(client net.Conn, raw []byte) error {
	var req getOptionRequest
	if err := json.Unmarshal(raw, &req); err != nil {
		return fmt.Errorf("parse hypr_getoption request: %w", err)
	}
	option := strings.TrimSpace(req.Option)
	if option == "" {
		return errors.New("hypr_getoption: empty option")
	}

	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		resp, err := Query("j/getoption " + option)
		if err != nil {
			logger.Warnf("Hyprland", "hypr_getoption %s failed: %v", option, err)
			return
		}
		var parsed any
		if err := json.Unmarshal(resp, &parsed); err != nil {
			logger.Warnf("Hyprland", "hypr_getoption %s invalid JSON: %v", option, err)
			return
		}
		if err := s.srv.ReplyWithID(client, reqID, "hypr_option", OptionReply{
			Option: option,
			Value:  parsed,
		}); err != nil {
			logger.Warnf("Hyprland", "hypr_getoption reply failed: %v", err)
		}
	})
	return nil
}

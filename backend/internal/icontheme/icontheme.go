package icontheme

import (
	"bufio"
	"context"
	"encoding/json"
	"fmt"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"
	"time"

	"matus/internal/logger"
	"matus/internal/server"
)

const cmdTimeout = 3 * time.Second

// Backend abstracts filesystem paths, environment lookup, and command execution for testing.
type Backend struct {
	HomeDir        string
	ConfigDir      string
	CacheDir       string
	QtEngineConfig string
	IconRoots      []string
	GetEnv         func(key string) string
	RunCmd         func(name string, args ...string) error
	RunOutput      func(name string, args ...string) (string, error)
}

func defaultBackend() Backend {
	home, _ := os.UserHomeDir()
	dataHome := os.Getenv("XDG_DATA_HOME")
	if dataHome == "" && home != "" {
		dataHome = filepath.Join(home, ".local", "share")
	}
	configDir := os.Getenv("XDG_CONFIG_HOME")
	if configDir == "" && home != "" {
		configDir = filepath.Join(home, ".config")
	}
	cacheDir := os.Getenv("XDG_CACHE_HOME")
	if cacheDir == "" && home != "" {
		cacheDir = filepath.Join(home, ".cache")
	}
	qtEngineCfg := os.Getenv("QTENGINE_CONFIG")
	if qtEngineCfg == "" && configDir != "" {
		qtEngineCfg = filepath.Join(configDir, "qtengine", "config.json")
	}

	var roots []string
	if dataHome != "" {
		roots = append(roots, filepath.Join(dataHome, "icons"))
	}
	if home != "" {
		roots = append(roots, filepath.Join(home, ".icons"))
	}
	roots = append(roots, "/usr/local/share/icons", "/usr/share/icons")

	return Backend{
		HomeDir:        home,
		ConfigDir:      configDir,
		CacheDir:       cacheDir,
		QtEngineConfig: qtEngineCfg,
		IconRoots:      roots,
		GetEnv:         os.Getenv,
		RunCmd:         defaultRunCmd,
		RunOutput:      defaultRunOutput,
	}
}

func defaultRunCmd(name string, args ...string) error {
	bin, err := exec.LookPath(name)
	if err != nil {
		return err
	}
	ctx, cancel := context.WithTimeout(context.Background(), cmdTimeout)
	defer cancel()
	return exec.CommandContext(ctx, bin, args...).Run()
}

func defaultRunOutput(name string, args ...string) (string, error) {
	bin, err := exec.LookPath(name)
	if err != nil {
		return "", err
	}
	ctx, cancel := context.WithTimeout(context.Background(), cmdTimeout)
	defer cancel()
	out, err := exec.CommandContext(ctx, bin, args...).Output()
	if err != nil {
		return "", err
	}
	return string(out), nil
}

// Service manages Freedesktop icon theme discovery, resolution, and application
// over the daemon IPC socket.
type Service struct {
	srv     *server.Server
	backend Backend
	mu      sync.Mutex
}

// New creates the icon theme service and registers its IPC handlers.
func New(srv *server.Server) *Service {
	return newWithBackend(srv, defaultBackend())
}

func newWithBackend(srv *server.Server, b Backend) *Service {
	if b.GetEnv == nil {
		b.GetEnv = os.Getenv
	}
	if b.RunCmd == nil {
		b.RunCmd = defaultRunCmd
	}
	if b.RunOutput == nil {
		b.RunOutput = defaultRunOutput
	}
	if b.QtEngineConfig == "" && b.ConfigDir != "" {
		b.QtEngineConfig = filepath.Join(b.ConfigDir, "qtengine", "config.json")
	}

	s := &Service{
		srv:     srv,
		backend: b,
	}

	if srv != nil {
		srv.RegisterHandler("icon_theme_list", s.handleList)
		srv.RegisterHandler("icon_theme_resolve", s.handleResolve)
		srv.RegisterHandler("icon_theme_apply", s.handleApply)
	}

	return s
}

// Close releases resources held by the service.
func (s *Service) Close() {}

func (s *Service) handleList(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		payload := s.List()
		if err := s.srv.ReplyWithID(client, reqID, "icon_theme_list", payload); err != nil {
			logger.Warnf("IconTheme", "icon_theme_list reply failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleResolve(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	var req ResolveRequest
	if len(raw) > 0 {
		if err := json.Unmarshal(raw, &req); err != nil {
			return fmt.Errorf("invalid icon_theme_resolve payload: %w", err)
		}
	}
	s.srv.Go(func() {
		icons := s.Resolve(req.Theme)
		if err := s.srv.ReplyWithID(client, reqID, "icon_theme_resolve", ResolvePayload{
			Theme: req.Theme,
			Icons: icons,
		}); err != nil {
			logger.Warnf("IconTheme", "icon_theme_resolve reply failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleApply(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	var req ApplyRequest
	if len(raw) > 0 {
		if err := json.Unmarshal(raw, &req); err != nil {
			return fmt.Errorf("invalid icon_theme_apply payload: %w", err)
		}
	}
	s.srv.Go(func() {
		res := s.Apply(req.Theme, req.IsDark)
		if err := s.srv.ReplyWithID(client, reqID, "icon_theme_apply", res); err != nil {
			logger.Warnf("IconTheme", "icon_theme_apply reply failed: %v", err)
		}
	})
	return nil
}

func parseINI(path string) (map[string]map[string]string, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()

	sections := make(map[string]map[string]string)
	current := ""
	scanner := bufio.NewScanner(f)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") || strings.HasPrefix(line, ";") {
			continue
		}
		if strings.HasPrefix(line, "[") && strings.HasSuffix(line, "]") {
			current = strings.TrimSpace(line[1 : len(line)-1])
			if _, ok := sections[current]; !ok {
				sections[current] = make(map[string]string)
			}
			continue
		}
		if current == "" {
			continue
		}
		k, v, ok := strings.Cut(line, "=")
		if !ok {
			continue
		}
		key := strings.TrimSpace(k)
		if _, exists := sections[current][key]; !exists {
			sections[current][key] = strings.TrimSpace(v)
		}
	}
	return sections, scanner.Err()
}

func splitCSV(raw string) []string {
	var out []string
	for _, part := range strings.Split(raw, ",") {
		trimmed := strings.TrimSpace(part)
		if trimmed != "" {
			out = append(out, trimmed)
		}
	}
	return out
}

func (s *Service) findThemeFolder(themeID string) string {
	if themeID == "" {
		return ""
	}
	for _, root := range s.backend.IconRoots {
		candidate := filepath.Join(root, themeID)
		info, err := os.Stat(candidate)
		if err != nil || !info.IsDir() {
			continue
		}
		idxInfo, err := os.Stat(filepath.Join(candidate, "index.theme"))
		if err == nil && !idxInfo.IsDir() {
			return candidate
		}
	}
	return ""
}

func (s *Service) detectSystemTheme() string {
	if env := strings.TrimSpace(s.backend.GetEnv("QS_ICON_THEME")); env != "" {
		return env
	}

	if s.backend.QtEngineConfig != "" {
		if data, err := os.ReadFile(s.backend.QtEngineConfig); err == nil {
			var cfg struct {
				Theme struct {
					IconTheme string `json:"iconTheme"`
				} `json:"theme"`
			}
			if json.Unmarshal(data, &cfg) == nil {
				if t := strings.TrimSpace(cfg.Theme.IconTheme); t != "" {
					return t
				}
			}
		}
	}

	if s.backend.ConfigDir != "" {
		for _, ver := range []string{"gtk-3.0", "gtk-4.0"} {
			iniPath := filepath.Join(s.backend.ConfigDir, ver, "settings.ini")
			if sections, err := parseINI(iniPath); err == nil {
				if val := strings.TrimSpace(sections["Settings"]["gtk-icon-theme-name"]); val != "" {
					return val
				}
			}
		}
	}

	if out, err := s.backend.RunOutput("gsettings", "get", "org.gnome.desktop.interface", "icon-theme"); err == nil {
		trimmed := strings.Trim(strings.TrimSpace(out), "'\"")
		if trimmed != "" {
			return trimmed
		}
	}

	return "Adwaita"
}

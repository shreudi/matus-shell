package nightlight

import (
	"encoding/json"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"

	"golang.org/x/sys/unix"

	"matus/internal/logger"
	"matus/internal/server"
)

const (
	maxCrashRetries = 5
)

// Service supervises the hyprsunset child process and manages temperature states.
type Service struct {
	srv         *server.Server
	available   bool
	enabled     bool
	currentTemp int
	currentMode string
	cmd         *exec.Cmd
	crashCount  int
	mu          sync.RWMutex
	quit        chan struct{}
}

// New creates and initializes the NightLight Service.
func New(srv *server.Server) *Service {
	_, err := exec.LookPath("hyprsunset")
	available := err == nil

	s := &Service{
		srv:         srv,
		available:   available,
		enabled:     false,
		currentTemp: 4500,
		currentMode: "night",
		quit:        make(chan struct{}),
	}

	s.registerHandlers()

	if available {
		logger.Debugf("NightLight", "hyprsunset available")
		// Clean up existing unmanaged hyprsunset instances without spawning pkill
		killProcessesByComm("/proc", "hyprsunset", syscall.SIGTERM)
	} else {
		logger.Infof("NightLight", "hyprsunset not found in PATH")
	}

	return s
}

// Close terminates hyprsunset process on shutdown.
func (s *Service) Close() {
	s.mu.Lock()
	if s.cmd != nil && s.cmd.Process != nil {
		_ = s.cmd.Process.Kill()
	}
	s.mu.Unlock()
	close(s.quit)
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("get_nightlight", func(client net.Conn, raw []byte) error {
		return s.srv.Reply(client, "nightlight", s.Data())
	})

	s.srv.RegisterHandler("set_nightlight", func(client net.Conn, raw []byte) error {
		var req SetNightLightRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.Apply(req)
		return nil
	})
}

// Data returns a snapshot of current night light state.
func (s *Service) Data() NightLightData {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return NightLightData{
		Available:   s.available,
		Enabled:     s.enabled,
		CurrentTemp: s.currentTemp,
		CurrentMode: s.currentMode,
	}
}

func (s *Service) broadcast() {
	if s.srv != nil {
		s.srv.Broadcast("nightlight", s.Data())
	}
}

// Apply updates configuration fields and restarts hyprsunset if needed.
func (s *Service) Apply(req SetNightLightRequest) {
	s.mu.Lock()
	if !s.available {
		s.mu.Unlock()
		return
	}

	stateChanged := false
	tempChanged := false

	if req.Enabled != nil && *req.Enabled != s.enabled {
		s.enabled = *req.Enabled
		stateChanged = true
	}
	if req.CurrentTemp > 0 && req.CurrentTemp != s.currentTemp {
		s.currentTemp = req.CurrentTemp
		tempChanged = true
	}
	if req.CurrentMode != "" {
		s.currentMode = req.CurrentMode
	}

	enabled := s.enabled
	s.mu.Unlock()

	if stateChanged {
		if enabled {
			s.startProcess()
		} else {
			s.stopProcess()
		}
	} else if enabled && tempChanged {
		s.startProcess()
	}

	s.broadcast()
}

func (s *Service) startProcess() {
	s.mu.Lock()
	defer s.mu.Unlock()

	if !s.available || !s.enabled {
		return
	}

	if s.cmd != nil && s.cmd.Process != nil {
		_ = s.cmd.Process.Kill()
		s.cmd = nil
	}

	tempStr := strconv.Itoa(s.currentTemp)
	cmd := exec.Command("hyprsunset", "--temperature", tempStr)
	s.cmd = cmd
	startedAt := time.Now()

	if err := cmd.Start(); err != nil {
		logger.Errorf("NightLight", "Failed to start hyprsunset: %v", err)
		return
	}

	logger.Infof("NightLight", "Started hyprsunset at %sK (mode: %s)", tempStr, s.currentMode)

	go func(runningCmd *exec.Cmd) {
		err := runningCmd.Wait()
		s.handleProcessExit(runningCmd, startedAt, err)
	}(cmd)
}

func (s *Service) handleProcessExit(runningCmd *exec.Cmd, startedAt time.Time, err error) {
	s.mu.Lock()
	// If this is no longer the active command, ignore exit
	if s.cmd != runningCmd {
		s.mu.Unlock()
		return
	}

	if !s.enabled {
		s.mu.Unlock()
		return
	}

	// Only a stable run (30s uptime) clears the crash counter —
	// resetting on every respawn made the retry cap unreachable.
	if time.Since(startedAt) >= 30*time.Second {
		s.crashCount = 0
	}
	s.crashCount++
	if s.crashCount >= maxCrashRetries {
		count := s.crashCount
		s.enabled = false
		s.mu.Unlock()
		logger.Errorf("NightLight", "hyprsunset crashed %d times, disabling", count)
		s.broadcast()
		return
	}
	count := s.crashCount
	s.mu.Unlock()

	logger.Warnf("NightLight", "hyprsunset exited (%v), restarting (attempt %d/%d)", err, count, maxCrashRetries)
	time.AfterFunc(1*time.Second, func() {
		select {
		case <-s.quit:
			return
		default:
		}
		s.startProcess()
	})
}

// killProcessesByComm scans procDir for processes belonging to the current UID
// whose /proc/<pid>/comm exactly matches targetComm and sends sig to each.
func killProcessesByComm(procDir, targetComm string, sig syscall.Signal) {
	pids := findPidsByComm(procDir, targetComm, uint32(os.Getuid()))
	for _, pid := range pids {
		_ = syscall.Kill(pid, sig)
	}
}

func findPidsByComm(procDir, targetComm string, uid uint32) []int {
	entries, err := os.ReadDir(procDir)
	if err != nil {
		return nil
	}
	var pids []int
	var buf [64]byte
	for _, entry := range entries {
		pid, err := strconv.Atoi(entry.Name())
		if err != nil || pid <= 0 {
			continue
		}
		commPath := filepath.Join(procDir, entry.Name(), "comm")
		fd, err := unix.Open(commPath, unix.O_RDONLY|unix.O_CLOEXEC, 0)
		if err != nil {
			continue
		}
		n, rerr := unix.Read(fd, buf[:])
		_ = unix.Close(fd)
		if rerr != nil || n <= 0 {
			continue
		}
		if strings.TrimRight(string(buf[:n]), "\r\n") != targetComm {
			continue
		}
		info, err := os.Stat(filepath.Join(procDir, entry.Name()))
		if err != nil {
			continue
		}
		if stat, ok := info.Sys().(*syscall.Stat_t); ok && stat.Uid != uid {
			continue
		}
		pids = append(pids, pid)
	}
	return pids
}

func (s *Service) stopProcess() {
	s.mu.Lock()
	defer s.mu.Unlock()

	if s.cmd != nil && s.cmd.Process != nil {
		_ = s.cmd.Process.Kill()
		s.cmd = nil
	}
	logger.Infof("NightLight", "Stopped hyprsunset")
}

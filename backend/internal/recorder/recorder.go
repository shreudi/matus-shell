package recorder

import (
	"encoding/json"
	"fmt"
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
	gsrBinaryName   = "gpu-screen-recorder"
	gsrCommName     = "gpu-screen-reco" // Linux TASK_COMM_LEN - 1 (15 chars)
	idleScanCadence = 4 * time.Second
	activeScanTick  = 1 * time.Second
)

var procDir = "/proc"

// DefaultSaveDir returns the directory where recordings are saved.
func DefaultSaveDir() string {
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}
	return filepath.Join(home, "Videos", "Recordings")
}

// DefaultConfigPath returns the path to Matushell's config.json.
func DefaultConfigPath() string {
	if cfgDir := os.Getenv("XDG_CONFIG_HOME"); cfgDir != "" {
		return filepath.Join(cfgDir, "matushell", "config.json")
	}
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}
	return filepath.Join(home, ".config", "matushell", "config.json")
}

// LoadRecordingConfig reads services.recording from Matushell's config.json,
// falling back to sensible defaults when the file or fields are absent.
func LoadRecordingConfig(configPath string) StartRequest {
	req := StartRequest{
		FPS:     60,
		Quality: "very_high",
		Tune:    "quality",
		Audio:   "default_output",
	}
	if configPath == "" {
		configPath = DefaultConfigPath()
	}
	data, err := os.ReadFile(configPath)
	if err != nil {
		return req
	}
	var parsed struct {
		Services struct {
			Recording struct {
				FPS     int    `json:"fps"`
				Quality string `json:"quality"`
				Bitrate int    `json:"bitrate"`
				Tune    string `json:"tune"`
			} `json:"recording"`
		} `json:"services"`
	}
	if err := json.Unmarshal(data, &parsed); err != nil {
		return req
	}
	rec := parsed.Services.Recording
	if rec.FPS > 0 {
		req.FPS = rec.FPS
	}
	if rec.Quality != "" {
		req.Quality = rec.Quality
	}
	if rec.Bitrate > 0 {
		req.Bitrate = rec.Bitrate
	}
	if rec.Tune != "" {
		req.Tune = rec.Tune
	}
	return req
}

// Service manages gpu-screen-recorder observation, elapsed timer, pause, and saving.
type Service struct {
	srv              *server.Server
	recording        bool
	starting         bool
	stopping         bool
	paused           bool
	elapsedSeconds   int
	activeFile       string
	saveDir          string
	cmd              *exec.Cmd
	exited           chan struct{}
	externalPid      int
	externalStart    time.Time
	externalOutput   string
	externalPausedAt time.Time
	mu               sync.RWMutex
	quit             chan struct{}
	closeOnce        sync.Once
}

// New creates and initializes the Recorder Service.
func New(srv *server.Server) *Service {
	saveDir := DefaultSaveDir()
	_ = os.MkdirAll(saveDir, 0755)

	s := &Service{
		srv:     srv,
		saveDir: saveDir,
		quit:    make(chan struct{}),
	}

	s.registerHandlers()
	go s.scanLoop()
	return s
}

// Close shuts down the recorder watcher without killing active gpu-screen-recorder sessions.
func (s *Service) Close() {
	s.closeOnce.Do(func() {
		close(s.quit)
	})
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("get_recorder", func(client net.Conn, raw []byte) error {
		return s.srv.Reply(client, "recorder", s.Data())
	})

	s.srv.RegisterHandler("record_start", func(client net.Conn, raw []byte) error {
		var req StartRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.Start(req)
		return nil
	})

	s.srv.RegisterHandler("record_stop", func(client net.Conn, raw []byte) error {
		s.srv.Go(func() {
			s.Stop()
		})
		return nil
	})

	s.srv.RegisterHandler("record_pause", func(client net.Conn, raw []byte) error {
		s.TogglePause()
		return nil
	})
}

// FormatElapsed converts seconds to HH:MM:SS or MM:SS string.
func FormatElapsed(total int) string {
	if total >= 3600 {
		return fmt.Sprintf("%02d:%02d:%02d", total/3600, (total%3600)/60, total%60)
	}
	return fmt.Sprintf("%02d:%02d", total/60, total%60)
}

// Data returns a snapshot of recorder status.
func (s *Service) Data() RecorderData {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return RecorderData{
		Recording:        s.recording,
		Paused:           s.paused,
		ElapsedSeconds:   s.elapsedSeconds,
		FormattedElapsed: FormatElapsed(s.elapsedSeconds),
	}
}

func (s *Service) broadcast() {
	if s.srv != nil {
		s.srv.Broadcast("recorder", s.Data())
	}
}

// scanLoop adopts gpu-screen-recorder sessions the daemon did not spawn.
// Uses a 1s cadence while tracking an external session (for elapsed-time updates)
// and a slower 4s cadence when idle to minimize /proc scanning.
func (s *Service) scanLoop() {
	timer := time.NewTimer(idleScanCadence)
	defer timer.Stop()
	for {
		select {
		case <-s.quit:
			return
		case <-timer.C:
			s.reconcile(procDir)
			s.mu.RLock()
			activeExternal := s.externalPid != 0 && s.cmd == nil
			s.mu.RUnlock()
			if activeExternal {
				timer.Reset(activeScanTick)
			} else {
				timer.Reset(idleScanCadence)
			}
		}
	}
}

// reconcile merges an external gpu-screen-recorder session into the shared
// state; the scan runs outside the lock so IPC queries are never blocked.
func (s *Service) reconcile(dir string) {
	s.mu.RLock()
	if s.cmd != nil {
		s.mu.RUnlock()
		return
	}
	extPid := s.externalPid
	extStart := s.externalStart
	extOut := s.externalOutput
	s.mu.RUnlock()

	var (
		pid     int
		started time.Time
		output  string
	)
	if extPid != 0 {
		// Cheap liveness check instead of walking all of /proc.
		if isExternalAlive(dir, extPid) {
			pid = extPid
			started = extStart
			output = extOut
		}
	} else {
		pid, started, output = findExternal(dir)
	}

	s.mu.Lock()
	// Re-check under lock in case Start() spawned our own child concurrently.
	if s.cmd != nil {
		s.mu.Unlock()
		return
	}

	if s.stopping {
		if s.externalPid != 0 && pid == s.externalPid {
			// External process is still finalizing after Stop()
			s.mu.Unlock()
			return
		}
		// External process has exited after Stop()
		endedOutput := s.externalOutput
		s.externalPid = 0
		s.externalOutput = ""
		s.stopping = false
		s.mu.Unlock()

		if endedOutput != "" {
			if _, err := os.Stat(endedOutput); err == nil {
				notifySavedFn(endedOutput, filepath.Dir(endedOutput))
			} else {
				logger.Warnf("Recorder", "External recording output not found: %s", endedOutput)
			}
		}
		return
	}

	changed := false
	endedOutput := ""
	switch {
	case pid == 0 && s.externalPid == 0:
	case pid == 0:
		logger.Infof("Recorder", "External gpu-screen-recorder session ended")
		endedOutput = s.externalOutput
		s.recording = false
		s.externalPid = 0
		s.externalOutput = ""
		s.paused = false
		s.elapsedSeconds = 0
		changed = true
	case pid != s.externalPid:
		if output != "" {
			logger.Infof("Recorder", "Adopting external gpu-screen-recorder session (pid %d, output %s)", pid, output)
		} else {
			logger.Infof("Recorder", "Adopting external gpu-screen-recorder session (pid %d)", pid)
		}
		s.recording = true
		s.externalPid = pid
		s.externalStart = started
		s.externalOutput = output
		s.elapsedSeconds = int(time.Since(started).Seconds())
		s.paused = false
		changed = true
	case !s.paused:
		s.elapsedSeconds = int(time.Since(s.externalStart).Seconds())
		changed = true
	}
	s.mu.Unlock()

	if changed {
		s.broadcast()
	}

	// gsr finalizes before exiting, so the file is complete once the pid is gone.
	if endedOutput != "" {
		if _, err := os.Stat(endedOutput); err == nil {
			notifySavedFn(endedOutput, filepath.Dir(endedOutput))
		} else {
			logger.Warnf("Recorder", "External recording output not found: %s", endedOutput)
		}
	}
}

func readProcComm(commPath string) (string, bool) {
	fd, err := unix.Open(commPath, unix.O_RDONLY|unix.O_CLOEXEC, 0)
	if err != nil {
		return "", false
	}
	var buf [64]byte
	n, err := unix.Read(fd, buf[:])
	_ = unix.Close(fd)
	if err != nil || n <= 0 {
		return "", false
	}
	return strings.TrimRight(string(buf[:n]), "\r\n"), true
}

func isGsrComm(comm string) bool {
	return comm == gsrCommName || comm == gsrBinaryName
}

// isExternalAlive checks whether an already-adopted external gpu-screen-recorder
// PID is still alive and still matches gpu-screen-recorder, without walking /proc.
func isExternalAlive(dir string, pid int) bool {
	if pid <= 0 {
		return false
	}
	if dir == "/proc" {
		if err := unix.Kill(pid, 0); err != nil && err != unix.EPERM {
			return false
		}
	}
	procPath := filepath.Join(dir, strconv.Itoa(pid))
	if comm, ok := readProcComm(filepath.Join(procPath, "comm")); ok {
		return isGsrComm(comm)
	}
	cmdline, err := os.ReadFile(filepath.Join(procPath, "cmdline"))
	if err != nil {
		return false
	}
	argv0, _, _ := strings.Cut(string(cmdline), "\x00")
	return filepath.Base(argv0) == gsrBinaryName
}

// findExternal finds a running gpu-screen-recorder process: pid, start time,
// and -o output path.
func findExternal(dir string) (int, time.Time, string) {
	entries, err := os.ReadDir(dir)
	if err != nil {
		return 0, time.Time{}, ""
	}
	currentUid := uint32(os.Getuid())
	for _, entry := range entries {
		pid, err := strconv.Atoi(entry.Name())
		if err != nil {
			continue
		}
		procPath := filepath.Join(dir, entry.Name())
		// Fast filter: read /proc/<pid>/comm into a small stack buffer before
		// touching stat or cmdline.
		if comm, ok := readProcComm(filepath.Join(procPath, "comm")); ok && !isGsrComm(comm) {
			continue
		}
		info, err := os.Stat(procPath)
		if err != nil {
			continue
		}
		if stat, ok := info.Sys().(*syscall.Stat_t); ok {
			if stat.Uid != currentUid {
				continue
			}
		}
		cmdline, err := os.ReadFile(filepath.Join(procPath, "cmdline"))
		if err != nil {
			continue
		}
		argv0, _, _ := strings.Cut(string(cmdline), "\x00")
		if filepath.Base(argv0) != gsrBinaryName {
			continue
		}
		// /proc/<pid> mtime is the process start time.
		return pid, info.ModTime(), parseOutput(procPath, string(cmdline))
	}
	return 0, time.Time{}, ""
}

// extracts the -o output file from a gpu-screen-recorder cmdline.
func parseOutput(procEntry string, cmdline string) string {
	args := strings.Split(cmdline, "\x00")
	for i, arg := range args {
		if arg == "-o" && i+1 < len(args) && args[i+1] != "" {
			out := args[i+1]
			if filepath.IsAbs(out) {
				return out
			}
			if cwd, err := os.Readlink(filepath.Join(procEntry, "cwd")); err == nil {
				return filepath.Join(cwd, out)
			}
			return ""
		}
	}
	return ""
}

// FindRunning returns the pid, start time, and output path of any active gpu-screen-recorder process.
func FindRunning() (int, time.Time, string) {
	return findExternal(procDir)
}

func signalRunning(sig syscall.Signal) (bool, error) {
	pid, _, _ := findExternal(procDir)
	if pid == 0 {
		return false, nil
	}
	if err := syscall.Kill(pid, sig); err != nil {
		return true, err
	}
	return true, nil
}

// StopRunning sends SIGINT to any active gpu-screen-recorder process.
func StopRunning() (bool, error) {
	return signalRunning(syscall.SIGINT)
}

// TogglePauseRunning sends SIGUSR2 to any active gpu-screen-recorder process.
func TogglePauseRunning() (bool, error) {
	return signalRunning(syscall.SIGUSR2)
}

// BuildGsrArgs constructs the gpu-screen-recorder CLI arguments for a recording request.
func BuildGsrArgs(req StartRequest, outputPath string) []string {
	args := []string{}
	if req.Mode == "region" && req.Region != "" {
		args = append(args, "-w", "region", "-region", req.Region)
	} else if req.Monitor != "" {
		args = append(args, "-w", req.Monitor)
	} else {
		args = append(args, "-w", "screen")
	}

	fps := req.FPS
	if fps <= 0 {
		fps = 60
	}
	args = append(args, "-f", strconv.Itoa(fps))

	if req.Bitrate > 0 {
		args = append(args, "-bm", "cbr", "-q", strconv.Itoa(req.Bitrate*1000))
	} else {
		q := req.Quality
		if q == "" {
			q = "very_high"
		}
		args = append(args, "-q", q)
	}

	tune := req.Tune
	if tune == "" {
		tune = "quality"
	}
	args = append(args, "-tune", tune)

	audio := req.Audio
	if audio == "" {
		audio = "default_output"
	}
	if audio != "none" {
		args = append(args, "-a", audio)
	}

	args = append(args, "-c", "mp4", "-o", outputPath)
	return args
}

// StartDetached spawns gpu-screen-recorder in its own session (Setsid: true) writing directly to saveDir.
func StartDetached(req StartRequest, saveDir string) (*exec.Cmd, string, error) {
	if saveDir == "" {
		saveDir = DefaultSaveDir()
	}
	if err := os.MkdirAll(saveDir, 0755); err != nil {
		return nil, "", err
	}
	timestamp := time.Now().Format("2006-01-02_15.04.05")
	outPath := filepath.Join(saveDir, fmt.Sprintf("recording_%s.mp4", timestamp))
	args := BuildGsrArgs(req, outPath)

	cmd := exec.Command("gpu-screen-recorder", args...)
	cmd.SysProcAttr = &syscall.SysProcAttr{Setsid: true}
	if err := cmd.Start(); err != nil {
		return nil, "", err
	}
	return cmd, outPath, nil
}

// Start launches gpu-screen-recorder with the requested parameters.
func (s *Service) Start(req StartRequest) {
	s.mu.Lock()
	if s.recording || s.stopping || s.starting {
		s.mu.Unlock()
		return
	}
	s.starting = true
	saveDir := s.saveDir
	s.mu.Unlock()

	// Refuse if an external session exists that the scanner has not adopted yet.
	if pid, _, _ := findExternal(procDir); pid != 0 {
		s.mu.Lock()
		s.starting = false
		s.mu.Unlock()
		logger.Warnf("Recorder", "Refusing to start: external gpu-screen-recorder already running (pid %d)", pid)
		return
	}

	cmd, outPath, err := StartDetached(req, saveDir)
	if err != nil {
		s.mu.Lock()
		s.starting = false
		s.mu.Unlock()
		logger.Errorf("Recorder", "Failed to start gpu-screen-recorder: %v", err)
		return
	}

	s.mu.Lock()
	s.starting = false
	s.activeFile = outPath
	s.cmd = cmd
	s.recording = true
	s.paused = false
	s.elapsedSeconds = 0

	exited := make(chan struct{})
	s.exited = exited
	s.mu.Unlock()

	logger.Infof("Recorder", "Started recording -> %s", outPath)
	s.broadcast()
	go func() {
		_ = exec.Command("notify-send", "-a", "ScreenRecorder", "-t", "4000", "Recording started", "Recording...").Run()
	}()

	// exits when the process exit is observed (stop or crash).
	ticker := time.NewTicker(1 * time.Second)
	go func() {
		for {
			select {
			case <-exited:
				return
			case <-ticker.C:
				s.mu.RLock()
				rec := s.recording
				p := s.paused
				s.mu.RUnlock()

				if rec && !p {
					s.mu.Lock()
					s.elapsedSeconds++
					s.mu.Unlock()
					s.broadcast()
				}
			}
		}
	}()

	// Sole owner of cmd.Wait() an unexpected exit resets state and saves
	// the partial recording instead of leaving "recording" stuck on.
	go func() {
		err := cmd.Wait()

		s.mu.Lock()
		crashed := s.recording && s.cmd == cmd
		if crashed {
			s.recording = false
			s.paused = false
			s.stopping = true
		}
		s.mu.Unlock()
		ticker.Stop()
		close(exited)

		if !crashed {
			return
		}
		logger.Warnf("Recorder", "gpu-screen-recorder exited unexpectedly: %v", err)
		s.finalize()

		s.mu.Lock()
		s.stopping = false
		s.cmd = nil
		s.mu.Unlock()

		s.broadcast()
	}()
}

// TogglePause flips recording pause state via SIGUSR2.
func (s *Service) TogglePause() {
	s.mu.Lock()
	// External session: SIGUSR2 toggles pause
	if s.recording && s.cmd == nil && s.externalPid != 0 {
		pid := s.externalPid
		s.paused = !s.paused
		if s.paused {
			s.externalPausedAt = time.Now()
		} else if !s.externalPausedAt.IsZero() {
			s.externalStart = s.externalStart.Add(time.Since(s.externalPausedAt))
			s.externalPausedAt = time.Time{}
			s.elapsedSeconds = int(time.Since(s.externalStart).Seconds())
		}
		s.mu.Unlock()

		s.broadcast()
		_ = syscall.Kill(pid, syscall.SIGUSR2)
		return
	}

	if !s.recording || s.cmd == nil || s.cmd.Process == nil {
		s.mu.Unlock()
		return
	}
	_ = s.cmd.Process.Signal(syscall.SIGUSR2)
	s.paused = !s.paused
	s.mu.Unlock()

	s.broadcast()
}

// Stop terminates recording gracefully with SIGINT and moves finalized file.
func (s *Service) Stop() {
	s.mu.Lock()
	// External session: SIGINT the foreign pid; the scanner confirms the exit.
	if s.recording && s.cmd == nil && s.externalPid != 0 {
		pid := s.externalPid
		s.recording = false
		s.stopping = true
		s.paused = false
		s.elapsedSeconds = 0
		s.mu.Unlock()

		s.broadcast()
		logger.Infof("Recorder", "Stopping external gpu-screen-recorder (pid %d)", pid)
		_ = syscall.Kill(pid, syscall.SIGINT)
		return
	}

	if !s.recording || s.stopping || s.cmd == nil || s.cmd.Process == nil {
		s.mu.Unlock()
		return
	}

	cmd := s.cmd
	exited := s.exited
	s.recording = false
	s.stopping = true
	s.paused = false
	s.mu.Unlock()

	s.broadcast()

	logger.Infof("Recorder", "Stopping recording and waiting for container finalization...")

	// Send SIGINT for clean mp4 moov flush; the exit watcher reaps the process.
	_ = cmd.Process.Signal(syscall.SIGINT)

	select {
	case <-exited:
		logger.Infof("Recorder", "gpu-screen-recorder exited cleanly")
	case <-time.After(10 * time.Second):
		logger.Warnf("Recorder", "Timed out waiting for moov flush, force killing")
		_ = cmd.Process.Kill()
		<-exited
	}

	s.finalize()

	s.mu.Lock()
	s.stopping = false
	s.cmd = nil
	s.mu.Unlock()
}

// finalize verifies the recorded file exists and notifies the user.
func (s *Service) finalize() {
	s.mu.RLock()
	finalPath := s.activeFile
	saveDir := s.saveDir
	s.mu.RUnlock()

	info, err := os.Stat(finalPath)
	if err != nil || info.Size() == 0 {
		logger.Warnf("Recorder", "No valid recording found at %s (stat err: %v)", finalPath, err)
		return
	}

	logger.Infof("Recorder", "Saved recording to %s", finalPath)
	notifySavedFn(finalPath, saveDir)
}

// Test seam over notifySaved (view/folder toast).
var notifySavedFn = notifySaved

func notifySaved(path, folder string) {
	go func() {
		cmd := exec.Command("notify-send",
			"-a", "ScreenRecorder",
			"-t", "8000",
			"-A", "view=View",
			"-A", "folder=Folder",
			"Recording saved",
			filepath.Base(path),
		)
		out, err := cmd.Output()
		if err != nil {
			return
		}
		switch strings.TrimSpace(string(out)) {
		case "view":
			_ = exec.Command("xdg-open", path).Run()
		case "folder":
			_ = exec.Command("xdg-open", folder).Run()
		}
	}()
}

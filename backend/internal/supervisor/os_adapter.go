package supervisor

import (
	"fmt"
	"os"
	"os/exec"
	"syscall"
	"time"
)

// sysAdapter isolates OS interactions (/proc inspection, process signaling,
// detached process spawning, and filesystem/clock access) so daemon lifecycle
// operations can be deterministically unit tested.
type sysAdapter interface {
	readProcTable() map[int]*procInfo
	isMatusProcess(pid int) bool
	signalProcess(pid int, sig syscall.Signal) error
	getpid() int
	readFile(path string) ([]byte, error)
	writeFile(path string, data []byte, perm os.FileMode) error
	removeFile(path string) error
	statFile(path string) (os.FileInfo, error)
	renameFile(oldpath, newpath string) error
	openLogAppend(path string) (*os.File, error)
	startDetached(exe string, args []string, logPath string) (int, error)
	executable() (string, error)
	getenv(key string) string
	getwd() (string, error)
	userConfigDir() (string, error)
	userHomeDir() (string, error)
	now() time.Time
	sleep(d time.Duration)
}

type osAdapter struct{}

func defaultSysAdapter() sysAdapter {
	return osAdapter{}
}

func (osAdapter) readProcTable() map[int]*procInfo {
	return readProcTableFrom("/proc")
}

func (osAdapter) isMatusProcess(pid int) bool {
	return isMatusProcessFrom("/proc", pid)
}

func (osAdapter) signalProcess(pid int, sig syscall.Signal) error {
	return syscall.Kill(pid, sig)
}

func (osAdapter) getpid() int {
	return os.Getpid()
}

func (osAdapter) readFile(path string) ([]byte, error) {
	return os.ReadFile(path)
}

func (osAdapter) writeFile(path string, data []byte, perm os.FileMode) error {
	return os.WriteFile(path, data, perm)
}

func (osAdapter) removeFile(path string) error {
	return os.Remove(path)
}

func (osAdapter) statFile(path string) (os.FileInfo, error) {
	return os.Stat(path)
}

func (osAdapter) renameFile(oldpath, newpath string) error {
	return os.Rename(oldpath, newpath)
}

func (osAdapter) openLogAppend(path string) (*os.File, error) {
	return os.OpenFile(path, os.O_CREATE|os.O_WRONLY|os.O_APPEND, 0644)
}

func (osAdapter) startDetached(exe string, args []string, logPath string) (int, error) {
	logFile, err := os.OpenFile(logPath, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0644)
	if err != nil {
		return 0, fmt.Errorf("failed to open log file %s: %w", logPath, err)
	}
	defer func() { _ = logFile.Close() }()

	cmd := exec.Command(exe, args...)
	cmd.Env = append(os.Environ(), "MATUS_DETACHED=1")
	cmd.Stdout = logFile
	cmd.Stderr = logFile
	cmd.SysProcAttr = &syscall.SysProcAttr{
		Setsid: true,
	}

	if err := cmd.Start(); err != nil {
		return 0, fmt.Errorf("failed to detach matus daemon: %w", err)
	}
	return cmd.Process.Pid, nil
}

func (osAdapter) executable() (string, error) {
	return os.Executable()
}

func (osAdapter) getenv(key string) string {
	return os.Getenv(key)
}

func (osAdapter) getwd() (string, error) {
	return os.Getwd()
}

func (osAdapter) userConfigDir() (string, error) {
	return os.UserConfigDir()
}

func (osAdapter) userHomeDir() (string, error) {
	return os.UserHomeDir()
}

func (osAdapter) now() time.Time {
	return time.Now()
}

func (osAdapter) sleep(d time.Duration) {
	time.Sleep(d)
}

package supervisor

import (
	"errors"
	"io/fs"
	"os"
	"slices"
	"strings"
	"syscall"
	"testing"
	"time"
)

type signalEvent struct {
	pid int
	sig syscall.Signal
}

type fakeFileInfo struct {
	size int64
}

func (f fakeFileInfo) Name() string       { return "matus.log" }
func (f fakeFileInfo) Size() int64        { return f.size }
func (f fakeFileInfo) Mode() fs.FileMode  { return 0644 }
func (f fakeFileInfo) ModTime() time.Time { return time.Time{} }
func (f fakeFileInfo) IsDir() bool        { return false }
func (f fakeFileInfo) Sys() any           { return nil }

type fakeSysAdapter struct {
	selfPID       int
	table         map[int]*procInfo
	files         map[string][]byte
	removed       []string
	renamed       [][2]string
	signals       []signalEvent
	onSignal      func(pid int, sig syscall.Signal, f *fakeSysAdapter) error
	env           map[string]string
	exe           string
	cwd           string
	configDir     string
	detachedPID   int
	detachedCalls []struct {
		exe     string
		args    []string
		logPath string
	}
	clock time.Time
}

func newFakeSys() *fakeSysAdapter {
	return &fakeSysAdapter{
		selfPID:     9999,
		table:       map[int]*procInfo{},
		files:       map[string][]byte{},
		env:         map[string]string{},
		exe:         "/usr/bin/matus",
		detachedPID: 4242,
		clock:       time.Date(2026, 1, 1, 0, 0, 0, 0, time.UTC),
	}
}

func (f *fakeSysAdapter) readProcTable() map[int]*procInfo {
	out := make(map[int]*procInfo, len(f.table))
	for pid, info := range f.table {
		cp := *info
		cp.argv = append([]string(nil), info.argv...)
		out[pid] = &cp
	}
	return out
}

func (f *fakeSysAdapter) isMatusProcess(pid int) bool {
	info, ok := f.table[pid]
	if !ok {
		return false
	}
	return info.comm == "matus" || info.comm == "main" || (len(info.argv) > 0 && strings.Contains(info.argv[0], "matus"))
}

func (f *fakeSysAdapter) signalProcess(pid int, sig syscall.Signal) error {
	f.signals = append(f.signals, signalEvent{pid: pid, sig: sig})
	if f.onSignal != nil {
		return f.onSignal(pid, sig, f)
	}
	if sig == syscall.Signal(0) {
		if _, ok := f.table[pid]; !ok {
			return syscall.ESRCH
		}
		return nil
	}
	return nil
}

func (f *fakeSysAdapter) getpid() int { return f.selfPID }

func (f *fakeSysAdapter) readFile(path string) ([]byte, error) {
	data, ok := f.files[path]
	if !ok {
		return nil, os.ErrNotExist
	}
	return append([]byte(nil), data...), nil
}

func (f *fakeSysAdapter) writeFile(path string, data []byte, _ os.FileMode) error {
	f.files[path] = append([]byte(nil), data...)
	return nil
}

func (f *fakeSysAdapter) removeFile(path string) error {
	f.removed = append(f.removed, path)
	delete(f.files, path)
	return nil
}

func (f *fakeSysAdapter) statFile(path string) (os.FileInfo, error) {
	data, ok := f.files[path]
	if !ok {
		return nil, os.ErrNotExist
	}
	return fakeFileInfo{size: int64(len(data))}, nil
}

func (f *fakeSysAdapter) renameFile(oldpath, newpath string) error {
	f.renamed = append(f.renamed, [2]string{oldpath, newpath})
	if data, ok := f.files[oldpath]; ok {
		f.files[newpath] = data
		delete(f.files, oldpath)
	}
	return nil
}

func (f *fakeSysAdapter) openLogAppend(_ string) (*os.File, error) {
	return nil, os.ErrNotExist
}

func (f *fakeSysAdapter) startDetached(exe string, args []string, logPath string) (int, error) {
	f.detachedCalls = append(f.detachedCalls, struct {
		exe     string
		args    []string
		logPath string
	}{exe: exe, args: append([]string(nil), args...), logPath: logPath})
	return f.detachedPID, nil
}

func (f *fakeSysAdapter) executable() (string, error) { return f.exe, nil }
func (f *fakeSysAdapter) getenv(key string) string    { return f.env[key] }
func (f *fakeSysAdapter) getwd() (string, error) {
	if f.cwd == "" {
		return "", os.ErrNotExist
	}
	return f.cwd, nil
}
func (f *fakeSysAdapter) userConfigDir() (string, error) {
	if f.configDir == "" {
		return "", os.ErrNotExist
	}
	return f.configDir, nil
}
func (f *fakeSysAdapter) userHomeDir() (string, error) { return "", os.ErrNotExist }
func (f *fakeSysAdapter) now() time.Time               { return f.clock }
func (f *fakeSysAdapter) sleep(d time.Duration)        { f.clock = f.clock.Add(d) }

func newTestManager(sys *fakeSysAdapter) *Manager {
	return &Manager{
		sys:               sys,
		pidPath:           "/cache/matus.pid",
		logPath:           "/cache/matus.log",
		defaultSocketPath: "/run/matus.sock",
		graceTimeout:      300 * time.Millisecond,
		killWaitTimeout:   200 * time.Millisecond,
		pollInterval:      100 * time.Millisecond,
	}
}

func TestManagerStatus(t *testing.T) {
	tests := []struct {
		name       string
		setup      func(*fakeSysAdapter)
		wantRun    bool
		wantPID    int
		wantSocket string
	}{
		{
			name:       "no pidfile",
			setup:      func(_ *fakeSysAdapter) {},
			wantRun:    false,
			wantPID:    0,
			wantSocket: "/run/matus.sock",
		},
		{
			name: "running daemon with custom socket",
			setup: func(sys *fakeSysAdapter) {
				sys.files["/cache/matus.pid"] = []byte("100\n")
				sys.table[100] = &procInfo{comm: "matus", state: "S", ppid: 1, sid: 100, argv: []string{"matus", "run", "-s", "/tmp/custom.sock"}}
			},
			wantRun:    true,
			wantPID:    100,
			wantSocket: "/tmp/custom.sock",
		},
		{
			name: "recycled pid with different comm",
			setup: func(sys *fakeSysAdapter) {
				sys.files["/cache/matus.pid"] = []byte("100\n")
				sys.table[100] = &procInfo{comm: "vim", state: "S", ppid: 1, sid: 100, argv: []string{"vim"}}
			},
			wantRun:    false,
			wantPID:    0,
			wantSocket: "/run/matus.sock",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			sys := newFakeSys()
			tc.setup(sys)
			got := newTestManager(sys).Status()
			if got.Running != tc.wantRun || got.PID != tc.wantPID || got.SocketPath != tc.wantSocket {
				t.Errorf("Status() = %+v; want Running=%v PID=%d Socket=%q", got, tc.wantRun, tc.wantPID, tc.wantSocket)
			}
		})
	}
}

func TestManagerKill(t *testing.T) {
	t.Run("not running with stale pidfile cleans up state", func(t *testing.T) {
		sys := newFakeSys()
		sys.files["/cache/matus.pid"] = []byte("555")
		res, err := newTestManager(sys).Kill(false)
		if err != nil {
			t.Fatalf("Kill() error = %v", err)
		}
		if res.WasRunning || res.StalePID != 555 {
			t.Errorf("Kill() = %+v; want WasRunning=false StalePID=555", res)
		}
		if !slices.Contains(sys.removed, "/cache/matus.pid") || !slices.Contains(sys.removed, "/run/matus.sock") {
			t.Errorf("expected pid and default socket removed, got %v", sys.removed)
		}
	})

	t.Run("graceful SIGTERM stops daemon and descendants and cleans custom socket", func(t *testing.T) {
		sys := newFakeSys()
		sys.files["/cache/matus.pid"] = []byte("100")
		sys.table[100] = &procInfo{comm: "matus", state: "S", ppid: 1, sid: 100, argv: []string{"/usr/bin/matus", "run", "-s", "/tmp/alt.sock"}}
		sys.table[101] = &procInfo{comm: "qs", state: "S", ppid: 100, sid: 100, argv: []string{"qs", "-c", "matushell"}}
		// Detached recorder (session leader) must NOT be touched.
		sys.table[102] = &procInfo{comm: "gpu-screen-rec", state: "S", ppid: 100, sid: 102, argv: []string{"gpu-screen-recorder"}}
		sys.onSignal = func(pid int, sig syscall.Signal, f *fakeSysAdapter) error {
			if pid == 100 && sig == syscall.SIGTERM {
				delete(f.table, 100)
				delete(f.table, 101)
			}
			return nil
		}

		res, err := newTestManager(sys).Kill(false)
		if err != nil {
			t.Fatalf("Kill(false) error = %v", err)
		}
		if !res.WasRunning || !slices.Equal(res.DaemonsStopped, []int{100}) || len(res.KilledSurvivors) != 0 {
			t.Errorf("Kill(false) = %+v; unexpected", res)
		}
		if !slices.Contains(sys.removed, "/tmp/alt.sock") {
			t.Errorf("expected custom socket removed, got %v", sys.removed)
		}
		if _, ok := sys.table[102]; !ok {
			t.Errorf("session leader recorder (102) should have survived")
		}
	})

	t.Run("force kill sends SIGKILL to survivors including skwd-walld pgid", func(t *testing.T) {
		sys := newFakeSys()
		sys.table[200] = &procInfo{comm: "matus", state: "S", ppid: 1, sid: 200, argv: []string{"matus", "run"}}
		sys.table[201] = &procInfo{comm: "skwd-walld", state: "S", ppid: 1, sid: 1, argv: []string{"skwd-walld"}}
		sys.onSignal = func(pid int, sig syscall.Signal, f *fakeSysAdapter) error {
			if sig == syscall.SIGKILL && pid > 0 {
				delete(f.table, pid)
			}
			return nil
		}

		res, err := newTestManager(sys).Kill(true)
		if err != nil {
			t.Fatalf("Kill(true) error = %v", err)
		}
		if !slices.Contains(sys.signals, signalEvent{pid: 200, sig: syscall.SIGKILL}) {
			t.Errorf("expected SIGKILL to 200, signals=%v", sys.signals)
		}
		if !slices.Contains(sys.signals, signalEvent{pid: 201, sig: syscall.SIGKILL}) ||
			!slices.Contains(sys.signals, signalEvent{pid: -201, sig: syscall.SIGKILL}) {
			t.Errorf("expected SIGKILL to skwd-walld 201 and -201, signals=%v", sys.signals)
		}
		if len(res.KilledSurvivors) != 2 {
			t.Errorf("KilledSurvivors = %v; want 2 entries", res.KilledSurvivors)
		}
	})

	t.Run("immortal process returns still running error", func(t *testing.T) {
		sys := newFakeSys()
		sys.table[300] = &procInfo{comm: "matus", state: "S", ppid: 1, sid: 300, argv: []string{"matus", "run"}}

		_, err := newTestManager(sys).Kill(true)
		if err == nil || !strings.Contains(err.Error(), "still running: matus (300)") {
			t.Errorf("Kill(true) error = %v; want 'still running: matus (300)'", err)
		}
	})
}

func TestManagerRunDetachAndAlreadyRunning(t *testing.T) {
	t.Run("rejects start when daemon already running", func(t *testing.T) {
		sys := newFakeSys()
		sys.files["/cache/matus.pid"] = []byte("100")
		sys.table[100] = &procInfo{comm: "matus", state: "S", ppid: 1, sid: 100, argv: []string{"matus", "run"}}

		_, err := newTestManager(sys).Run(RunOptions{Detach: true}, nil)
		if err == nil || !strings.Contains(err.Error(), "already running (PID 100)") {
			t.Errorf("Run() error = %v; want already running error", err)
		}
	})

	t.Run("detach rotates non-empty log and spawns child without -d", func(t *testing.T) {
		sys := newFakeSys()
		sys.files["/cache/matus.log"] = []byte("previous session log\n")

		res, err := newTestManager(sys).Run(RunOptions{
			Detach:  true,
			RawArgs: []string{"-d", "-v", "--", "-p", "/tmp/shell.qml", "-d"},
		}, func(string) (func(), error) {
			return nil, errors.New("startServices should not run in parent during detach")
		})
		if err != nil {
			t.Fatalf("Run() error = %v", err)
		}
		if !res.Detached || res.PID != 4242 || res.LogPath != "/cache/matus.log" {
			t.Errorf("Run() = %+v; unexpected", res)
		}
		if len(sys.renamed) != 1 || sys.renamed[0] != [2]string{"/cache/matus.log", "/cache/matus.log.old"} {
			t.Errorf("expected log rotation, renamed=%v", sys.renamed)
		}
		if len(sys.detachedCalls) != 1 {
			t.Fatalf("expected 1 detached call, got %d", len(sys.detachedCalls))
		}
		wantArgs := []string{"run", "-v", "--", "-p", "/tmp/shell.qml", "-d"}
		if !slices.Equal(sys.detachedCalls[0].args, wantArgs) {
			t.Errorf("detached args = %v; want %v", sys.detachedCalls[0].args, wantArgs)
		}
		if string(sys.files["/cache/matus.pid"]) != "4242" {
			t.Errorf("pidfile = %q; want 4242", string(sys.files["/cache/matus.pid"]))
		}
	})
}

func TestManagerRestartPreservesArgs(t *testing.T) {
	sys := newFakeSys()
	sys.files["/cache/matus.pid"] = []byte("100")
	sys.table[100] = &procInfo{
		comm:  "matus",
		state: "S",
		ppid:  1,
		sid:   100,
		argv:  []string{"/usr/bin/matus", "run", "-v", "--", "-p", "/worktree/quickshell/shell.qml"},
	}
	sys.onSignal = func(pid int, sig syscall.Signal, f *fakeSysAdapter) error {
		if pid == 100 && sig == syscall.SIGTERM {
			delete(f.table, 100)
		}
		return nil
	}

	res, err := newTestManager(sys).Restart(RestartOptions{}, nil)
	if err != nil {
		t.Fatalf("Restart() error = %v", err)
	}
	if res.Kill == nil || !slices.Equal(res.Kill.DaemonsStopped, []int{100}) {
		t.Errorf("Restart().Kill = %+v; want daemon 100 stopped", res.Kill)
	}
	if res.Run == nil || !res.Run.Detached || res.Run.PID != 4242 {
		t.Errorf("Restart().Run = %+v; want detached PID 4242", res.Run)
	}
	if len(sys.detachedCalls) != 1 {
		t.Fatalf("expected 1 detached call, got %d", len(sys.detachedCalls))
	}
	wantArgs := []string{"run", "-v", "--", "-p", "/worktree/quickshell/shell.qml"}
	if !slices.Equal(sys.detachedCalls[0].args, wantArgs) {
		t.Errorf("restarted child args = %v; want %v", sys.detachedCalls[0].args, wantArgs)
	}
}

func TestBuildDetachedAndRestartArgs(t *testing.T) {
	t.Run("buildDetachedRunArgs", func(t *testing.T) {
		tests := []struct {
			in   []string
			want []string
		}{
			{[]string{"-d"}, []string{"run"}},
			{[]string{"-d", "-v", "--", "-p", "/tmp/shell.qml", "-d"}, []string{"run", "-v", "--", "-p", "/tmp/shell.qml", "-d"}},
			{[]string{"--detach", "-s", "/tmp/a.sock"}, []string{"run", "-s", "/tmp/a.sock"}},
			{nil, []string{"run"}},
		}
		for _, tc := range tests {
			if got := buildDetachedRunArgs(tc.in); !slices.Equal(got, tc.want) {
				t.Errorf("buildDetachedRunArgs(%v) = %v; want %v", tc.in, got, tc.want)
			}
		}
	})

	t.Run("extractRunArgs", func(t *testing.T) {
		tests := []struct {
			argv      []string
			wantFlags []string
			wantQs    []string
		}{
			{
				argv:      []string{"/usr/local/bin/matus", "run", "-d", "-v", "--", "-p", "/path/shell.qml"},
				wantFlags: []string{"-v"},
				wantQs:    []string{"-p", "/path/shell.qml"},
			},
			{
				argv:      []string{"matus", "run", "--detach", "--no-qs", "-s", "/tmp/m.sock"},
				wantFlags: []string{"--no-qs", "-s", "/tmp/m.sock"},
				wantQs:    nil,
			},
			{
				argv:      []string{"matus", "kill"},
				wantFlags: nil,
				wantQs:    nil,
			},
		}
		for _, tc := range tests {
			gotFlags, gotQs := extractRunArgs(tc.argv)
			if !slices.Equal(gotFlags, tc.wantFlags) || !slices.Equal(gotQs, tc.wantQs) {
				t.Errorf("extractRunArgs(%v) = (%v, %v); want (%v, %v)", tc.argv, gotFlags, gotQs, tc.wantFlags, tc.wantQs)
			}
		}
	})

	t.Run("buildRestartRunArgs", func(t *testing.T) {
		prev := []string{"matus", "run", "-v", "--", "-p", "/worktree/quickshell/shell.qml"}
		tests := []struct {
			name          string
			explicitFlags []string
			explicitQs    []string
			hasExplicitQs bool
			prevArgv      []string
			want          []string
		}{
			{
				name:     "bare restart preserves previous daemon flags and qs target",
				prevArgv: prev,
				want:     []string{"-d", "-v", "--", "-p", "/worktree/quickshell/shell.qml"},
			},
			{
				name:          "explicit run flags override previous flags while keeping qs target",
				explicitFlags: []string{"-q"},
				prevArgv:      prev,
				want:          []string{"-d", "-q", "--", "-p", "/worktree/quickshell/shell.qml"},
			},
			{
				name:          "explicit qs args override previous qs target",
				explicitQs:    []string{"-c", "matushell"},
				hasExplicitQs: true,
				prevArgv:      prev,
				want:          []string{"-d", "-v", "--", "-c", "matushell"},
			},
			{
				name:     "no previous daemon starts detached with defaults",
				prevArgv: nil,
				want:     []string{"-d"},
			},
		}
		for _, tc := range tests {
			t.Run(tc.name, func(t *testing.T) {
				got := buildRestartRunArgs(tc.explicitFlags, tc.explicitQs, tc.hasExplicitQs, tc.prevArgv)
				if !slices.Equal(got, tc.want) {
					t.Errorf("buildRestartRunArgs() = %v; want %v", got, tc.want)
				}
			})
		}
	})
}

func TestManagerQSTargetArgs(t *testing.T) {
	tests := []struct {
		name  string
		setup func(*fakeSysAdapter)
		want  []string
	}{
		{
			name: "MATUS_SHELL_DIR directory appends shell.qml",
			setup: func(sys *fakeSysAdapter) {
				sys.env["MATUS_SHELL_DIR"] = "/opt/custom-shell"
			},
			want: []string{"-p", "/opt/custom-shell/shell.qml"},
		},
		{
			name: "MATUS_SHELL_DIR explicit qml path kept verbatim",
			setup: func(sys *fakeSysAdapter) {
				sys.env["MATUS_SHELL_DIR"] = "/opt/custom-shell/entry.qml"
			},
			want: []string{"-p", "/opt/custom-shell/entry.qml"},
		},
		{
			name: "running daemon target takes precedence over installed config",
			setup: func(sys *fakeSysAdapter) {
				sys.files["/cache/matus.pid"] = []byte("200\n")
				sys.table[200] = &procInfo{
					comm: "matus", state: "S", ppid: 1, sid: 200,
					argv: []string{"matus", "run", "--", "-p", "/worktree/quickshell/shell.qml"},
				}
				sys.files["/etc/xdg/quickshell/matus/shell.qml"] = []byte("// system")
			},
			want: []string{"-p", "/worktree/quickshell/shell.qml"},
		},
		{
			name: "installed user config takes precedence over local checkout",
			setup: func(sys *fakeSysAdapter) {
				sys.configDir = "/home/user/.config"
				sys.files["/home/user/.config/quickshell/matus/shell.qml"] = []byte("// user")
				sys.cwd = "/repo"
				sys.files["/repo/quickshell/shell.qml"] = []byte("// local")
			},
			want: []string{"-c", "matus"},
		},
		{
			name: "installed system config takes precedence over local checkout",
			setup: func(sys *fakeSysAdapter) {
				sys.files["/etc/xdg/quickshell/matus/shell.qml"] = []byte("// system")
				sys.cwd = "/repo"
				sys.files["/repo/quickshell/shell.qml"] = []byte("// local")
			},
			want: []string{"-c", "matus"},
		},
		{
			name: "user config shadowed by default shell.qml launches by path",
			setup: func(sys *fakeSysAdapter) {
				sys.configDir = "/home/user/.config"
				sys.files["/home/user/.config/quickshell/shell.qml"] = []byte("// default")
				sys.files["/home/user/.config/quickshell/matus/shell.qml"] = []byte("// user")
			},
			want: []string{"-p", "/home/user/.config/quickshell/matus/shell.qml"},
		},
		{
			name: "system config shadowed by default shell.qml launches by path",
			setup: func(sys *fakeSysAdapter) {
				sys.files["/etc/xdg/quickshell/shell.qml"] = []byte("// default")
				sys.files["/etc/xdg/quickshell/matus/shell.qml"] = []byte("// system")
			},
			want: []string{"-p", "/etc/xdg/quickshell/matus/shell.qml"},
		},
		{
			name: "local checkout used when no installed config exists",
			setup: func(sys *fakeSysAdapter) {
				sys.cwd = "/repo"
				sys.files["/repo/quickshell/shell.qml"] = []byte("// local")
			},
			want: []string{"-p", "/repo/quickshell/shell.qml"},
		},
		{
			name:  "fallback to -c matus when nothing exists",
			setup: func(_ *fakeSysAdapter) {},
			want:  []string{"-c", "matus"},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			sys := newFakeSys()
			tc.setup(sys)
			got := newTestManager(sys).QSTargetArgs()
			if !slices.Equal(got, tc.want) {
				t.Errorf("QSTargetArgs() = %v; want %v", got, tc.want)
			}
		})
	}
}

func TestManagerDevShellTargetArgs(t *testing.T) {
	tests := []struct {
		name    string
		setup   func(*fakeSysAdapter)
		want    []string
		wantErr bool
	}{
		{
			name: "MATUS_SHELL_DIR overrides local checkout",
			setup: func(sys *fakeSysAdapter) {
				sys.env["MATUS_SHELL_DIR"] = "/dev/shell"
				sys.cwd = "/repo"
				sys.files["/repo/quickshell/shell.qml"] = []byte("// local")
			},
			want: []string{"-p", "/dev/shell/shell.qml"},
		},
		{
			name: "local checkout shell.qml",
			setup: func(sys *fakeSysAdapter) {
				sys.cwd = "/repo"
				sys.files["/repo/quickshell/shell.qml"] = []byte("// local")
			},
			want: []string{"-p", "/repo/quickshell/shell.qml"},
		},
		{
			name: "missing local checkout returns error",
			setup: func(sys *fakeSysAdapter) {
				sys.cwd = "/empty"
			},
			wantErr: true,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			sys := newFakeSys()
			tc.setup(sys)
			got, err := newTestManager(sys).devShellTargetArgs()
			if (err != nil) != tc.wantErr {
				t.Fatalf("devShellTargetArgs() err = %v; wantErr = %v", err, tc.wantErr)
			}
			if !tc.wantErr && !slices.Equal(got, tc.want) {
				t.Errorf("devShellTargetArgs() = %v; want %v", got, tc.want)
			}
		})
	}
}

func TestManagerRestartDetachesWhenInheritedMatusDetached(t *testing.T) {
	sys := newFakeSys()
	sys.env["MATUS_DETACHED"] = "1"
	sys.table[100] = &procInfo{
		ppid: 1,
		comm: "matus",
		argv: []string{"matus", "run", "-v", "--", "-p", "/custom/shell.qml"},
	}
	sys.files["/cache/matus.pid"] = []byte("100")
	sys.onSignal = func(pid int, sig syscall.Signal, f *fakeSysAdapter) error {
		if sig == syscall.SIGTERM || sig == syscall.SIGKILL {
			delete(f.table, pid)
		}
		return nil
	}

	mgr := newTestManager(sys)
	res, err := mgr.Restart(RestartOptions{Version: "test"}, nil)
	if err != nil {
		t.Fatalf("Restart() error = %v", err)
	}
	if res.Run == nil || !res.Run.Detached {
		t.Fatalf("Restart() Run = %+v; want Detached=true", res.Run)
	}
	if len(sys.detachedCalls) != 1 {
		t.Fatalf("detachedCalls = %d; want 1", len(sys.detachedCalls))
	}
	wantArgs := []string{"run", "-v", "--", "-p", "/custom/shell.qml"}
	if !slices.Equal(sys.detachedCalls[0].args, wantArgs) {
		t.Errorf("detachedCalls[0].args = %v; want %v", sys.detachedCalls[0].args, wantArgs)
	}
}

func TestQSTargetArgsFromDevDaemonChild(t *testing.T) {
	sys := newFakeSys()
	sys.files["/cache/matus.pid"] = []byte("100")
	sys.files["/etc/xdg/quickshell/matus/shell.qml"] = []byte("// packaged")
	sys.table[100] = &procInfo{
		ppid: 1,
		comm: "matus",
		argv: []string{"matus", "run", "--dev"},
	}
	sys.table[101] = &procInfo{
		ppid: 100,
		comm: "qs",
		argv: []string{"qs", "-p", "/repo/quickshell/shell.qml"},
	}

	got := newTestManager(sys).QSTargetArgs()
	want := []string{"-p", "/repo/quickshell/shell.qml"}
	if !slices.Equal(got, want) {
		t.Errorf("QSTargetArgs() = %v; want %v", got, want)
	}
}

func TestManagerRestartPreservesDevChildTargetAcrossCwd(t *testing.T) {
	sys := newFakeSys()
	sys.cwd = "/home/user"
	sys.files["/cache/matus.pid"] = []byte("100")
	sys.table[100] = &procInfo{
		ppid: 1,
		comm: "matus",
		argv: []string{"matus", "run", "-v", "--dev"},
	}
	sys.table[101] = &procInfo{
		ppid: 100,
		comm: "qs",
		argv: []string{"qs", "-p", "/repo/quickshell/shell.qml"},
	}
	sys.onSignal = func(pid int, sig syscall.Signal, f *fakeSysAdapter) error {
		if sig == syscall.SIGTERM || sig == syscall.SIGKILL {
			delete(f.table, 100)
			delete(f.table, 101)
		}
		return nil
	}

	mgr := newTestManager(sys)
	res, err := mgr.Restart(RestartOptions{Version: "test"}, nil)
	if err != nil {
		t.Fatalf("Restart() error = %v", err)
	}
	if res.Run == nil || !res.Run.Detached {
		t.Fatalf("Restart() Run = %+v; want Detached=true", res.Run)
	}
	wantArgs := []string{"run", "-v", "--", "-p", "/repo/quickshell/shell.qml"}
	if !slices.Equal(sys.detachedCalls[0].args, wantArgs) {
		t.Errorf("detachedCalls[0].args = %v; want %v", sys.detachedCalls[0].args, wantArgs)
	}
}

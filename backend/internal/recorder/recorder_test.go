package recorder

import (
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"testing"
	"time"
)

func TestFormatElapsed(t *testing.T) {
	if got := FormatElapsed(5); got != "00:05" {
		t.Errorf("FormatElapsed(5) = %q; want 00:05", got)
	}
	if got := FormatElapsed(65); got != "01:05" {
		t.Errorf("FormatElapsed(65) = %q; want 01:05", got)
	}
	if got := FormatElapsed(3665); got != "01:01:05" {
		t.Errorf("FormatElapsed(3665) = %q; want 01:01:05", got)
	}
}

func TestLoadRecordingConfig(t *testing.T) {
	// Missing file -> defaults
	cfg := LoadRecordingConfig(filepath.Join(t.TempDir(), "nonexistent.json"))
	if cfg.FPS != 60 || cfg.Quality != "very_high" || cfg.Tune != "quality" || cfg.Audio != "default_output" || cfg.Bitrate != 0 {
		t.Fatalf("defaults mismatch: %+v", cfg)
	}

	// Custom config.json
	cfgPath := filepath.Join(t.TempDir(), "config.json")
	raw := `{"services":{"recording":{"fps":120,"quality":"ultra","bitrate":25000,"tune":"performance"}}}`
	if err := os.WriteFile(cfgPath, []byte(raw), 0644); err != nil {
		t.Fatalf("WriteFile: %v", err)
	}
	cfg = LoadRecordingConfig(cfgPath)
	if cfg.FPS != 120 || cfg.Quality != "ultra" || cfg.Bitrate != 25000 || cfg.Tune != "performance" {
		t.Fatalf("parsed config mismatch: %+v", cfg)
	}
}

func TestFindExternal(t *testing.T) {
	makeProc := func(t *testing.T, dir, pid, argv0 string, age time.Duration) {
		t.Helper()
		pidDir := filepath.Join(dir, pid)
		if err := os.MkdirAll(pidDir, 0755); err != nil {
			t.Fatalf("MkdirAll: %v", err)
		}
		if argv0 != "" {
			content := argv0 + "\x00-o\x00" + filepath.Join(dir, pid+".mp4") + "\x00-w\x00screen\x00"
			if err := os.WriteFile(filepath.Join(pidDir, "cmdline"), []byte(content), 0644); err != nil {
				t.Fatalf("WriteFile: %v", err)
			}
		}
		past := time.Now().Add(-age)
		if err := os.Chtimes(pidDir, past, past); err != nil {
			t.Fatalf("Chtimes: %v", err)
		}
	}

	tests := []struct {
		name    string
		mkDir   bool
		procs   []string // pid:argv0 entries, "" argv0 simulates a zombie
		wantPid int
	}{{
		name:  "missing proc dir",
		mkDir: false,
	}, {
		name:  "empty proc dir",
		mkDir: true,
	}, {
		name:  "foreign process only",
		mkDir: true,
		procs: []string{"100:sleep"},
	}, {
		name:  "zombie entry skipped",
		mkDir: true,
		procs: []string{"200:"},
	}, {
		name:    "recorder found among others",
		mkDir:   true,
		procs:   []string{"300:sleep", "400:gpu-screen-recorder", "500:systemd"},
		wantPid: 400,
	}}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			dir := ""
			if tt.mkDir {
				dir = t.TempDir()
				for _, p := range tt.procs {
					pid, argv0, _ := strings.Cut(p, ":")
					makeProc(t, dir, pid, argv0, 30*time.Second)
				}
			}

			pid, started, output := findExternal(dir)
			if pid != tt.wantPid {
				t.Errorf("findExternal() pid = %d; want %d", pid, tt.wantPid)
			}
			if tt.wantPid != 0 {
				age := time.Since(started)
				if age < 28*time.Second || age > 32*time.Second {
					t.Errorf("start time age = %v; want ~30s", age)
				}
				wantOut := filepath.Join(dir, strconv.Itoa(tt.wantPid)+".mp4")
				if output != wantOut {
					t.Errorf("output = %q; want %q", output, wantOut)
				}
			}
		})
	}
}

func TestParseOutput(t *testing.T) {
	base := t.TempDir()
	procEntry := filepath.Join(base, "4242")
	if err := os.MkdirAll(procEntry, 0755); err != nil {
		t.Fatalf("MkdirAll: %v", err)
	}
	if err := os.Symlink(base, filepath.Join(procEntry, "cwd")); err != nil {
		t.Fatalf("Symlink: %v", err)
	}

	tests := []struct {
		name      string
		procEntry string
		cmdline   string
		want      string
	}{{
		name:      "absolute -o",
		procEntry: procEntry,
		cmdline:   "gpu-screen-recorder\x00-o\x00/tmp/a.mp4\x00-w\x00screen",
		want:      "/tmp/a.mp4",
	}, {
		name:      "relative -o resolved via cwd",
		procEntry: procEntry,
		cmdline:   "gpu-screen-recorder\x00-o\x00clip.mp4",
		want:      filepath.Join(base, "clip.mp4"),
	}, {
		name:      "relative -o returns empty when cwd is missing",
		procEntry: filepath.Join(base, "nonexistent"),
		cmdline:   "gpu-screen-recorder\x00-o\x00clip.mp4",
		want:      "",
	}, {
		name:      "replay mode has no -o",
		procEntry: procEntry,
		cmdline:   "gpu-screen-recorder\x00-r\x0030\x00-ro\x00/tmp/replays",
		want:      "",
	}, {
		name:      "-ro does not satisfy -o",
		procEntry: procEntry,
		cmdline:   "gpu-screen-recorder\x00-ro\x00/tmp/replays",
		want:      "",
	}, {
		name:      "empty -o value",
		procEntry: procEntry,
		cmdline:   "gpu-screen-recorder\x00-o\x00",
		want:      "",
	}}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := parseOutput(tt.procEntry, tt.cmdline); got != tt.want {
				t.Errorf("parseOutput() = %q; want %q", got, tt.want)
			}
		})
	}
}

func TestReconcileExternal(t *testing.T) {
	// Manual Service: no scanLoop goroutine, fully deterministic.
	s := &Service{quit: make(chan struct{})}
	dir := t.TempDir()

	makeRecorder := func(t *testing.T, pid string, age time.Duration) {
		pidDir := filepath.Join(dir, pid)
		if err := os.MkdirAll(pidDir, 0755); err != nil {
			t.Fatalf("MkdirAll: %v", err)
		}
		if err := os.WriteFile(filepath.Join(pidDir, "cmdline"), []byte("gpu-screen-recorder\x00-o\x00"+filepath.Join(dir, pid+".mp4")+"\x00"), 0644); err != nil {
			t.Fatalf("WriteFile: %v", err)
		}
		past := time.Now().Add(-age)
		if err := os.Chtimes(pidDir, past, past); err != nil {
			t.Fatalf("Chtimes: %v", err)
		}
	}

	// Idle: no-op.
	s.reconcile(dir)
	if s.recording || s.externalPid != 0 {
		t.Fatal("state changed while idle")
	}

	// External appears: adopted with true elapsed + output.
	makeRecorder(t, "4242", 30*time.Second)
	s.reconcile(dir)
	if d := s.Data(); !d.Recording || s.externalPid != 4242 || s.externalOutput != filepath.Join(dir, "4242.mp4") {
		t.Fatalf("external session not adopted (recording=%v pid=%d output=%q)", d.Recording, s.externalPid, s.externalOutput)
	} else if d.ElapsedSeconds < 28 || d.ElapsedSeconds > 32 {
		t.Errorf("adopted elapsed = %d; want ~30", d.ElapsedSeconds)
	}

	// Own child present: scanner leaves the foreign pid alone.
	s.cmd = &exec.Cmd{}
	s.externalPid = 0
	s.recording = true
	s.reconcile(dir)
	if s.externalPid != 0 || !s.recording {
		t.Fatalf("scan touched state during own recording (pid=%d recording=%v)", s.externalPid, s.recording)
	}

	// Own child gone, external alive: re-adopted.
	s.cmd = nil
	s.recording = false
	s.reconcile(dir)
	if !s.recording || s.externalPid != 4242 {
		t.Fatalf("external session not re-adopted (recording=%v pid=%d)", s.recording, s.externalPid)
	}

	// Paused: elapsed frozen.
	s.paused = true
	s.externalPausedAt = time.Now()
	frozen := s.Data().ElapsedSeconds
	s.reconcile(dir)
	if s.Data().ElapsedSeconds != frozen {
		t.Errorf("elapsed changed while paused: got %d, want %d", s.Data().ElapsedSeconds, frozen)
	}
	s.paused = false
	s.externalPausedAt = time.Time{}

	// External ends: state reset; no file, no notification.
	if err := os.RemoveAll(filepath.Join(dir, "4242")); err != nil {
		t.Fatalf("RemoveAll: %v", err)
	}
	s.reconcile(dir)
	if d := s.Data(); d.Recording || d.ElapsedSeconds != 0 || s.externalPid != 0 || s.externalOutput != "" || s.paused {
		t.Fatalf("state not reset after external end (data=%+v pid=%d output=%q)", d, s.externalPid, s.externalOutput)
	}

	// File exists: save notification fires with the parsed output path.
	var notified string
	notifySavedFn = func(path, folder string) { notified = path }
	t.Cleanup(func() { notifySavedFn = notifySaved })

	makeRecorder(t, "5150", 5*time.Second)
	s.reconcile(dir)
	if err := os.WriteFile(filepath.Join(dir, "5150.mp4"), []byte("x"), 0644); err != nil {
		t.Fatalf("WriteFile: %v", err)
	}
	if err := os.RemoveAll(filepath.Join(dir, "5150")); err != nil {
		t.Fatalf("RemoveAll: %v", err)
	}
	s.reconcile(dir)
	if notified != filepath.Join(dir, "5150.mp4") {
		t.Errorf("save notification = %q; want %q", notified, filepath.Join(dir, "5150.mp4"))
	}

	// Stop() on adopted session: sets stopping, does not re-adopt while pid alive, notifies once exited.
	notified = ""
	makeRecorder(t, "6160", 10*time.Second)
	s.reconcile(dir)
	if !s.Data().Recording || s.externalPid != 6160 {
		t.Fatalf("external 6160 not adopted")
	}
	if err := os.WriteFile(filepath.Join(dir, "6160.mp4"), []byte("x"), 0644); err != nil {
		t.Fatalf("WriteFile: %v", err)
	}

	s.Stop()
	if s.Data().Recording || !s.stopping {
		t.Fatalf("state after Stop() invalid (recording=%v stopping=%v)", s.Data().Recording, s.stopping)
	}

	// While pid still exists in dir, reconcile must not re-adopt
	s.reconcile(dir)
	if s.Data().Recording || !s.stopping {
		t.Fatalf("reconcile re-adopted stopping pid (recording=%v stopping=%v)", s.Data().Recording, s.stopping)
	}

	// Once pid removed, reconcile finalizes and notifies
	if err := os.RemoveAll(filepath.Join(dir, "6160")); err != nil {
		t.Fatalf("RemoveAll: %v", err)
	}
	s.reconcile(dir)
	if s.stopping || s.externalPid != 0 {
		t.Fatalf("stopping state not cleared after exit (stopping=%v pid=%d)", s.stopping, s.externalPid)
	}
	if notified != filepath.Join(dir, "6160.mp4") {
		t.Errorf("save notification on Stop() = %q; want %q", notified, filepath.Join(dir, "6160.mp4"))
	}
}

// TestStartStopLifecycle drives a full record cycle against a fake
// gpu-screen-recorder
func TestStartStopLifecycle(t *testing.T) {
	binDir := t.TempDir()
	script := "#!/bin/sh\n" +
		"while [ $# -gt 0 ]; do\n" +
		"  if [ \"$1\" = \"-o\" ]; then out=\"$2\"; fi\n" +
		"  shift\n" +
		"done\n" +
		"echo staged > \"$out\"\n" +
		"trap 'kill $! 2>/dev/null; echo done > \"$out\"; exit 0' INT\n" +
		"sleep 60 & wait $!\n"
	if err := os.WriteFile(filepath.Join(binDir, "gpu-screen-recorder"), []byte(script), 0755); err != nil {
		t.Fatalf("Failed to write fake gpu-screen-recorder: %v", err)
	}
	t.Setenv("PATH", binDir+string(os.PathListSeparator)+os.Getenv("PATH"))

	// Isolate the /proc scan from any real recorder on the host.
	origProcDir := procDir
	procDir = t.TempDir()
	t.Cleanup(func() { procDir = origProcDir })

	// Mock notifications to prevent subprocess spawns during tests.
	notifySavedFn = func(path, folder string) {}
	t.Cleanup(func() { notifySavedFn = notifySaved })

	tmp := t.TempDir()
	s := New(nil)
	t.Cleanup(func() {
		s.Stop()
		s.Close()
	})
	s.saveDir = filepath.Join(tmp, "saves")

	s.Start(StartRequest{})
	if !s.Data().Recording {
		t.Fatal("Recording flag not set after Start")
	}

	// Wait for the fake recorder to create its output file — signaling SIGINT before
	// the shell installed its trap would kill it with the default disposition.
	deadline := time.Now().Add(5 * time.Second)
	for {
		entries, _ := os.ReadDir(s.saveDir)
		if len(entries) > 0 {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("Fake recorder never created a recording file")
		}
		time.Sleep(10 * time.Millisecond)
	}

	s.Stop()
	if d := s.Data(); d.Recording || s.stopping {
		t.Errorf("Recording/stopping flags not reset after Stop (recording=%v stopping=%v)", d.Recording, s.stopping)
	}

	entries, err := os.ReadDir(s.saveDir)
	if err != nil || len(entries) != 1 {
		t.Fatalf("Expected exactly 1 saved recording, got %d (err: %v)", len(entries), err)
	}
}

func TestClosePreservesRecording(t *testing.T) {
	binDir := t.TempDir()
	script := "#!/bin/sh\nsleep 60 & wait $!\n"
	if err := os.WriteFile(filepath.Join(binDir, "gpu-screen-recorder"), []byte(script), 0755); err != nil {
		t.Fatalf("Failed to write fake gpu-screen-recorder: %v", err)
	}
	t.Setenv("PATH", binDir+string(os.PathListSeparator)+os.Getenv("PATH"))

	origProcDir := procDir
	procDir = t.TempDir()
	t.Cleanup(func() { procDir = origProcDir })

	s := New(nil)
	s.saveDir = filepath.Join(t.TempDir(), "saves")
	s.Start(StartRequest{})
	s.mu.RLock()
	cmd := s.cmd
	exited := s.exited
	s.mu.RUnlock()
	if !s.Data().Recording || cmd == nil || cmd.Process == nil {
		t.Fatal("Recording not started")
	}
	pid := cmd.Process.Pid
	t.Cleanup(func() {
		_ = syscall.Kill(-pid, syscall.SIGKILL)
		_ = syscall.Kill(pid, syscall.SIGKILL)
		if exited != nil {
			<-exited
		}
	})

	// Close() must NOT stop or kill the running gpu-screen-recorder process.
	s.Close()
	if err := syscall.Kill(pid, 0); err != nil {
		t.Fatalf("gpu-screen-recorder (pid %d) died on Close(): %v", pid, err)
	}
}

func TestFindExternalCommFilterAndLiveness(t *testing.T) {
	dir := t.TempDir()
	writeProc := func(pid, comm, cmdline string) {
		p := filepath.Join(dir, pid)
		if err := os.MkdirAll(p, 0755); err != nil {
			t.Fatalf("MkdirAll: %v", err)
		}
		if err := os.WriteFile(filepath.Join(p, "comm"), []byte(comm+"\n"), 0644); err != nil {
			t.Fatalf("WriteFile comm: %v", err)
		}
		if err := os.WriteFile(filepath.Join(p, "cmdline"), []byte(cmdline), 0644); err != nil {
			t.Fatalf("WriteFile cmdline: %v", err)
		}
	}

	writeProc("100", "sleep", "sleep\x0010\x00")
	writeProc("200", "gpu-screen-reco", "gpu-screen-recorder\x00-o\x00/tmp/out.mp4\x00")

	pid, _, out := findExternal(dir)
	if pid != 200 {
		t.Fatalf("findExternal pid = %d; want 200", pid)
	}
	if out != "/tmp/out.mp4" {
		t.Fatalf("findExternal output = %q; want /tmp/out.mp4", out)
	}
	if !isExternalAlive(dir, 200) {
		t.Errorf("isExternalAlive(200) = false; want true")
	}
	if isExternalAlive(dir, 100) {
		t.Errorf("isExternalAlive(100) = true; want false")
	}
	if isExternalAlive(dir, 999) {
		t.Errorf("isExternalAlive(999) = true; want false")
	}
}

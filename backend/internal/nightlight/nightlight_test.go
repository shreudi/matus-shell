package nightlight

import (
	"os"
	"os/exec"
	"path/filepath"
	"testing"
	"time"

	"matus/internal/server"
)

func TestDataFormat(t *testing.T) {
	s := &Service{
		available:   true,
		enabled:     true,
		currentTemp: 4000,
		currentMode: "night",
	}

	data := s.Data()
	if !data.Available || !data.Enabled || data.CurrentTemp != 4000 || data.CurrentMode != "night" {
		t.Errorf("unexpected Data() mismatch: %+v", data)
	}
}

func TestFifthCrashDoesNotDeadlock(t *testing.T) {
	tmpDir := t.TempDir()
	srv := server.New(filepath.Join(tmpDir, "nl.sock"))
	if err := srv.Start(); err != nil {
		t.Fatalf("srv.Start: %v", err)
	}
	defer srv.Close()

	cmd := exec.Command("true")
	svc := &Service{
		srv:         srv,
		available:   true,
		enabled:     true,
		currentTemp: 4500,
		currentMode: "night",
		cmd:         cmd,
		crashCount:  maxCrashRetries - 1,
		quit:        make(chan struct{}),
	}
	defer close(svc.quit)

	done := make(chan struct{})
	go func() {
		svc.handleProcessExit(cmd, time.Now(), exec.ErrNotFound)
		close(done)
	}()

	select {
	case <-done:
	case <-time.After(2 * time.Second):
		t.Fatalf("handleProcessExit deadlocked on %dth crash", maxCrashRetries)
	}

	data := svc.Data()
	if data.Enabled {
		t.Errorf("expected enabled=false after %dth crash, got true", maxCrashRetries)
	}
}

func TestFindPidsByComm(t *testing.T) {
	tests := []struct {
		name      string
		procs     map[string]string
		target    string
		wantCount int
	}{
		{
			name:      "empty proc dir",
			procs:     map[string]string{},
			target:    "hyprsunset",
			wantCount: 0,
		},
		{
			name:      "exact match only",
			procs:     map[string]string{"101": "hyprsunset\n", "102": "hyprsunset-wrap\n", "103": "sleep\n"},
			target:    "hyprsunset",
			wantCount: 1,
		},
	}

	uid := uint32(os.Getuid())
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			dir := t.TempDir()
			for pid, comm := range tt.procs {
				p := filepath.Join(dir, pid)
				if err := os.MkdirAll(p, 0755); err != nil {
					t.Fatalf("MkdirAll: %v", err)
				}
				if err := os.WriteFile(filepath.Join(p, "comm"), []byte(comm), 0644); err != nil {
					t.Fatalf("WriteFile: %v", err)
				}
			}
			got := findPidsByComm(dir, tt.target, uid)
			if len(got) != tt.wantCount {
				t.Errorf("findPidsByComm() len = %d (%v); want %d", len(got), got, tt.wantCount)
			}
		})
	}
}

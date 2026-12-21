package keyboard

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
	"time"

	"matus/internal/server"
)

func TestKeyboardLocksDataFormat(t *testing.T) {
	data := KeyboardLocksData{
		Available: true,
		CapsLock:  true,
		NumLock:   false,
	}

	raw, err := json.Marshal(data)
	if err != nil {
		t.Fatalf("failed to marshal KeyboardLocksData: %v", err)
	}

	var parsed map[string]any
	if err := json.Unmarshal(raw, &parsed); err != nil {
		t.Fatalf("failed to unmarshal JSON: %v", err)
	}

	if parsed["available"] != true {
		t.Errorf("expected available=true, got %v", parsed["available"])
	}
	if parsed["capsLock"] != true {
		t.Errorf("expected capsLock=true, got %v", parsed["capsLock"])
	}
	if parsed["numLock"] != false {
		t.Errorf("expected numLock=false, got %v", parsed["numLock"])
	}
}

func TestKeyboardServiceLifecycle(t *testing.T) {
	tmpDir := t.TempDir()
	sockPath := filepath.Join(tmpDir, "matus_kb_test.sock")

	srv := server.New(sockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("failed to start server: %v", err)
	}
	defer srv.Close()

	svc := New(srv)
	defer svc.Close()

	data := svc.Data()
	_ = data // verify no panic on reading data
}

func TestReadSysfsStateMock(t *testing.T) {
	// Create mock sysfs directories
	tmpDir := t.TempDir()
	capsDir := filepath.Join(tmpDir, "input0::capslock")
	numDir := filepath.Join(tmpDir, "input0::numlock")

	_ = os.MkdirAll(capsDir, 0755)
	_ = os.MkdirAll(numDir, 0755)

	_ = os.WriteFile(filepath.Join(capsDir, "brightness"), []byte("1\n"), 0644)
	_ = os.WriteFile(filepath.Join(numDir, "brightness"), []byte("0\n"), 0644)

	svc := &Service{
		sysfsPath: tmpDir,
	}

	capsOn, numOn, ok := svc.readSysfsState()
	if !ok {
		t.Fatalf("expected readSysfsState to return ok=true")
	}

	if !capsOn {
		t.Errorf("expected capsOn=true, got %v", capsOn)
	}
	if numOn {
		t.Errorf("expected numOn=false, got %v", numOn)
	}
}

func TestClaimToggleDedupesRapidPresses(t *testing.T) {
	svc := &Service{lastToggle: make(map[uint16]time.Time)}

	if !svc.claimToggle(keyCapslock) {
		t.Fatalf("expected first claim to be admitted")
	}
	if svc.claimToggle(keyCapslock) {
		t.Errorf("expected duplicate claim within dedupe window to be rejected")
	}
	if !svc.claimToggle(keyNumlock) {
		t.Errorf("expected claim for a different key to be admitted")
	}

	// Simulate the dedupe window elapsing
	svc.lastToggle[keyCapslock] = time.Now().Add(-toggleDedupeWindow)
	if !svc.claimToggle(keyCapslock) {
		t.Errorf("expected claim after dedupe window to be admitted")
	}
}

func TestProbeCurrentStateAndRefresh(t *testing.T) {
	tmpDir := t.TempDir()
	capsDir := filepath.Join(tmpDir, "input0::capslock")
	numDir := filepath.Join(tmpDir, "input0::numlock")

	_ = os.MkdirAll(capsDir, 0755)
	_ = os.MkdirAll(numDir, 0755)

	_ = os.WriteFile(filepath.Join(capsDir, "brightness"), []byte("1\n"), 0644)
	_ = os.WriteFile(filepath.Join(numDir, "brightness"), []byte("1\n"), 0644)

	svc := &Service{
		sysfsPath: tmpDir,
		devices:   make(map[string]*os.File),
	}

	capsOn, numOn, ok := svc.probeCurrentState()
	if !ok {
		t.Fatalf("expected probeCurrentState to fall back to sysfs and return ok=true")
	}
	if !capsOn {
		t.Errorf("expected capsOn=true, got %v", capsOn)
	}
	if !numOn {
		t.Errorf("expected numOn=true, got %v", numOn)
	}
}

func TestSysfsCacheRefreshOnError(t *testing.T) {
	tmpDir := t.TempDir()
	capsDir1 := filepath.Join(tmpDir, "input0::capslock")
	_ = os.MkdirAll(capsDir1, 0755)
	_ = os.WriteFile(filepath.Join(capsDir1, "brightness"), []byte("1\n"), 0644)

	svc := &Service{sysfsPath: tmpDir}
	caps, _, ok := svc.readSysfsState()
	if !ok || !caps {
		t.Fatalf("initial readSysfsState = (%v, _, %v), want (true, _, true)", caps, ok)
	}

	// Simulate hotplug: remove input0 and add input1 with brightness=0
	_ = os.RemoveAll(capsDir1)
	capsDir2 := filepath.Join(tmpDir, "input1::capslock")
	_ = os.MkdirAll(capsDir2, 0755)
	_ = os.WriteFile(filepath.Join(capsDir2, "brightness"), []byte("0\n"), 0644)

	caps, _, ok = svc.readSysfsState()
	if !ok || caps {
		t.Fatalf("post-hotplug readSysfsState = (%v, _, %v), want (false, _, true)", caps, ok)
	}
}

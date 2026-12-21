package display

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestPercentToRawSmallMaxPanel(t *testing.T) {
	// Regression: panels with a small max_brightness are where percent-based
	// external scaling rounds 1% down to raw 0, which turns the panel off.
	const maxBrightness = 50

	tests := []struct {
		percent int
		wantRaw int
	}{
		{percent: 0, wantRaw: 1},
		{percent: 1, wantRaw: 1},
		{percent: 2, wantRaw: 1},
		{percent: 100, wantRaw: 50},
	}

	for _, tt := range tests {
		raw := PercentToRaw(tt.percent, maxBrightness)
		if raw != tt.wantRaw {
			t.Errorf("PercentToRaw(%d, %d) = %d; want %d", tt.percent, maxBrightness, raw, tt.wantRaw)
		}
	}
}

func TestParseDDCDetectBus(t *testing.T) {
	sample := []byte(`Display 1
   I2C bus:  /dev/i2c-4
   DRM connector: card0-DP-1`)

	bus := ParseDDCDetectBus(sample)
	if bus != "4" {
		t.Errorf("ParseDDCDetectBus() = %q; want \"4\"", bus)
	}
}

func TestParseDDCBrightness(t *testing.T) {
	sample := []byte(`VCP 10 C 75 100`)
	cur, max, ok := ParseDDCBrightness(sample)
	if !ok || cur != 75 || max != 100 {
		t.Errorf("ParseDDCBrightness() = (%d, %d, %v); want (75, 100, true)", cur, max, ok)
	}
}

func TestPercentToRawAndRawToPercent(t *testing.T) {
	maxBrightness := 255

	tests := []struct {
		percent int
		wantRaw int
	}{
		{percent: 1, wantRaw: 3},
		{percent: 0, wantRaw: 3},
		{percent: 100, wantRaw: 255},
		{percent: 120, wantRaw: 255},
		{percent: 50, wantRaw: 128},
	}

	for _, tt := range tests {
		raw := PercentToRaw(tt.percent, maxBrightness)
		if raw != tt.wantRaw {
			t.Errorf("PercentToRaw(%d, %d) = %d; want %d", tt.percent, maxBrightness, raw, tt.wantRaw)
		}
	}

	rawTests := []struct {
		raw         int
		wantPercent int
	}{
		{raw: 0, wantPercent: 1},
		{raw: 128, wantPercent: 50},
		{raw: 255, wantPercent: 100},
		{raw: 300, wantPercent: 100},
	}

	for _, tt := range rawTests {
		pct := RawToPercent(tt.raw, maxBrightness)
		if pct != tt.wantPercent {
			t.Errorf("RawToPercent(%d, %d) = %d; want %d", tt.raw, maxBrightness, pct, tt.wantPercent)
		}
	}

	if raw := PercentToRaw(1, 19200); raw != 192 {
		t.Errorf("PercentToRaw(1, 19200) = %d; want 192", raw)
	}
}

func TestDDCWorkerOnDemandClose(t *testing.T) {
	svc := &Service{
		backend:  "ddcutil",
		ddcQueue: make(chan int, 10),
		quit:     make(chan struct{}),
		stopFd:   -1,
	}
	svc.startDDCWorker()
	svc.ddcQueue <- 50
	svc.Close()
}

func writeFakeProbe(t *testing.T, script string) string {
	t.Helper()
	path := filepath.Join(t.TempDir(), "fakeprobe")
	if err := os.WriteFile(path, []byte(script), 0755); err != nil {
		t.Fatalf("write fake probe: %v", err)
	}
	return path
}

func TestOutputWithTimeoutPassesSmallOutput(t *testing.T) {
	path := writeFakeProbe(t, "#!/bin/sh\nprintf 'hello\\n'\n")
	out, err := outputWithTimeout(5*time.Second, path)
	if err != nil || string(out) != "hello\n" {
		t.Fatalf("got %q, %v; want hello\\n, nil", out, err)
	}
}

func TestOutputWithTimeoutCapsFlood(t *testing.T) {
	path := writeFakeProbe(t, "#!/bin/sh\nhead -c 70000 /dev/zero\n")
	start := time.Now()
	out, err := outputWithTimeout(5*time.Second, path)
	if err == nil || !strings.Contains(err.Error(), "exceeds") {
		t.Fatalf("expected over-cap error, got out=%d bytes err=%v", len(out), err)
	}
	if elapsed := time.Since(start); elapsed > 4*time.Second {
		t.Fatalf("flooding probe took %v; capped buffer must drain the pipe", elapsed)
	}
}

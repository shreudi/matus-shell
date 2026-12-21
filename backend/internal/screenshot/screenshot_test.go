package screenshot

import (
	"bytes"
	"fmt"
	"image"
	"image/png"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestCreateShmBuffer(t *testing.T) {
	buf, err := CreateShmBuffer(100, 100, 400)
	if err != nil {
		t.Fatalf("CreateShmBuffer failed: %v", err)
	}
	defer func() {
		_ = buf.Close()
	}()

	if buf.Width != 100 || buf.Height != 100 || buf.Stride != 400 {
		t.Errorf("Unexpected buffer dimensions: %dx%d (stride %d)", buf.Width, buf.Height, buf.Stride)
	}
	if len(buf.Data()) != 40000 {
		t.Errorf("Unexpected buffer data length: %d, expected 40000", len(buf.Data()))
	}
}

func TestCropAndEncodePNG(t *testing.T) {
	w, h := 100, 80
	stride := w * 4
	buf, err := CreateShmBuffer(w, h, stride)
	if err != nil {
		t.Fatalf("CreateShmBuffer failed: %v", err)
	}
	defer func() {
		_ = buf.Close()
	}()

	// Fill with synthetic ARGB (B=100, G=150, R=200, A=255)
	data := buf.Data()
	for i := 0; i < len(data); i += 4 {
		data[i+0] = 100 // B
		data[i+1] = 150 // G
		data[i+2] = 200 // R
		data[i+3] = 255 // A
	}

	crop := image.Rect(10, 10, 50, 40) // 40x30
	pngBytes, actualW, actualH, err := cropAndEncodePNG(buf, formatARGB8888, false, crop)
	if err != nil {
		t.Fatalf("cropAndEncodePNG failed: %v", err)
	}

	if actualW != 40 || actualH != 30 {
		t.Fatalf("Expected 40x30 crop, got %dx%d", actualW, actualH)
	}

	decoded, err := png.Decode(bytes.NewReader(pngBytes))
	if err != nil {
		t.Fatalf("Failed to decode encoded PNG: %v", err)
	}

	bounds := decoded.Bounds()
	if bounds.Dx() != 40 || bounds.Dy() != 30 {
		t.Errorf("Decoded PNG dimensions mismatch: %dx%d", bounds.Dx(), bounds.Dy())
	}

	r, g, b, a := decoded.At(0, 0).RGBA()
	// RGBA() returns 16-bit alpha-premultiplied values (0-65535)
	if r>>8 != 200 || g>>8 != 150 || b>>8 != 100 || a>>8 != 255 {
		t.Errorf("Decoded pixel color mismatch: R=%d G=%d B=%d A=%d", r>>8, g>>8, b>>8, a>>8)
	}
}

func TestSaveAndCopy(t *testing.T) {
	oldSnipDir := snipDir
	snipDir = t.TempDir()
	t.Cleanup(func() { snipDir = oldSnipDir })

	tmpDir, err := os.MkdirTemp("", "snip-test-*")
	if err != nil {
		t.Fatalf("Failed to create temp dir: %v", err)
	}
	defer func() {
		_ = os.RemoveAll(tmpDir)
	}()

	targetFile := filepath.Join(tmpDir, "sub", "crop.png")
	dummyPNG := []byte("fake-png-content")

	if err := saveAndCopy(dummyPNG, targetFile); err != nil {
		t.Fatalf("saveAndCopy failed: %v", err)
	}

	readBack, err := os.ReadFile(targetFile)
	if err != nil {
		t.Fatalf("Failed to read saved file: %v", err)
	}
	if !bytes.Equal(readBack, dummyPNG) {
		t.Errorf("Saved content does not match")
	}
}

func TestCopyFile(t *testing.T) {
	dir := t.TempDir()
	src := filepath.Join(dir, "crop.png")
	content := []byte("fake-png-content")
	if err := os.WriteFile(src, content, 0644); err != nil {
		t.Fatalf("write src: %v", err)
	}

	tests := []struct {
		name    string
		src     string
		dest    string
		wantErr bool
	}{
		{name: "nested dest", src: src, dest: filepath.Join(dir, "Pictures", "Screenshots", "shot.png")},
		{name: "missing src", src: filepath.Join(dir, "nope.png"), dest: filepath.Join(dir, "out.png"), wantErr: true},
		{name: "empty src", src: "", dest: filepath.Join(dir, "out.png"), wantErr: true},
		{name: "empty dest", src: src, dest: "", wantErr: true},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			err := copyFile(tc.src, tc.dest)
			if tc.wantErr && err == nil {
				t.Fatalf("copyFile(%q, %q) succeeded, want error", tc.src, tc.dest)
			}
			if !tc.wantErr {
				if err != nil {
					t.Fatalf("copyFile failed: %v", err)
				}
				got, err := os.ReadFile(tc.dest)
				if err != nil {
					t.Fatalf("read dest: %v", err)
				}
				if !bytes.Equal(got, content) {
					t.Errorf("dest content %q, want %q", got, content)
				}
			}
		})
	}
}

func TestSnipFinishErrors(t *testing.T) {
	dir := t.TempDir()
	src := filepath.Join(dir, "crop.png")

	// Error paths only: they return before any wl-copy/notify-send exec.
	tests := []struct {
		name string
		req  SnipFinishRequest
	}{
		{name: "invalid mode", req: SnipFinishRequest{Mode: "bogus", SrcPath: src}},
		{name: "save missing dest", req: SnipFinishRequest{Mode: "save", SrcPath: src}},
		{name: "save missing src file", req: SnipFinishRequest{Mode: "save", SrcPath: filepath.Join(dir, "nope.png"), DestPath: filepath.Join(dir, "out.png")}},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if err := (&Service{}).SnipFinish(tc.req); err == nil {
				t.Fatalf("SnipFinish(%+v) succeeded, want error", tc.req)
			}
		})
	}
}

func TestSamplePixel(t *testing.T) {
	w, h := 10, 10
	stride := w * 4
	buf, err := CreateShmBuffer(w, h, stride)
	if err != nil {
		t.Fatalf("CreateShmBuffer failed: %v", err)
	}
	defer func() {
		_ = buf.Close()
	}()

	data := buf.Data()
	// Set pixel at (3, 4) in ARGB (B=0x12, G=0x34, R=0x56, A=0xFF)
	off := 4*stride + 3*4
	data[off+0] = 0x12 // B
	data[off+1] = 0x34 // G
	data[off+2] = 0x56 // R
	data[off+3] = 0xFF // A

	r, g, b, err := samplePixel(buf, formatARGB8888, false, 3, 4)
	if err != nil {
		t.Fatalf("samplePixel failed: %v", err)
	}

	if r != 0x56 || g != 0x34 || b != 0x12 {
		t.Errorf("samplePixel ARGB mismatch: got R=0x%02x G=0x%02x B=0x%02x, want R=0x56 G=0x34 B=0x12", r, g, b)
	}

	// Test ABGR format
	r2, g2, b2, err := samplePixel(buf, formatABGR8888, false, 3, 4)
	if err != nil {
		t.Fatalf("samplePixel ABGR failed: %v", err)
	}
	if r2 != 0x12 || g2 != 0x34 || b2 != 0x56 {
		t.Errorf("samplePixel ABGR mismatch: got R=0x%02x G=0x%02x B=0x%02x, want R=0x12 G=0x34 B=0x56", r2, g2, b2)
	}

	// Test clamping with out-of-bounds coords
	_, _, _, err = samplePixel(buf, formatARGB8888, false, 999, 999)
	if err != nil {
		t.Errorf("samplePixel clamping failed: %v", err)
	}

	// Test invalid/zero buffer dimensions
	zeroBuf := &ShmBuffer{Width: 0, Height: 0, Stride: 0}
	if _, _, _, err := samplePixel(zeroBuf, formatARGB8888, false, 0, 0); err == nil {
		t.Errorf("Expected error for zero buffer dimensions, got nil")
	}
}

func TestHoldConsume(t *testing.T) {
	s := &Service{holds: make(map[string]*heldFrame)}

	buf, err := CreateShmBuffer(8, 8, 32)
	if err != nil {
		t.Fatalf("CreateShmBuffer failed: %v", err)
	}
	defer func() { _ = buf.Close() }()

	s.storeHold("DP-1", &heldFrame{buf: buf, format: formatARGB8888, armedAt: time.Now()})

	h := s.takeHold("DP-1")
	if h == nil {
		t.Fatal("takeHold returned nil for a live hold")
	}
	if h.buf != buf {
		t.Error("takeHold returned wrong buffer")
	}
	if _, ok := s.holds["DP-1"]; ok {
		t.Error("hold not removed after consume")
	}
	if s.takeHold("DP-1") != nil {
		t.Error("second takeHold should return nil (consumed)")
	}
	if s.takeHold("unknown") != nil {
		t.Error("takeHold for unknown monitor should return nil")
	}
}

func TestHoldTTL(t *testing.T) {
	s := &Service{holds: make(map[string]*heldFrame)}

	buf, err := CreateShmBuffer(8, 8, 32)
	if err != nil {
		t.Fatalf("CreateShmBuffer failed: %v", err)
	}
	defer func() { _ = buf.Close() }()

	s.storeHold("DP-1", &heldFrame{buf: buf, format: formatARGB8888, armedAt: time.Now().Add(-2 * holdTTL)})

	if s.takeHold("DP-1") != nil {
		t.Error("stale hold should not be returned")
	}
	if len(s.holds) != 0 {
		t.Errorf("stale hold should be deleted, %d remain", len(s.holds))
	}
}

func TestPurgeExpiredHolds(t *testing.T) {
	s := &Service{holds: make(map[string]*heldFrame)}

	stale, err := CreateShmBuffer(8, 8, 32)
	if err != nil {
		t.Fatalf("CreateShmBuffer failed: %v", err)
	}
	fresh, err := CreateShmBuffer(8, 8, 32)
	if err != nil {
		t.Fatalf("CreateShmBuffer failed: %v", err)
	}
	defer func() { _ = fresh.Close() }()

	s.holds["DP-1"] = &heldFrame{buf: stale, format: formatARGB8888, armedAt: time.Now().Add(-2 * holdTTL)}
	s.holds["DP-2"] = &heldFrame{buf: fresh, format: formatARGB8888, armedAt: time.Now()}

	s.purgeExpiredHolds()

	if _, ok := s.holds["DP-1"]; ok {
		t.Error("stale hold should be purged")
	}
	if _, ok := s.holds["DP-2"]; !ok {
		t.Error("fresh hold should survive the purge")
	}
}

func TestSnipDisarmReleasesAll(t *testing.T) {
	s := &Service{holds: make(map[string]*heldFrame)}

	bufs := make([]*ShmBuffer, 2)
	for i := range bufs {
		buf, err := CreateShmBuffer(8, 8, 32)
		if err != nil {
			t.Fatalf("CreateShmBuffer failed: %v", err)
		}
		bufs[i] = buf
		s.storeHold(fmt.Sprintf("DP-%d", i+1), &heldFrame{buf: buf, format: formatARGB8888, armedAt: time.Now()})
	}
	defer func() {
		for _, b := range bufs {
			_ = b.Close()
		}
	}()

	s.SnipDisarm()
	if len(s.holds) != 0 {
		t.Errorf("SnipDisarm left %d hold(s)", len(s.holds))
	}
}

func TestStoreHoldReplacesPrevious(t *testing.T) {
	s := &Service{holds: make(map[string]*heldFrame)}

	first, err := CreateShmBuffer(8, 8, 32)
	if err != nil {
		t.Fatalf("CreateShmBuffer failed: %v", err)
	}
	second, err := CreateShmBuffer(16, 16, 64)
	if err != nil {
		t.Fatalf("CreateShmBuffer failed: %v", err)
	}
	defer func() { _ = second.Close() }()

	s.storeHold("DP-1", &heldFrame{buf: first, format: formatARGB8888, armedAt: time.Now()})
	s.storeHold("DP-1", &heldFrame{buf: second, format: formatARGB8888, armedAt: time.Now()})

	h := s.takeHold("DP-1")
	if h == nil || h.buf != second {
		t.Error("storeHold should replace the previous hold")
	}
	_ = first.Close()
}

func TestParseSlurpGeometry(t *testing.T) {
	tests := []struct {
		name    string
		raw     string
		want    [4]int
		wantErr bool
	}{
		{name: "valid", raw: "120,45 800x600\n", want: [4]int{120, 45, 800, 600}},
		{name: "empty", raw: "", wantErr: true},
		{name: "bad format", raw: "120,45", wantErr: true},
		{name: "zero size", raw: "10,10 0x100", wantErr: true},
		{name: "negative size", raw: "10,10 100x-5", wantErr: true},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			x, y, w, h, err := ParseSlurpGeometry(tt.raw)
			if (err != nil) != tt.wantErr {
				t.Fatalf("ParseSlurpGeometry(%q) err=%v wantErr=%v", tt.raw, err, tt.wantErr)
			}
			if !tt.wantErr && [4]int{x, y, w, h} != tt.want {
				t.Errorf("got (%d,%d,%d,%d) want %v", x, y, w, h, tt.want)
			}
		})
	}
}

func TestMapGlobalRegion(t *testing.T) {
	monitors := []MonitorGeometry{
		{Name: "DP-1", X: 0, Y: 0, Width: 2560, Height: 1440, Scale: 1.0, Focused: false},
		{Name: "HDMI-A-1", X: 2560, Y: 0, Width: 3840, Height: 2160, Scale: 1.5, Focused: true},
	}

	// Single monitor at scale 1.0
	mon, lx, ly, lw, lh, err := MapGlobalRegion(100, 200, 300, 400, monitors)
	if err != nil {
		t.Fatalf("MapGlobalRegion DP-1: %v", err)
	}
	if mon != "DP-1" || lx != 100 || ly != 200 || lw != 300 || lh != 400 {
		t.Errorf("DP-1 got (%s, %d, %d, %d, %d)", mon, lx, ly, lw, lh)
	}

	// Second monitor at scale 1.5 (logical 2560x1440 starting at x=2560)
	mon, lx, ly, lw, lh, err = MapGlobalRegion(2660, 100, 200, 100, monitors)
	if err != nil {
		t.Fatalf("MapGlobalRegion HDMI-A-1: %v", err)
	}
	if mon != "HDMI-A-1" || lx != 150 || ly != 150 || lw != 300 || lh != 150 {
		t.Errorf("HDMI-A-1 got (%s, %d, %d, %d, %d)", mon, lx, ly, lw, lh)
	}

	// Focused monitor helper
	if got := FocusedMonitorName(monitors); got != "HDMI-A-1" {
		t.Errorf("FocusedMonitorName = %q; want HDMI-A-1", got)
	}
}

func TestEnsureSwappyConfig(t *testing.T) {
	t.Setenv("HOME", t.TempDir())
	t.Setenv("XDG_CONFIG_HOME", "")

	cfgPath := filepath.Join(t.TempDir(), "swappy", "config")
	if err := EnsureSwappyConfig(cfgPath); err != nil {
		t.Fatalf("EnsureSwappyConfig failed: %v", err)
	}
	raw, err := os.ReadFile(cfgPath)
	if err != nil {
		t.Fatalf("ReadFile failed: %v", err)
	}
	if !strings.Contains(string(raw), "save_dir=") || !strings.Contains(string(raw), "auto_save=false") {
		t.Errorf("unexpected swappy config content:\n%s", string(raw))
	}

	// Must not overwrite existing config
	custom := "[Default]\nline_size=99\n"
	if err := os.WriteFile(cfgPath, []byte(custom), 0644); err != nil {
		t.Fatalf("WriteFile failed: %v", err)
	}
	if err := EnsureSwappyConfig(cfgPath); err != nil {
		t.Fatalf("EnsureSwappyConfig existing failed: %v", err)
	}
	got, _ := os.ReadFile(cfgPath)
	if string(got) != custom {
		t.Errorf("EnsureSwappyConfig overwrote existing config: got %q", string(got))
	}
}

func BenchmarkCropAndEncodePNG(b *testing.B) {
	w, h := 1920, 1080
	buf, err := CreateShmBuffer(w, h, w*4)
	if err != nil {
		b.Fatalf("CreateShmBuffer failed: %v", err)
	}
	defer func() {
		_ = buf.Close()
	}()

	data := buf.Data()
	for i := 0; i < len(data); i += 4 {
		data[i+0] = 64
		data[i+1] = 128
		data[i+2] = 192
		data[i+3] = 255
	}

	crop := image.Rect(100, 100, 900, 700) // 800x600
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		if _, _, _, err := cropAndEncodePNG(buf, formatXRGB8888, false, crop); err != nil {
			b.Fatalf("cropAndEncodePNG failed: %v", err)
		}
	}
}

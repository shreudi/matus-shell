package clipboard

import (
	"os"
	"path/filepath"
	"strings"
	"syscall"
	"testing"
	"time"
)

func TestParseCliphistList(t *testing.T) {
	raw := []byte("1\tHello World\n2\t%%binary:1920x1080:image/png\n3\t[[ binary data 1.2 MB png 800x600 ]]\n4\tAnother text entry\n")
	entries := ParseCliphistList(raw)

	if len(entries) != 4 {
		t.Fatalf("Expected 4 entries, got %d", len(entries))
	}

	if entries[0].ID != 1 || entries[0].Content != "Hello World" || entries[0].IsImage {
		t.Errorf("Unexpected entry 0: %+v", entries[0])
	}

	if entries[1].ID != 2 || !entries[1].IsImage || entries[1].ImageType != "image/png" || entries[1].Dimensions != "1920x1080" {
		t.Errorf("Unexpected entry 1: %+v", entries[1])
	}

	if entries[2].ID != 3 || !entries[2].IsImage || entries[2].ImageType != "image/png" || entries[2].Dimensions != "800x600" {
		t.Errorf("Unexpected entry 2: %+v", entries[2])
	}

	if entries[3].ID != 4 || entries[3].Content != "Another text entry" || entries[3].IsImage {
		t.Errorf("Unexpected entry 3: %+v", entries[3])
	}
}

func TestFindLineForID(t *testing.T) {
	raw := []byte("10\tFirst line\n20\tSecond line\n30\tThird line\n")
	line := FindLineForID(raw, 20)
	if string(line) != "20\tSecond line" {
		t.Errorf("Expected '20\\tSecond line', got '%s'", string(line))
	}

	notFound := FindLineForID(raw, 99)
	if notFound != nil {
		t.Errorf("Expected nil for ID 99, got '%s'", string(notFound))
	}
}

func TestParseCliphistListOverCap(t *testing.T) {
	line := "1\t" + strings.Repeat("x", 1024) + "\n"
	raw := strings.Repeat(line, (maxCliphistListBytes/1024)+2)
	if _, err := parseCliphistList(strings.NewReader(raw)); err == nil || !strings.Contains(err.Error(), "exceeds") {
		t.Fatalf("expected over-cap error, got %v", err)
	}
}

func TestExtForMime(t *testing.T) {
	tests := []struct {
		mime     string
		expected string
	}{
		{"image/png", "png"},
		{"image/jpeg", "jpg"},
		{"image/jpg", "jpg"},
		{"image/webp", "webp"},
		{"image/gif", "gif"},
		{"", "png"},
	}

	for _, tt := range tests {
		res := ExtForMime(tt.mime)
		if res != tt.expected {
			t.Errorf("ExtForMime(%q) = %q, expected %q", tt.mime, res, tt.expected)
		}
	}
}

func TestScanDecodedImages(t *testing.T) {
	tmpDir := t.TempDir()
	_ = os.WriteFile(filepath.Join(tmpDir, "123.png"), []byte("data"), 0644)
	_ = os.WriteFile(filepath.Join(tmpDir, "456.jpg"), []byte("data"), 0644)
	_ = os.WriteFile(filepath.Join(tmpDir, "invalid.txt"), []byte("data"), 0644)

	res := scanDecodedImages(tmpDir)
	if len(res) != 2 {
		t.Fatalf("Expected 2 decoded images, got %d", len(res))
	}
	if res[123] != "png" || res[456] != "jpg" {
		t.Errorf("Unexpected scanned images map: %+v", res)
	}
}

func TestPruneOldClips(t *testing.T) {
	tmpDir := t.TempDir()

	// Create 15 fake clip files with distinct modification timestamps
	now := time.Now()
	for i := 0; i < 15; i++ {
		filePath := filepath.Join(tmpDir, "clip_"+string(rune('a'+i))+".png")
		if err := os.WriteFile(filePath, []byte("dummy"), 0644); err != nil {
			t.Fatalf("Failed to write test file: %v", err)
		}
		// Stagger mod times
		modTime := now.Add(time.Duration(i) * time.Second)
		_ = os.Chtimes(filePath, modTime, modTime)
	}

	PruneOldClips(tmpDir, 10)

	entries, err := os.ReadDir(tmpDir)
	if err != nil {
		t.Fatalf("Failed to read test dir: %v", err)
	}

	if len(entries) != 10 {
		t.Errorf("Expected 10 files after pruning, got %d", len(entries))
	}
}

func writeFakeBinary(t *testing.T, dir, name, script string) {
	t.Helper()
	path := filepath.Join(dir, name)
	if err := os.WriteFile(path, []byte(script), 0755); err != nil {
		t.Fatalf("write fake %s: %v", name, err)
	}
}

// Over-cap decode must fail fast with the cap error, not stall until the
// 15s context kills a producer blocked on the stdout pipe.
func TestDecodeImageOverCapRejectsPromptly(t *testing.T) {
	runtimeDir := t.TempDir()
	t.Setenv("XDG_RUNTIME_DIR", runtimeDir)
	fakeDir := t.TempDir()
	writeFakeBinary(t, fakeDir, "cliphist", "#!/bin/sh\nhead -c 104857600 /dev/zero\n")
	t.Setenv("PATH", fakeDir+string(os.PathListSeparator)+os.Getenv("PATH"))

	start := time.Now()
	_, _, err := DecodeImage(424242, "image/png")
	if err == nil || !strings.Contains(err.Error(), "image exceeds") {
		t.Fatalf("expected over-cap error, got %v", err)
	}
	if elapsed := time.Since(start); elapsed > 10*time.Second {
		t.Fatalf("over-cap decode took %v, want prompt rejection", elapsed)
	}
	entries, readErr := os.ReadDir(getClipImageDir())
	if readErr != nil {
		t.Fatalf("read clip image dir: %v", readErr)
	}
	if len(entries) != 0 {
		t.Fatalf("expected no dest/tmp file left behind, got %v", entries)
	}
}

// Empty image output must still reap wl-paste (Wait must not be
// short-circuited by copyErr/n==0), or a zombie is leaked per start.
func TestSeedInitialHashReapsEmptyImageProcess(t *testing.T) {
	t.Setenv("XDG_RUNTIME_DIR", t.TempDir())
	fakeDir := t.TempDir()
	writeFakeBinary(t, fakeDir, "wl-paste", "#!/bin/sh\nif [ \"$1\" = \"-l\" ]; then echo image/png; fi\n")
	t.Setenv("PATH", fakeDir+string(os.PathListSeparator)+os.Getenv("PATH"))

	(&Service{}).seedInitialHash()

	var ws syscall.WaitStatus
	pid, _ := syscall.Wait4(-1, &ws, syscall.WNOHANG, nil)
	if pid > 0 {
		t.Fatalf("leaked zombie child pid %d", pid)
	}
}

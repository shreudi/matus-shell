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

	if entries[2].ID != 3 || !entries[2].IsImage || entries[2].ImageType != "image/png" || entries[2].Dimensions != "800x600" || entries[2].SizeBytes != "1.2 MB" {
		t.Errorf("Unexpected entry 2: %+v", entries[2])
	}

	if entries[3].ID != 4 || entries[3].Content != "Another text entry" || entries[3].IsImage {
		t.Errorf("Unexpected entry 3: %+v", entries[3])
	}
}

func TestParseCliphistBinaryMetadataTable(t *testing.T) {
	tests := []struct {
		name      string
		line      string
		wantImage bool
		wantType  string
		wantDims  string
		wantSize  string
	}{
		{
			name:      "cliphist MiB png",
			line:      "11\t[[ binary data 1 MiB png 1920x1080 ]]",
			wantImage: true,
			wantType:  "image/png",
			wantDims:  "1920x1080",
			wantSize:  "1 MiB",
		},
		{
			name:      "cliphist KiB jpeg",
			line:      "12\t[[ binary data 105 KiB jpeg 800x600 ]]",
			wantImage: true,
			wantType:  "image/jpeg",
			wantDims:  "800x600",
			wantSize:  "105 KiB",
		},
		{
			name:      "cliphist decimal MB webp",
			line:      "13\t[[ binary data 1.2 MB webp 640x480 ]]",
			wantImage: true,
			wantType:  "image/webp",
			wantDims:  "640x480",
			wantSize:  "1.2 MB",
		},
		{
			name:      "cliphist bytes gif",
			line:      "14\t[[ binary data 512 B gif 16x16 ]]",
			wantImage: true,
			wantType:  "image/gif",
			wantDims:  "16x16",
			wantSize:  "512 B",
		},
		{
			name:      "legacy binary prefix",
			line:      "15\t%%binary:2560x1440:image/webp",
			wantImage: true,
			wantType:  "image/webp",
			wantDims:  "2560x1440",
			wantSize:  "",
		},
		{
			name:      "plain text",
			line:      "16\tjust text",
			wantImage: false,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			entry, ok := parseCliphistLine([]byte(tt.line))
			if !ok {
				t.Fatalf("expected ok=true for %q", tt.line)
			}
			if entry.IsImage != tt.wantImage || entry.ImageType != tt.wantType || entry.Dimensions != tt.wantDims || entry.SizeBytes != tt.wantSize {
				t.Fatalf("got %+v, want isImage=%v type=%q dims=%q size=%q",
					entry, tt.wantImage, tt.wantType, tt.wantDims, tt.wantSize)
			}
		})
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

func TestStatePersistenceRoundTripAndPerms(t *testing.T) {
	stateHome := t.TempDir()
	t.Setenv("XDG_STATE_HOME", stateHome)

	s := &Service{
		times: map[int]EntryMeta{
			42: {Timestamp: 1700000000, AppID: "firefox"},
		},
		pins: []PinnedEntry{
			{
				PinID:     "pin_42_1",
				FromID:    42,
				Content:   "pinned hello",
				Timestamp: 1700000000,
				AppID:     "firefox",
			},
		},
	}

	if err := s.saveState(); err != nil {
		t.Fatalf("saveState failed: %v", err)
	}

	dirInfo, err := os.Stat(filepath.Dir(getStateFile()))
	if err != nil {
		t.Fatalf("stat state dir: %v", err)
	}
	if perm := dirInfo.Mode().Perm(); perm != 0700 {
		t.Errorf("state dir perm = %o, want 0700", perm)
	}

	fileInfo, err := os.Stat(getStateFile())
	if err != nil {
		t.Fatalf("stat state file: %v", err)
	}
	if perm := fileInfo.Mode().Perm(); perm != 0600 {
		t.Errorf("state file perm = %o, want 0600", perm)
	}

	entries, err := os.ReadDir(filepath.Dir(getStateFile()))
	if err != nil {
		t.Fatalf("readdir state dir: %v", err)
	}
	for _, e := range entries {
		if strings.Contains(e.Name(), ".tmp") {
			t.Errorf("leftover temp file in state dir: %s", e.Name())
		}
	}

	s2 := &Service{}
	s2.loadState()
	if got := s2.times[42]; got.Timestamp != 1700000000 || got.AppID != "firefox" {
		t.Errorf("loaded times[42] = %+v, want {Timestamp:1700000000 AppID:firefox}", got)
	}
	if len(s2.pins) != 1 || s2.pins[0].PinID != "pin_42_1" || s2.pins[0].Content != "pinned hello" {
		t.Errorf("loaded pins = %+v", s2.pins)
	}
}

func TestPinUnpinAndWipePreservesPins(t *testing.T) {
	t.Setenv("XDG_RUNTIME_DIR", t.TempDir())
	t.Setenv("XDG_STATE_HOME", t.TempDir())
	fakeDir := t.TempDir()

	writeFakeBinary(t, fakeDir, "cliphist", `#!/bin/sh
case "$1" in
  list)
    printf '10\tfirst text\n20\t[[ binary data 105 KiB png 800x600 ]]\n'
    ;;
  decode)
    if [ "$2" = "10" ]; then
      printf 'full first text payload'
    elif [ "$2" = "20" ]; then
      printf 'PNGDATA'
    fi
    ;;
  wipe)
    exit 0
    ;;
esac
`)
	t.Setenv("PATH", fakeDir+string(os.PathListSeparator)+os.Getenv("PATH"))

	s := &Service{
		times: map[int]EntryMeta{
			10: {Timestamp: 1000, AppID: "kitty"},
			20: {Timestamp: 2000, AppID: "gimp"},
		},
		pins:       []PinnedEntry{},
		lastSeenID: 20,
	}

	// Pin text entry 10
	pins, err := s.PinEntry(10)
	if err != nil {
		t.Fatalf("PinEntry(10): %v", err)
	}
	if len(pins) != 1 || pins[0].FromID != 10 || pins[0].AppID != "kitty" || pins[0].Timestamp != 1000 || pins[0].ImagePath != "" {
		t.Fatalf("unexpected text pin: %+v", pins)
	}
	textPinID := pins[0].PinID

	// Pin image entry 20 (should prepend)
	pins, err = s.PinEntry(20)
	if err != nil {
		t.Fatalf("PinEntry(20): %v", err)
	}
	if len(pins) != 2 || pins[0].FromID != 20 || !pins[0].IsImage || pins[0].SizeBytes != "105 KiB" || pins[0].Dimensions != "800x600" || pins[0].ImagePath == "" {
		t.Fatalf("unexpected image pin: %+v", pins)
	}
	imgPinPath := pins[0].ImagePath
	if _, err := os.Stat(imgPinPath); err != nil {
		t.Fatalf("expected pin image file %s to exist: %v", imgPinPath, err)
	}

	// Add cached image in runtime cliphist-image/ to verify Wipe removes it
	_ = os.MkdirAll(getClipImageDir(), 0700)
	cachedImg := filepath.Join(getClipImageDir(), "20.png")
	_ = os.WriteFile(cachedImg, []byte("cached"), 0644)

	if err := s.Wipe(); err != nil {
		t.Fatalf("Wipe: %v", err)
	}
	if len(s.times) != 0 || s.lastSeenID != 0 {
		t.Errorf("expected times cleared and lastSeenID=0 after wipe, got times=%v lastSeenID=%d", s.times, s.lastSeenID)
	}
	if _, err := os.Stat(cachedImg); !os.IsNotExist(err) {
		t.Errorf("expected cliphist-image cache cleared after wipe")
	}
	if len(s.pins) != 2 {
		t.Fatalf("expected 2 pins preserved after wipe, got %d", len(s.pins))
	}
	if _, err := os.Stat(imgPinPath); err != nil {
		t.Errorf("expected pin file %s preserved after wipe: %v", imgPinPath, err)
	}

	// Unpin text entry
	pins, err = s.UnpinEntry(textPinID)
	if err != nil {
		t.Fatalf("UnpinEntry(%s): %v", textPinID, err)
	}
	if len(pins) != 1 || pins[0].FromID != 20 {
		t.Fatalf("unexpected pins after unpin: %+v", pins)
	}
	if _, err := os.Stat(filepath.Join(getPinDir(), textPinID+".txt")); !os.IsNotExist(err) {
		t.Errorf("expected unpinned text file removed")
	}
}

func TestTruncateUTF8AndDecodeText(t *testing.T) {
	t.Setenv("XDG_STATE_HOME", t.TempDir())
	t.Setenv("XDG_RUNTIME_DIR", t.TempDir())

	tests := []struct {
		name      string
		input     string
		limit     int
		wantTrunc bool
		wantLen   int
	}{
		{
			name:      "under limit",
			input:     "hello",
			limit:     10,
			wantTrunc: false,
			wantLen:   5,
		},
		{
			name:      "exact limit",
			input:     strings.Repeat("a", maxDecodedTextBytes),
			limit:     maxDecodedTextBytes,
			wantTrunc: false,
			wantLen:   maxDecodedTextBytes,
		},
		{
			name:      "over limit ascii",
			input:     strings.Repeat("b", maxDecodedTextBytes+500),
			limit:     maxDecodedTextBytes,
			wantTrunc: true,
			wantLen:   maxDecodedTextBytes,
		},
		{
			name:      "over limit multibyte boundary",
			input:     strings.Repeat("a", maxDecodedTextBytes-1) + "é" + "z",
			limit:     maxDecodedTextBytes,
			wantTrunc: true,
			wantLen:   maxDecodedTextBytes - 1,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, trunc := truncateUTF8([]byte(tt.input), tt.limit)
			if trunc != tt.wantTrunc || len(got) != tt.wantLen {
				t.Fatalf("got len=%d trunc=%v, want len=%d trunc=%v", len(got), trunc, tt.wantLen, tt.wantTrunc)
			}
		})
	}

	// Verify DecodeText reads pin file and truncates at maxDecodedTextBytes
	_ = os.MkdirAll(getPinDir(), 0700)
	longPinID := "pin_long_1"
	longData := strings.Repeat("x", maxDecodedTextBytes+250)
	if err := os.WriteFile(filepath.Join(getPinDir(), longPinID+".txt"), []byte(longData), 0600); err != nil {
		t.Fatalf("write pin file: %v", err)
	}
	s := &Service{
		pins: []PinnedEntry{{PinID: longPinID, FromID: 99, Content: "preview"}},
	}
	resp, err := s.DecodeText(0, longPinID)
	if err != nil {
		t.Fatalf("DecodeText pin: %v", err)
	}
	if !resp.Truncated || len(resp.Text) != maxDecodedTextBytes || resp.PinID != longPinID {
		t.Fatalf("unexpected DecodeText response: len=%d truncated=%v pinId=%s", len(resp.Text), resp.Truncated, resp.PinID)
	}
}

func TestGetHistoryEnrichesAndPrunesTimes(t *testing.T) {
	t.Setenv("XDG_RUNTIME_DIR", t.TempDir())
	t.Setenv("XDG_STATE_HOME", t.TempDir())
	fakeDir := t.TempDir()
	writeFakeBinary(t, fakeDir, "cliphist", "#!/bin/sh\nprintf '5\\thello\\n'\n")
	t.Setenv("PATH", fakeDir+string(os.PathListSeparator)+os.Getenv("PATH"))

	s := &Service{
		times: map[int]EntryMeta{
			5:   {Timestamp: 123456, AppID: "code"},
			999: {Timestamp: 111111, AppID: "old-app"},
		},
		pins: []PinnedEntry{},
	}

	resp, err := s.GetHistory()
	if err != nil {
		t.Fatalf("GetHistory: %v", err)
	}
	if len(resp.Entries) != 1 || resp.Entries[0].Timestamp != 123456 || resp.Entries[0].AppID != "code" {
		t.Fatalf("unexpected entries: %+v", resp.Entries)
	}
	if _, exists := s.times[999]; exists {
		t.Errorf("expected stale time entry 999 to be pruned")
	}
}

func TestRecordLatestClipOwnCopyPreservesAppIDAndUpdatesPinFromID(t *testing.T) {
	t.Setenv("XDG_RUNTIME_DIR", t.TempDir())
	t.Setenv("XDG_STATE_HOME", t.TempDir())
	fakeDir := t.TempDir()
	writeFakeBinary(t, fakeDir, "cliphist", "#!/bin/sh\nprintf '42\\tX\\n'\n")
	writeFakeBinary(t, fakeDir, "hyprctl", "#!/bin/sh\necho '{\"class\":\"should-not-use\"}'\n")
	t.Setenv("PATH", fakeDir+string(os.PathListSeparator)+os.Getenv("PATH"))

	s := &Service{
		times:      map[int]EntryMeta{},
		pins:       []PinnedEntry{{PinID: "pin_1", FromID: 10, AppID: "firefox"}},
		lastSeenID: 10,
	}
	s.markOwnCopy("firefox", "pin_1")
	s.recordLatestClip()

	if got := s.times[42]; got.AppID != "firefox" || got.Timestamp == 0 {
		t.Fatalf("expected own-copy appId=firefox and non-zero timestamp, got %+v", got)
	}
	if s.pins[0].FromID != 42 {
		t.Fatalf("expected pin FromID updated to 42, got %d", s.pins[0].FromID)
	}
}

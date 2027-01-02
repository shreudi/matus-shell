package notifications

import (
	"image"
	"image/color"
	"image/png"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"

	"github.com/godbus/dbus/v5"
)

func TestImageCacheHintDeduplicationAndDownscale(t *testing.T) {
	dir := t.TempDir()
	cache := NewImageCache(dir)

	// 256x128 RGBA image (should downscale to 128x64 preserving aspect ratio).
	w, h := 256, 128
	data := make([]byte, w*h*4)
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			idx := (y*w + x) * 4
			data[idx+0] = uint8(x % 256)
			data[idx+1] = uint8(y % 256)
			data[idx+2] = 180
			data[idx+3] = 255
		}
	}

	hint := &ImageDataHint{
		Width:         int32(w),
		Height:        int32(h),
		Rowstride:     int32(w * 4),
		HasAlpha:      true,
		BitsPerSample: 8,
		Channels:      4,
		Data:          data,
	}

	url1, err := cache.CacheHintImage(hint)
	if err != nil {
		t.Fatalf("CacheHintImage failed: %v", err)
	}
	if !strings.HasPrefix(url1, "file://") {
		t.Fatalf("expected file:// URL, got %q", url1)
	}

	// Identical pixels must deduplicate to the exact same SHA-256 file.
	url2, err := cache.CacheHintImage(hint)
	if err != nil {
		t.Fatalf("second CacheHintImage failed: %v", err)
	}
	if url1 != url2 {
		t.Fatalf("expected identical deduplicated path, got %q vs %q", url1, url2)
	}

	// Verify decoded PNG dimensions are 128x64.
	f, err := os.Open(strings.TrimPrefix(url1, "file://"))
	if err != nil {
		t.Fatalf("open cached png: %v", err)
	}
	defer f.Close()
	cfg, err := png.DecodeConfig(f)
	if err != nil {
		t.Fatalf("decode png config: %v", err)
	}
	if cfg.Width != 128 || cfg.Height != 64 {
		t.Fatalf("expected 128x64 downscaled PNG, got %dx%d", cfg.Width, cfg.Height)
	}
}

func TestImageCacheNeverUpscalesAndCachesLocalFile(t *testing.T) {
	dir := t.TempDir()
	cache := NewImageCache(dir)

	srcPath := filepath.Join(t.TempDir(), "small.png")
	small := image.NewNRGBA(image.Rect(0, 0, 48, 32))
	for y := 0; y < 32; y++ {
		for x := 0; x < 48; x++ {
			small.Set(x, y, color.NRGBA{R: 10, G: 200, B: 100, A: 255})
		}
	}
	f, err := os.Create(srcPath)
	if err != nil {
		t.Fatalf("create temp png: %v", err)
	}
	if err := png.Encode(f, small); err != nil {
		t.Fatalf("encode temp png: %v", err)
	}
	_ = f.Close()

	cachedURL, err := cache.CacheFileImage("file://" + srcPath)
	if err != nil {
		t.Fatalf("CacheFileImage failed: %v", err)
	}

	// Deleting the original temp file must not affect the cached copy.
	_ = os.Remove(srcPath)

	cf, err := os.Open(strings.TrimPrefix(cachedURL, "file://"))
	if err != nil {
		t.Fatalf("open cached file: %v", err)
	}
	defer cf.Close()
	cfg, err := png.DecodeConfig(cf)
	if err != nil {
		t.Fatalf("decode cached config: %v", err)
	}
	if cfg.Width != 48 || cfg.Height != 32 {
		t.Fatalf("expected 48x32 (no upscale), got %dx%d", cfg.Width, cfg.Height)
	}
}

func TestImageCacheSweepOrphans(t *testing.T) {
	dir := t.TempDir()
	cache := NewImageCache(dir)

	keepFile := filepath.Join(dir, "keep.png")
	orphanFile := filepath.Join(dir, "orphan.png")
	_ = os.WriteFile(keepFile, []byte("x"), 0o644)
	_ = os.WriteFile(orphanFile, []byte("y"), 0o644)

	removed := cache.SweepOrphans(map[string]struct{}{"keep.png": {}})
	if removed != 1 {
		t.Fatalf("expected 1 orphan removed, got %d", removed)
	}
	if _, err := os.Stat(keepFile); err != nil {
		t.Fatalf("keepFile should still exist: %v", err)
	}
	if _, err := os.Stat(orphanFile); !os.IsNotExist(err) {
		t.Fatalf("orphanFile should be removed")
	}
}

func TestStoreCapsEvictLowestUrgencyThenOldest(t *testing.T) {
	path := filepath.Join(t.TempDir(), "history.json")
	store := NewStore(path, 2, 3)
	defer store.Close()

	// Add 3 entries for Discord with different urgencies and timestamps.
	store.Add(HistoryEntry{NotifID: "d1", AppName: "Discord", Urgency: UrgencyCritical, Timestamp: 100})
	store.Add(HistoryEntry{NotifID: "d2", AppName: "Discord", Urgency: UrgencyLow, Timestamp: 200})
	evicted := store.Add(HistoryEntry{NotifID: "d3", AppName: "Discord", Urgency: UrgencyNormal, Timestamp: 300})
	if !evicted {
		t.Fatalf("expected per-group eviction when adding 3rd Discord entry")
	}

	got := store.List()
	if len(got) != 2 {
		t.Fatalf("expected 2 entries after per-group cap, got %d", len(got))
	}
	for _, e := range got {
		if e.NotifID == "d2" {
			t.Fatalf("expected lowest urgency entry d2 to be evicted, still present")
		}
	}

	// Add 2 entries from another app to hit maxTotal=3.
	store.Add(HistoryEntry{NotifID: "s1", AppName: "Slack", Urgency: UrgencyNormal, Timestamp: 400})
	evicted = store.Add(HistoryEntry{NotifID: "s2", AppName: "Slack", Urgency: UrgencyNormal, Timestamp: 500})
	if !evicted {
		t.Fatalf("expected total-cap eviction when exceeding maxTotal=3")
	}

	got = store.List()
	if len(got) != 3 {
		t.Fatalf("expected 3 entries after total cap, got %d", len(got))
	}
	// Among remaining Normal entries (d3 ts=300, s1 ts=400, s2 ts=500) + Critical (d1 ts=100),
	// d3 (Normal, oldest) must be evicted while Critical d1 survives.
	hasCritical := false
	for _, e := range got {
		if e.NotifID == "d1" {
			hasCritical = true
		}
		if e.NotifID == "d3" {
			t.Fatalf("expected oldest normal entry d3 to be evicted")
		}
	}
	if !hasCritical {
		t.Fatalf("expected critical entry d1 to survive total-cap eviction")
	}

	// Flush and reload from disk to verify persistence.
	store.Flush()
	reloaded := NewStore(path, 2, 3)
	defer reloaded.Close()
	if len(reloaded.List()) != 3 {
		t.Fatalf("expected 3 reloaded entries, got %d", len(reloaded.List()))
	}
}

func TestServiceNotifyReplaceDismissAndActions(t *testing.T) {
	tmp := t.TempDir()
	svc := newWithPaths(nil, filepath.Join(tmp, "images"), filepath.Join(tmp, "history.json"), false)
	defer svc.Close()

	hints := map[string]dbus.Variant{
		"urgency":       dbus.MakeVariant(byte(UrgencyCritical)),
		"desktop-entry": dbus.MakeVariant("discord"),
		"resident":      dbus.MakeVariant(true),
	}

	id1 := svc.handleNotify("Discord", 0, "discord", "Alice", "Hello", []string{"reply", "Reply", "open", "Open"}, hints, 5000)
	if id1 == 0 {
		t.Fatalf("expected non-zero notification id")
	}

	// Replace id1.
	id2 := svc.handleNotify("Discord", id1, "discord", "Alice", "Updated", []string{"reply", "Reply"}, hints, 5000)
	if id2 != id1 {
		t.Fatalf("expected replaces_id %d to be preserved, got %d", id1, id2)
	}

	svc.mu.Lock()
	activeLen := len(svc.active)
	body := svc.active[0].Body
	actionsLen := len(svc.active[0].Actions)
	svc.mu.Unlock()

	if activeLen != 1 || body != "Updated" || actionsLen != 1 {
		t.Fatalf("unexpected active state: len=%d body=%q actions=%d", activeLen, body, actionsLen)
	}

	// Resident notification stays active after InvokeAction.
	svc.InvokeAction(id1, "reply")
	svc.mu.Lock()
	stillActive := len(svc.active)
	svc.mu.Unlock()
	if stillActive != 1 {
		t.Fatalf("expected resident notification to remain active after InvokeAction")
	}

	svc.Dismiss(id1)
	svc.mu.Lock()
	afterDismiss := len(svc.active)
	svc.mu.Unlock()
	if afterDismiss != 0 {
		t.Fatalf("expected 0 active notifications after Dismiss, got %d", afterDismiss)
	}
}

func TestParseActionsTable(t *testing.T) {
	tests := []struct {
		name string
		raw  []string
		want []Action
	}{
		{name: "empty", raw: nil, want: []Action{}},
		{name: "single element ignored", raw: []string{"only"}, want: []Action{}},
		{
			name: "even pairs",
			raw:  []string{"reply", "Reply", "open", "Open"},
			want: []Action{{Key: "reply", Text: "Reply"}, {Key: "open", Text: "Open"}},
		},
		{
			name: "trailing orphan dropped",
			raw:  []string{"default", "Open", "orphan"},
			want: []Action{{Key: "default", Text: "Open"}},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := parseActions(tc.raw)
			if !reflect.DeepEqual(got, tc.want) {
				t.Fatalf("parseActions(%v) = %v, want %v", tc.raw, got, tc.want)
			}
		})
	}
}

func TestHintUrgencyTable(t *testing.T) {
	tests := []struct {
		name  string
		hints map[string]dbus.Variant
		want  int
	}{
		{name: "missing defaults normal", hints: nil, want: UrgencyNormal},
		{name: "byte low", hints: map[string]dbus.Variant{"urgency": dbus.MakeVariant(byte(0))}, want: UrgencyLow},
		{name: "int32 critical", hints: map[string]dbus.Variant{"urgency": dbus.MakeVariant(int32(2))}, want: UrgencyCritical},
		{name: "out of range falls back normal", hints: map[string]dbus.Variant{"urgency": dbus.MakeVariant(int32(99))}, want: UrgencyNormal},
		{name: "wrong type falls back normal", hints: map[string]dbus.Variant{"urgency": dbus.MakeVariant("high")}, want: UrgencyNormal},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := hintUrgency(tc.hints); got != tc.want {
				t.Fatalf("hintUrgency() = %d, want %d", got, tc.want)
			}
		})
	}
}

func TestHintBoolTable(t *testing.T) {
	tests := []struct {
		name  string
		hints map[string]dbus.Variant
		want  bool
	}{
		{name: "missing", hints: nil, want: false},
		{name: "bool true", hints: map[string]dbus.Variant{"resident": dbus.MakeVariant(true)}, want: true},
		{name: "uint8 nonzero", hints: map[string]dbus.Variant{"resident": dbus.MakeVariant(uint8(1))}, want: true},
		{name: "int32 zero", hints: map[string]dbus.Variant{"resident": dbus.MakeVariant(int32(0))}, want: false},
		{name: "wrong type", hints: map[string]dbus.Variant{"resident": dbus.MakeVariant("true")}, want: false},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := hintBool(tc.hints, "resident"); got != tc.want {
				t.Fatalf("hintBool() = %v, want %v", got, tc.want)
			}
		})
	}
}

func TestDecodeImageDataVariantTable(t *testing.T) {
	valid := []any{int32(1), int32(1), int32(4), true, int32(8), int32(4), []byte{1, 2, 3, 4}}
	tests := []struct {
		name string
		raw  any
		want bool
	}{
		{name: "nil", raw: nil, want: false},
		{name: "too few fields", raw: valid[:6], want: false},
		{name: "bad pixel slice type", raw: []any{int32(1), int32(1), int32(4), true, int32(8), int32(4), "pixels"}, want: false},
		{name: "valid 7-tuple", raw: valid, want: true},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := decodeImageDataVariant(tc.raw) != nil
			if got != tc.want {
				t.Fatalf("decodeImageDataVariant() non-nil = %v, want %v", got, tc.want)
			}
		})
	}
}

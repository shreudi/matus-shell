package skwd

import (
	"net"
	"os"
	"path/filepath"
	"testing"
	"time"

	"matus/internal/server"
)

func TestWallpaperEngineClassification(t *testing.T) {
	tests := []struct {
		path     string
		isWE     bool
		expected string
		weID     string
	}{
		{"we:12345678", true, "we", "12345678"},
		{"file://we:87654321", true, "we", "87654321"},
		{"/home/marv/.steam/steam/steamapps/workshop/content/431960/1250971693", true, "we", "1250971693"},
		{"file:///home/marv/.steam/steam/steamapps/workshop/content/431960/1250971693/", true, "we", "1250971693"},
		{"/home/marv/.steam/steam/steamapps/workshop/content/431960/1250971693/project.json", true, "we", "1250971693"},
		{"/home/marv/Pictures/Wallpapers/pink.mp4", false, "video", ""},
		{"/home/marv/Pictures/Wallpapers/still.jpg", false, "static", ""},
		{"/home/marv/Pictures/wallpaper_431960.png", false, "static", ""},
		{"/home/marv/Videos/431960_clip.mp4", false, "video", ""},
		{"we:notanumber", false, "static", ""},
		{"we:../traversal", false, "static", ""},
		{"", false, "static", ""},
	}

	for _, tt := range tests {
		t.Run(tt.path, func(t *testing.T) {
			gotWE := IsWallpaperEngine(tt.path)
			if gotWE != tt.isWE {
				t.Errorf("IsWallpaperEngine(%q) = %v, want %v", tt.path, gotWE, tt.isWE)
			}
			gotType := wallpaperType(tt.path)
			if gotType != tt.expected {
				t.Errorf("wallpaperType(%q) = %q, want %q", tt.path, gotType, tt.expected)
			}
			gotID := ExtractWeID(tt.path)
			if gotID != tt.weID {
				t.Errorf("ExtractWeID(%q) = %q, want %q", tt.path, gotID, tt.weID)
			}
		})
	}
}

func TestScanWEItems(t *testing.T) {
	tempDir := t.TempDir()

	// Item 1: scene
	item1 := filepath.Join(tempDir, "1001")
	_ = os.MkdirAll(item1, 0755)
	_ = os.WriteFile(filepath.Join(item1, "project.json"), []byte(`{
		"title": "Neon Sunset",
		"type": "scene",
		"file": "scene.json",
		"preview": "preview.gif"
	}`), 0644)
	_ = os.WriteFile(filepath.Join(item1, "preview.gif"), []byte("GIF89a"), 0644)

	// Item 2: video
	item2 := filepath.Join(tempDir, "1002")
	_ = os.MkdirAll(item2, 0755)
	_ = os.WriteFile(filepath.Join(item2, "project.json"), []byte(`{
		"title": "Anime Rain",
		"type": "video",
		"file": "rain.mp4",
		"preview": "preview.jpg"
	}`), 0644)
	_ = os.WriteFile(filepath.Join(item2, "preview.jpg"), []byte("jpeg"), 0644)
	_ = os.WriteFile(filepath.Join(item2, "rain.mp4"), []byte("mp4data"), 0644)

	// Item 3: traversal attempt in preview and file
	item3 := filepath.Join(tempDir, "1003")
	_ = os.MkdirAll(item3, 0755)
	_ = os.WriteFile(filepath.Join(item3, "project.json"), []byte(`{
		"title": "Malicious Traversal",
		"type": "video",
		"file": "../../danger.mp4",
		"preview": "../../outside.jpg"
	}`), 0644)

	// Item 4: Non-numeric directory (must be ignored)
	item4 := filepath.Join(tempDir, "backup_non_numeric")
	_ = os.MkdirAll(item4, 0755)
	_ = os.WriteFile(filepath.Join(item4, "project.json"), []byte(`{
		"title": "Backup Non Numeric",
		"type": "scene"
	}`), 0644)

	items := ScanWEItems(tempDir)
	if len(items) != 3 {
		t.Fatalf("ScanWEItems returned %d items; want 3", len(items))
	}

	// Should be sorted by title: "Anime Rain" first, then "Malicious Traversal", then "Neon Sunset"
	if items[0].ID != "1002" || items[0].Title != "Anime Rain" || items[0].Type != "video" {
		t.Errorf("Unexpected item 0: %+v", items[0])
	}
	if items[0].VideoFile != filepath.Join(item2, "rain.mp4") {
		t.Errorf("Unexpected VideoFile for item 0: %q", items[0].VideoFile)
	}

	// Item 1: Malicious Traversal (traversal paths neutralized)
	if items[1].ID != "1003" || items[1].Title != "Malicious Traversal" {
		t.Errorf("Unexpected item 1: %+v", items[1])
	}
	if items[1].Preview != "" {
		t.Errorf("expected empty Preview for traversal path, got %q", items[1].Preview)
	}
	if items[1].VideoFile != "" {
		t.Errorf("expected empty VideoFile for traversal path, got %q", items[1].VideoFile)
	}

	// Item 2: Neon Sunset
	if items[2].ID != "1001" || items[2].Title != "Neon Sunset" || items[2].Type != "scene" {
		t.Errorf("Unexpected item 2: %+v", items[2])
	}
	if items[2].Preview != filepath.Join(item1, "preview.gif") {
		t.Errorf("Unexpected Preview for item 2: %q", items[2].Preview)
	}
}

func TestResolveWorkshopDir(t *testing.T) {
	tmpDir := t.TempDir()

	// 1. External drive with SteamLibrary/steamapps/workshop/content/431960
	extDrive := filepath.Join(tmpDir, "mnt", "external", "SteamLibrary")
	weDir := filepath.Join(extDrive, "steamapps", "workshop", "content", "431960")
	if err := os.MkdirAll(weDir, 0755); err != nil {
		t.Fatalf("failed to create test dir: %v", err)
	}

	// Test passing exact directory
	resolved, ok := ResolveWorkshopDir(weDir)
	if !ok || resolved != weDir {
		t.Errorf("ResolveWorkshopDir(%q) = (%q, %v); want (%q, true)", weDir, resolved, ok, weDir)
	}

	// Test passing with trailing slash
	resolved, ok = ResolveWorkshopDir(weDir + "/")
	if !ok || resolved != weDir {
		t.Errorf("ResolveWorkshopDir(%q) = (%q, %v); want (%q, true)", weDir+"/", resolved, ok, weDir)
	}

	// Test passing library root (auto-resolve)
	resolved, ok = ResolveWorkshopDir(extDrive)
	if !ok || resolved != weDir {
		t.Errorf("ResolveWorkshopDir(%q) = (%q, %v); want (%q, true)", extDrive, resolved, ok, weDir)
	}

	// Test passing sub-folder inside 431960
	subItem := filepath.Join(weDir, "12345")
	_ = os.MkdirAll(subItem, 0755)
	resolved, ok = ResolveWorkshopDir(subItem)
	if !ok || resolved != weDir {
		t.Errorf("ResolveWorkshopDir(%q) = (%q, %v); want (%q, true)", subItem, resolved, ok, weDir)
	}

	// Test invalid directory without 431960
	invalidDir := filepath.Join(tmpDir, "Pictures")
	_ = os.MkdirAll(invalidDir, 0755)
	resolved, ok = ResolveWorkshopDir(invalidDir)
	if ok || resolved != "" {
		t.Errorf("ResolveWorkshopDir(%q) = (%q, %v); want ('', false)", invalidDir, resolved, ok)
	}

	// Test non-existent path
	resolved, ok = ResolveWorkshopDir("/non/existent/path")
	if ok || resolved != "" {
		t.Errorf("ResolveWorkshopDir for non-existent path returned (%q, %v); want ('', false)", resolved, ok)
	}
}

func TestHandleApplyWEForwardsWeID(t *testing.T) {
	tmpDir := t.TempDir()
	t.Setenv("XDG_CONFIG_HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("HOME", tmpDir)
	t.Setenv("PATH", tmpDir)

	mockWallSock := filepath.Join(tmpDir, "mock_we_wall.sock")
	t.Setenv("SKWD_WALL_V2_SOCK", mockWallSock)

	calls, stopMock := startMockWalld(t, mockWallSock)
	defer stopMock()

	daemonSockPath := filepath.Join(tmpDir, "we_daemon.sock")
	srv := server.New(daemonSockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("failed to start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := New(srv)
	defer svc.Close()

	if !svc.waitConnected(1 * time.Second) {
		t.Fatalf("service failed to connect to mock walld")
	}

	clientConn, err := net.Dial("unix", daemonSockPath)
	if err != nil {
		t.Fatalf("failed to connect to daemon socket: %v", err)
	}
	defer func() { _ = clientConn.Close() }()

	applyPayload := []byte(`{"action":"skwd_apply","path":"/home/marv/.steam/steam/steamapps/workshop/content/431960/1250971693"}` + "\n")
	if _, err := clientConn.Write(applyPayload); err != nil {
		t.Fatalf("failed to write apply request: %v", err)
	}

	select {
	case call := <-calls:
		if call.Method != "wall.apply" {
			t.Fatalf("expected call wall.apply, got %s", call.Method)
		}
		if call.Params["type"] != "we" {
			t.Errorf("expected type 'we', got %v", call.Params["type"])
		}
		if call.Params["we_id"] != "1250971693" {
			t.Errorf("expected we_id '1250971693', got %v", call.Params["we_id"])
		}
	case <-time.After(2 * time.Second):
		t.Fatalf("timed out waiting for wall.apply on walld mock")
	}
}

func TestSafeItemJoinSymlinkEscape(t *testing.T) {
	tmpDir := t.TempDir()

	baseDir := filepath.Join(tmpDir, "workshop_item")
	_ = os.MkdirAll(baseDir, 0755)

	outsideDir := filepath.Join(tmpDir, "outside")
	_ = os.MkdirAll(outsideDir, 0755)
	outsideFile := filepath.Join(outsideDir, "secret.png")
	_ = os.WriteFile(outsideFile, []byte("png"), 0644)

	// Create symlink pointing outside
	symlink := filepath.Join(baseDir, "symlink_dir")
	if err := os.Symlink(outsideDir, symlink); err != nil {
		t.Skip("symlinks not supported on this filesystem")
	}

	// Traversal via symlink must be blocked
	got := SafeItemJoin(baseDir, "symlink_dir/secret.png")
	if got != "" {
		t.Errorf("SafeItemJoin permitted symlink escape: got %q, want empty", got)
	}

	// Normal valid file inside baseDir must be accepted
	validFile := filepath.Join(baseDir, "preview.png")
	_ = os.WriteFile(validFile, []byte("png"), 0644)
	got = SafeItemJoin(baseDir, "preview.png")
	evalValid, _ := filepath.EvalSymlinks(validFile)
	if got != evalValid {
		t.Errorf("SafeItemJoin valid file failed: got %q, want %q", got, evalValid)
	}
}

func TestWEProjectType(t *testing.T) {
	dir := t.TempDir()
	if got := WEProjectType(dir); got != "" {
		t.Errorf("WEProjectType(missing project.json) = %q, want empty", got)
	}

	write := func(content string) {
		t.Helper()
		if err := os.WriteFile(filepath.Join(dir, "project.json"), []byte(content), 0600); err != nil {
			t.Fatalf("failed to write project.json: %v", err)
		}
	}

	write(`{"title":"Demo","type":"scene","file":"scene.pkg"}`)
	if got := WEProjectType(dir); got != "scene" {
		t.Errorf("WEProjectType = %q, want scene", got)
	}

	write(`{"type":"Video"}`)
	if got := WEProjectType(dir); got != "video" {
		t.Errorf("WEProjectType = %q, want video (case-insensitive)", got)
	}

	write(`{"type":"web"}`)
	if got := WEProjectType(dir); got != "" {
		t.Errorf("WEProjectType = %q, want empty for unsupported type", got)
	}

	write(`{broken`)
	if got := WEProjectType(dir); got != "" {
		t.Errorf("WEProjectType = %q, want empty for malformed JSON", got)
	}
}

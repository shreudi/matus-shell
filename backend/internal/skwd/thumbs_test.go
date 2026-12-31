package skwd

import (
	"bufio"
	"encoding/json"
	"net"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"matus/internal/server"
)

func TestThumbName(t *testing.T) {
	cases := []struct {
		rel  string
		want string
	}{
		{"aurorah.jpg", "aurorah"},
		{"sub/dir/clip.mp4", "sub--dir--clip"},
		{"wallhaven-1qgk7w_3840x2160.png", "wallhaven-1qgk7w_3840x2160"},
		{"noext", "noext"},
	}
	for _, c := range cases {
		if got := ThumbName(c.rel); got != c.want {
			t.Errorf("ThumbName(%q) = %q, want %q", c.rel, got, c.want)
		}
	}
}

func TestResolveThumbPathsWE(t *testing.T) {
	thumb, thumbSM, kind := ResolveThumbPaths("we:2909676033")
	if kind != wallKindWE || !strings.HasSuffix(thumb, "we-thumbs/2909676033.webp") {
		t.Errorf("WE thumb = %q kind %q", thumb, kind)
	}
	if !strings.HasSuffix(thumbSM, "thumbs-sm/we--2909676033.webp") {
		t.Errorf("WE thumbSM = %q", thumbSM)
	}
}

func TestThumbKindGIFAsStatic(t *testing.T) {
	// GIFs scan as images upstream, never video-thumbs.
	if got := thumbKind("/home/marv/Pictures/Wallpapers/pixel-koi-pond_800.gif"); got != wallKindStatic {
		t.Errorf("thumbKind gif = %q, want static", got)
	}
	if got := thumbKind("/home/marv/Pictures/Wallpapers/clip.mp4"); got != wallKindVideo {
		t.Errorf("thumbKind mp4 = %q, want video", got)
	}
}

func TestSourceThumbNameMatchesRustDefaultHasher(t *testing.T) {
	// Reference outputs from rustc std::hash::DefaultHasher::new() + str::hash + finish().
	tests := []struct {
		in   string
		want string
	}{
		{"", "source-30406ea523c53def"},
		{"a", "source-719b50b9a4f0e9f3"},
		{"/extra/walls/aurora.png", "source-b7a27f987ee457bb"},
		{"/extra/walls/sub/clip.mp4", "source-61b410ce2bb28597"},
		{"/mnt/media/Wallpapers/wallhaven-1qgk7w_3840x2160.jpg", "source-237be71bf3b1579a"},
		{"/home/marv/Wallpapers/日本語.png", "source-60ea0dbaf6679ed7"},
	}
	for _, tc := range tests {
		if got := sourceThumbName(tc.in); got != tc.want {
			t.Errorf("sourceThumbName(%q) = %q, want %q", tc.in, got, tc.want)
		}
	}
}

func TestResolveThumbPaths(t *testing.T) {
	tmpHome := t.TempDir()
	primaryDir := filepath.Join(tmpHome, "Pictures", "Wallpapers")
	extraDir := filepath.Join(tmpHome, "ExtraWalls")
	cacheDir := t.TempDir()
	configDir := t.TempDir()

	t.Setenv("HOME", tmpHome)
	t.Setenv("SKWD_WALL_V2_CACHE", cacheDir)
	t.Setenv("XDG_CONFIG_HOME", configDir)

	matusDir := filepath.Join(configDir, "matushell")
	_ = os.MkdirAll(matusDir, 0700)
	cfgJSON := `{"wallpaper": {"directories": ["` + primaryDir + `", "` + extraDir + `"]}}`
	_ = os.WriteFile(filepath.Join(matusDir, "config.json"), []byte(cfgJSON), 0600)

	extraImg := filepath.Join(extraDir, "aurora.png")
	extraImgName := sourceThumbName(extraImg)
	extraVid := filepath.Join(extraDir, "nested", "clip.mp4")
	extraVidName := sourceThumbName(extraVid)

	tests := []struct {
		name        string
		path        string
		wantThumb   string
		wantThumbSM string
		wantKind    string
	}{
		{
			name:        "primary default image",
			path:        filepath.Join(primaryDir, "nature.jpg"),
			wantThumb:   filepath.Join(cacheDir, "thumbs", "nature.webp"),
			wantThumbSM: filepath.Join(cacheDir, "thumbs-sm", "nature.webp"),
			wantKind:    wallKindStatic,
		},
		{
			name:        "primary default video",
			path:        filepath.Join(primaryDir, "clip.mp4"),
			wantThumb:   filepath.Join(cacheDir, "video-thumbs", "clip.webp"),
			wantThumbSM: filepath.Join(cacheDir, "thumbs-sm", "vid--clip.webp"),
			wantKind:    wallKindVideo,
		},
		{
			name:        "primary default subdirectories",
			path:        filepath.Join(primaryDir, "landscapes", "mountains", "everest.png"),
			wantThumb:   filepath.Join(cacheDir, "thumbs", "landscapes--mountains--everest.webp"),
			wantThumbSM: filepath.Join(cacheDir, "thumbs-sm", "landscapes--mountains--everest.webp"),
			wantKind:    wallKindStatic,
		},
		{
			name:        "extra folder image uses source hash",
			path:        extraImg,
			wantThumb:   filepath.Join(cacheDir, "thumbs", extraImgName+".webp"),
			wantThumbSM: filepath.Join(cacheDir, "thumbs-sm", extraImgName+".webp"),
			wantKind:    wallKindStatic,
		},
		{
			name:        "extra folder video uses source hash",
			path:        extraVid,
			wantThumb:   filepath.Join(cacheDir, "video-thumbs", extraVidName+".webp"),
			wantThumbSM: filepath.Join(cacheDir, "thumbs-sm", "vid--"+extraVidName+".webp"),
			wantKind:    wallKindVideo,
		},
		{
			name:        "out-of-library path",
			path:        filepath.Join(tmpHome, "OtherDir", "outside.png"),
			wantThumb:   "",
			wantThumbSM: "",
			wantKind:    wallKindStatic,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			gotThumb, gotThumbSM, gotKind := ResolveThumbPaths(tc.path)
			if gotThumb != tc.wantThumb {
				t.Errorf("ResolveThumbPaths(%q) thumb = %q, want %q", tc.path, gotThumb, tc.wantThumb)
			}
			if gotThumbSM != tc.wantThumbSM {
				t.Errorf("ResolveThumbPaths(%q) thumbSM = %q, want %q", tc.path, gotThumbSM, tc.wantThumbSM)
			}
			if gotKind != tc.wantKind {
				t.Errorf("ResolveThumbPaths(%q) kind = %q, want %q", tc.path, gotKind, tc.wantKind)
			}
		})
	}
}

func TestLibraryFolders(t *testing.T) {
	t.Run("default fallback", func(t *testing.T) {
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		folders := LibraryFolders()
		home, _ := os.UserHomeDir()
		want := filepath.Join(home, "Pictures", "Wallpapers")
		if len(folders) != 1 || folders[0] != want {
			t.Errorf("LibraryFolders() = %v, want [%s]", folders, want)
		}
	})

	t.Run("matushell config directories", func(t *testing.T) {
		tmp := t.TempDir()
		t.Setenv("XDG_CONFIG_HOME", tmp)
		cfgDir := filepath.Join(tmp, "matushell")
		_ = os.MkdirAll(cfgDir, 0700)
		cfgJSON := `{"wallpaper": {"directories": ["/custom/walls", "/other/walls/", "/custom/walls"]}}`
		_ = os.WriteFile(filepath.Join(cfgDir, "config.json"), []byte(cfgJSON), 0600)

		folders := LibraryFolders()
		want := []string{"/custom/walls", "/other/walls"}
		if len(folders) != len(want) || folders[0] != want[0] || folders[1] != want[1] {
			t.Errorf("LibraryFolders() = %v, want %v", folders, want)
		}
	})
}

func TestResolveImage(t *testing.T) {
	cacheDir := t.TempDir()
	posterDir := t.TempDir()
	configDir := t.TempDir()
	wallDir := filepath.Join(t.TempDir(), "Wallpapers")
	_ = os.MkdirAll(wallDir, 0755)

	t.Setenv("SKWD_WALL_V2_CACHE", cacheDir)
	t.Setenv("XDG_CONFIG_HOME", configDir)
	t.Setenv("PATH", t.TempDir()) // disable skwd-wall-scan and ffmpeg

	matusDir := filepath.Join(configDir, "matushell")
	_ = os.MkdirAll(matusDir, 0700)
	cfgJSON := `{"wallpaper": {"directories": ["` + wallDir + `"]}}`
	_ = os.WriteFile(filepath.Join(matusDir, "config.json"), []byte(cfgJSON), 0600)
	skwdDir := filepath.Join(configDir, "skwd-wall-v2")
	_ = os.MkdirAll(skwdDir, 0700)
	_ = os.WriteFile(filepath.Join(skwdDir, "config.json"), []byte(`{"paths":{"wallpaper":"`+wallDir+`"}}`), 0600)

	// Seed a thumbs-sm file for a still wallpaper.
	stillPath := filepath.Join(wallDir, "still.png")
	stillThumbSM := filepath.Join(cacheDir, "thumbs-sm", "still.webp")
	_ = os.MkdirAll(filepath.Dir(stillThumbSM), 0755)
	_ = os.WriteFile(stillThumbSM, []byte("thumb"), 0644)

	// Seed a poster frame for an animated wallpaper (no thumbs-sm).
	posterVid := filepath.Join(wallDir, "withposter.mp4")
	posterFile := PosterPath(posterDir, posterVid)
	_ = os.WriteFile(posterFile, []byte("poster"), 0644)

	// Animated wallpaper with neither thumb nor poster.
	missingVid := filepath.Join(wallDir, "missing.mp4")

	// Still wallpaper with no thumb falls back to original path.
	plainStill := filepath.Join(wallDir, "plain.jpg")

	s := &Service{posterDir: posterDir}

	cases := []struct {
		name string
		in   string
		want string
	}{
		{name: "empty path", in: "", want: ""},
		{name: "still with thumb-sm prefers thumb-sm", in: stillPath, want: stillThumbSM},
		{name: "still with file:// prefix prefers thumb-sm", in: "file://" + stillPath, want: stillThumbSM},
		{name: "still without thumb returns original", in: plainStill, want: plainStill},
		{name: "animated with poster falls back to poster", in: posterVid, want: posterFile},
		{name: "animated without frame returns empty", in: missingVid, want: ""},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := s.ResolveImage(tc.in); got != tc.want {
				t.Errorf("ResolveImage(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestEnsureThumbAndPosterHandlers(t *testing.T) {
	tmpDir := t.TempDir()
	cacheDir := filepath.Join(tmpDir, "skwd-cache")
	configDir := filepath.Join(tmpDir, "config")
	wallDir := filepath.Join(tmpDir, "walls")
	_ = os.MkdirAll(wallDir, 0755)
	_ = os.MkdirAll(filepath.Join(configDir, "matushell"), 0700)
	_ = os.WriteFile(
		filepath.Join(configDir, "matushell", "config.json"),
		[]byte(`{"wallpaper":{"directories":["`+wallDir+`"]}}`),
		0600,
	)
	_ = os.MkdirAll(filepath.Join(configDir, "skwd-wall-v2"), 0700)
	_ = os.WriteFile(
		filepath.Join(configDir, "skwd-wall-v2", "config.json"),
		[]byte(`{"paths":{"wallpaper":"`+wallDir+`"}}`),
		0600,
	)

	t.Setenv("HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("XDG_CACHE_HOME", filepath.Join(tmpDir, "cache"))
	t.Setenv("XDG_CONFIG_HOME", configDir)
	t.Setenv("SKWD_WALL_V2_CACHE", cacheDir)
	t.Setenv("PATH", t.TempDir())

	sockPath := filepath.Join(tmpDir, "matus_thumb_test.sock")
	srv := server.New(sockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("failed to start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := New(srv)
	defer svc.Close()

	// Seed existing thumb-sm and poster so handlers confirm and broadcast thumb_ready.
	thumbWall := filepath.Join(wallDir, "cached.png")
	thumbSM := filepath.Join(cacheDir, "thumbs-sm", "cached.webp")
	_ = os.MkdirAll(filepath.Dir(thumbSM), 0755)
	_ = os.WriteFile(thumbSM, []byte("thumb"), 0644)

	posterWall := filepath.Join(wallDir, "cached.mp4")
	posterFile := PosterPath(svc.posterDir, posterWall)
	_ = os.MkdirAll(filepath.Dir(posterFile), 0755)
	_ = os.WriteFile(posterFile, []byte("poster"), 0644)

	conn, err := net.Dial("unix", sockPath)
	if err != nil {
		t.Fatalf("dial socket: %v", err)
	}
	defer func() { _ = conn.Close() }()
	_ = conn.SetReadDeadline(time.Now().Add(3 * time.Second))
	reader := bufio.NewReader(conn)

	cases := []struct {
		name    string
		payload string
		want    string
	}{
		{
			name:    "ensure_thumb broadcasts thumb_ready for cached thumb",
			payload: `{"action":"ensure_thumb","path":"` + thumbWall + `"}`,
			want:    thumbWall,
		},
		{
			name:    "ensure_poster broadcasts thumb_ready for cached poster",
			payload: `{"action":"ensure_poster","path":"` + posterWall + `","cap":1920}`,
			want:    posterWall,
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if _, err := conn.Write([]byte(tc.payload + "\n")); err != nil {
				t.Fatalf("write payload: %v", err)
			}
			line, err := reader.ReadBytes('\n')
			if err != nil {
				t.Fatalf("read broadcast: %v", err)
			}
			var msg struct {
				Type string `json:"type"`
				Data struct {
					Path string `json:"path"`
				} `json:"data"`
			}
			if err := json.Unmarshal(line, &msg); err != nil {
				t.Fatalf("unmarshal broadcast %q: %v", string(line), err)
			}
			if msg.Type != "thumb_ready" || msg.Data.Path != tc.want {
				t.Errorf("broadcast = (%q, %q), want (thumb_ready, %q)", msg.Type, msg.Data.Path, tc.want)
			}
		})
	}
}

func TestWallListThumbIndexExtraFolder(t *testing.T) {
	tmpDir := t.TempDir()
	cacheDir := filepath.Join(tmpDir, "skwd-cache")
	extraDir := filepath.Join(tmpDir, "ExtraWalls")
	_ = os.MkdirAll(extraDir, 0755)
	_ = os.MkdirAll(filepath.Join(cacheDir, "video-thumbs"), 0755)
	_ = os.MkdirAll(filepath.Join(cacheDir, "thumbs-sm"), 0755)

	extraVid := filepath.Join(extraDir, "loop.mp4")
	hashedThumb := filepath.Join(cacheDir, "video-thumbs", "source-deadbeef.webp")
	hashedThumbSM := filepath.Join(cacheDir, "thumbs-sm", "vid--source-deadbeef.webp")
	_ = os.WriteFile(hashedThumb, []byte("card"), 0644)
	_ = os.WriteFile(hashedThumbSM, []byte("sm"), 0644)

	t.Setenv("HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("XDG_CONFIG_HOME", filepath.Join(tmpDir, "config"))
	t.Setenv("SKWD_WALL_V2_CACHE", cacheDir)
	t.Setenv("PATH", t.TempDir())

	walldSock := filepath.Join(tmpDir, "mock_wall_list.sock")
	listener, err := net.Listen("unix", walldSock)
	if err != nil {
		t.Fatalf("listen walld mock: %v", err)
	}
	defer func() { _ = listener.Close() }()

	listResp, _ := json.Marshal(map[string]any{
		"wallpapers": []map[string]any{
			{
				"key":                 "key-loop",
				"path":                extraVid,
				"thumb":               hashedThumb,
				"thumb_sm":            hashedThumbSM,
				"thumbnail_generated": true,
			},
		},
		"count": 1,
	})

	go func() {
		conn, err := listener.Accept()
		if err != nil {
			return
		}
		defer func() { _ = conn.Close() }()
		reader := bufio.NewReader(conn)
		for {
			line, err := reader.ReadBytes('\n')
			if err != nil {
				return
			}
			var req Request
			if json.Unmarshal(line, &req) != nil {
				continue
			}
			var resp Response
			resp.ID = req.ID
			if req.Method == "wall.list" {
				resp.Result = listResp
			} else {
				resp.Result = json.RawMessage(`{"ok":true}`)
			}
			data, _ := json.Marshal(resp)
			_, _ = conn.Write(append(data, '\n'))
		}
	}()

	daemonSock := filepath.Join(tmpDir, "matus_index_test.sock")
	srv := server.New(daemonSock)
	if err := srv.Start(); err != nil {
		t.Fatalf("start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := &Service{
		srv:        srv,
		supervisor: NewSupervisor(),
		posterDir:  t.TempDir(),
		quit:       make(chan struct{}),
	}
	svc.client = NewClient(walldSock, svc.handleWalldEvent, nil)
	svc.client.Start()
	defer svc.Close()

	if !svc.waitConnected(3 * time.Second) {
		t.Fatal("mock walld never connected")
	}

	if err := svc.refreshThumbIndex(); err != nil {
		t.Fatalf("refreshThumbIndex: %v", err)
	}

	if got := svc.ResolveThumbSM(extraVid); got != hashedThumbSM {
		t.Errorf("ResolveThumbSM = %q, want %q", got, hashedThumbSM)
	}
	if got := svc.ResolveImage(extraVid); got != hashedThumbSM {
		t.Errorf("ResolveImage = %q, want %q", got, hashedThumbSM)
	}
	snap := svc.snapshotThumbs()
	if snap[extraVid] != hashedThumb {
		t.Errorf("snapshotThumbs[%q] = %q, want %q", extraVid, snap[extraVid], hashedThumb)
	}

	// Verify skwd_thumb_index reply and thumb_ready include thumb + thumb_sm.
	svc.registerHandlers()
	conn, err := net.Dial("unix", daemonSock)
	if err != nil {
		t.Fatalf("dial daemon: %v", err)
	}
	defer func() { _ = conn.Close() }()
	_ = conn.SetReadDeadline(time.Now().Add(3 * time.Second))
	reader := bufio.NewReader(conn)

	if _, err := conn.Write([]byte(`{"action":"ensure_thumb","path":"` + extraVid + `"}` + "\n")); err != nil {
		t.Fatalf("write ensure_thumb: %v", err)
	}
	for {
		line, err := reader.ReadBytes('\n')
		if err != nil {
			t.Fatalf("read thumb_ready: %v", err)
		}
		var msg struct {
			Type string `json:"type"`
			Data struct {
				Path    string `json:"path"`
				Thumb   string `json:"thumb"`
				ThumbSM string `json:"thumb_sm"`
			} `json:"data"`
		}
		if json.Unmarshal(line, &msg) != nil || msg.Type != "thumb_ready" {
			continue
		}
		if msg.Data.Path != extraVid || msg.Data.Thumb != hashedThumb || msg.Data.ThumbSM != hashedThumbSM {
			t.Errorf("thumb_ready = %+v, want path=%s thumb=%s thumb_sm=%s", msg.Data, extraVid, hashedThumb, hashedThumbSM)
		}
		break
	}
}

func TestSyncFoldersUpdatesConfigJSON(t *testing.T) {
	tmpDir := t.TempDir()
	configDir := filepath.Join(tmpDir, "config")
	t.Setenv("HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("XDG_CONFIG_HOME", configDir)
	t.Setenv("PATH", t.TempDir())

	daemonSock := filepath.Join(tmpDir, "matus_sync_test.sock")
	srv := server.New(daemonSock)
	if err := srv.Start(); err != nil {
		t.Fatalf("start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := New(srv)
	defer svc.Close()

	conn, err := net.Dial("unix", daemonSock)
	if err != nil {
		t.Fatalf("dial daemon: %v", err)
	}
	defer func() { _ = conn.Close() }()
	_ = conn.SetReadDeadline(time.Now().Add(3 * time.Second))
	reader := bufio.NewReader(conn)

	if _, err := conn.Write([]byte(`{"action":"skwd_sync_folders","folders":["/extra/one","/extra/two/","/extra/one"]}` + "\n")); err != nil {
		t.Fatalf("write skwd_sync_folders: %v", err)
	}

	reply := waitForReply(t, reader, "skwd_sync_folders_reply")
	dataMap, ok := reply.Data.(map[string]any)
	if !ok || dataMap["ok"] != true {
		t.Fatalf("unexpected reply: %+v", reply)
	}

	cfgPath := filepath.Join(configDir, "skwd-wall-v2", "config.json")
	raw, err := os.ReadFile(cfgPath)
	if err != nil {
		t.Fatalf("read skwd config: %v", err)
	}
	var parsed struct {
		Library struct {
			Folders []string `json:"folders"`
		} `json:"library"`
	}
	if err := json.Unmarshal(raw, &parsed); err != nil {
		t.Fatalf("unmarshal skwd config: %v", err)
	}
	if len(parsed.Library.Folders) != 2 || parsed.Library.Folders[0] != "/extra/one" || parsed.Library.Folders[1] != "/extra/two" {
		t.Errorf("library.folders = %v, want [/extra/one /extra/two]", parsed.Library.Folders)
	}
}

func TestEnsureThumbBatchAndDedupe(t *testing.T) {
	tmpDir := t.TempDir()
	cacheDir := filepath.Join(tmpDir, "skwd-cache")
	configDir := filepath.Join(tmpDir, "config")
	wallDir := filepath.Join(tmpDir, "walls")
	_ = os.MkdirAll(wallDir, 0755)
	_ = os.MkdirAll(filepath.Join(configDir, "matushell"), 0700)
	_ = os.WriteFile(
		filepath.Join(configDir, "matushell", "config.json"),
		[]byte(`{"wallpaper":{"directories":["`+wallDir+`"]}}`),
		0600,
	)
	_ = os.MkdirAll(filepath.Join(configDir, "skwd-wall-v2"), 0700)
	_ = os.WriteFile(
		filepath.Join(configDir, "skwd-wall-v2", "config.json"),
		[]byte(`{"paths":{"wallpaper":"`+wallDir+`"}}`),
		0600,
	)

	t.Setenv("HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("XDG_CONFIG_HOME", configDir)
	t.Setenv("SKWD_WALL_V2_CACHE", cacheDir)
	t.Setenv("PATH", t.TempDir())

	daemonSock := filepath.Join(tmpDir, "matus_batch_test.sock")
	srv := server.New(daemonSock)
	if err := srv.Start(); err != nil {
		t.Fatalf("start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	var mu sync.Mutex
	var calls [][]string
	done := make(chan struct{}, 2)
	release := make(chan struct{})

	svc := New(srv)
	defer svc.Close()
	svc.scanDebounce = 40 * time.Millisecond
	svc.scanFn = func(paths []string) error {
		mu.Lock()
		cp := append([]string(nil), paths...)
		calls = append(calls, cp)
		mu.Unlock()
		done <- struct{}{}
		<-release
		return nil
	}

	p1 := filepath.Join(wallDir, "a.jpg")
	p2 := filepath.Join(wallDir, "b.mp4")

	// Queue p1, duplicate p1, and p2 inside the debounce window.
	svc.enqueueThumbScan(p1)
	if added := svc.enqueueThumbScan(p1); added {
		t.Error("expected duplicate pending path p1 to be ignored")
	}
	svc.enqueueThumbScan(p2)

	select {
	case <-done:
	case <-time.After(2 * time.Second):
		t.Fatal("timed out waiting for batched scan")
	}

	// While batch is in flight, p1 must be rejected as duplicate.
	if added := svc.enqueueThumbScan(p1); added {
		t.Error("expected in-flight path p1 to be ignored")
	}
	close(release)

	mu.Lock()
	if len(calls) != 1 {
		t.Fatalf("expected 1 batched scan call, got %d: %v", len(calls), calls)
	}
	if len(calls[0]) != 2 || calls[0][0] != p1 || calls[0][1] != p2 {
		t.Errorf("batch = %v, want [%s %s]", calls[0], p1, p2)
	}
	mu.Unlock()

	// Wait briefly for deferred scanInFlight cleanup, then verify p1 can be re-queued.
	deadline := time.Now().Add(time.Second)
	for {
		svc.scanMu.Lock()
		_, stillInFlight := svc.scanInFlight[p1]
		svc.scanMu.Unlock()
		if !stillInFlight {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("scanInFlight was not cleared after batch finished")
		}
		time.Sleep(5 * time.Millisecond)
	}

	if added := svc.enqueueThumbScan(p1); !added {
		t.Error("expected p1 to be re-queueable after batch completed")
	}
	svc.stopScanTimer()
}

func TestCloseStopsScanTimer(t *testing.T) {
	called := make(chan struct{}, 1)
	svc := &Service{
		quit:         make(chan struct{}),
		scanDebounce: 50 * time.Millisecond,
		scanFn: func(paths []string) error {
			called <- struct{}{}
			return nil
		},
	}
	svc.enqueueThumbScan("/tmp/never-scanned.jpg")
	svc.Close()

	select {
	case <-called:
		t.Fatal("scanFn should not run after Close()")
	case <-time.After(120 * time.Millisecond):
	}
}

func TestScanDoneRefreshesIndexAndBroadcastsThumbReady(t *testing.T) {
	tmpDir := t.TempDir()
	wallA := filepath.Join(tmpDir, "a.jpg")
	wallB := filepath.Join(tmpDir, "b.mp4")
	thumbA := filepath.Join(tmpDir, "thumbs", "a.webp")
	thumbB := filepath.Join(tmpDir, "video-thumbs", "b.webp")
	thumbBSM := filepath.Join(tmpDir, "thumbs-sm", "vid--b.webp")

	t.Setenv("HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("XDG_CONFIG_HOME", filepath.Join(tmpDir, "config"))
	t.Setenv("PATH", t.TempDir())

	walldSock := filepath.Join(tmpDir, "mock_scan_done.sock")
	listener, err := net.Listen("unix", walldSock)
	if err != nil {
		t.Fatalf("listen walld mock: %v", err)
	}
	defer func() { _ = listener.Close() }()

	var listCalls atomic.Int32
	var listPhase atomic.Int32
	listPhase.Store(1)

	go func() {
		conn, err := listener.Accept()
		if err != nil {
			return
		}
		defer func() { _ = conn.Close() }()
		reader := bufio.NewReader(conn)
		for {
			line, err := reader.ReadBytes('\n')
			if err != nil {
				return
			}
			var req Request
			if json.Unmarshal(line, &req) != nil {
				continue
			}
			var resp Response
			resp.ID = req.ID
			if req.Method == "wall.list" {
				listCalls.Add(1)
				items := []map[string]any{
					{"key": "k-a", "path": wallA, "thumb": thumbA},
				}
				if listPhase.Load() >= 2 {
					items = append(items, map[string]any{
						"key":      "k-b",
						"path":     wallB,
						"thumb":    thumbB,
						"thumb_sm": thumbBSM,
					})
				}
				raw, _ := json.Marshal(map[string]any{"wallpapers": items})
				resp.Result = raw
			} else {
				resp.Result = json.RawMessage(`{"ok":true}`)
			}
			data, _ := json.Marshal(resp)
			_, _ = conn.Write(append(data, '\n'))
		}
	}()

	daemonSock := filepath.Join(tmpDir, "matus_scan_done_test.sock")
	srv := server.New(daemonSock)
	if err := srv.Start(); err != nil {
		t.Fatalf("start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := &Service{
		srv:        srv,
		supervisor: NewSupervisor(),
		posterDir:  t.TempDir(),
		quit:       make(chan struct{}),
	}
	svc.client = NewClient(walldSock, svc.handleWalldEvent, nil)
	svc.client.Start()
	defer svc.Close()

	if !svc.waitConnected(3 * time.Second) {
		t.Fatal("mock walld never connected")
	}

	// Initial index load populates wallA.
	if err := svc.refreshThumbIndex(); err != nil {
		t.Fatalf("initial refreshThumbIndex: %v", err)
	}
	if listCalls.Load() != 1 {
		t.Fatalf("listCalls = %d, want 1", listCalls.Load())
	}

	conn, err := net.Dial("unix", daemonSock)
	if err != nil {
		t.Fatalf("dial daemon: %v", err)
	}
	defer func() { _ = conn.Close() }()
	_ = conn.SetReadDeadline(time.Now().Add(3 * time.Second))
	reader := bufio.NewReader(conn)

	// scan_done with count=0 and no in-flight scans should be ignored.
	svc.handleWalldEvent(Event{
		Event: "skwd.wall.scan_done",
		Data:  json.RawMessage(`{"count":0}`),
	})
	time.Sleep(80 * time.Millisecond)
	if listCalls.Load() != 1 {
		t.Fatalf("expected count=0 scan_done to skip wall.list, got %d calls", listCalls.Load())
	}

	// Add wallB and fire scan_done with count=1 -> must refresh and broadcast thumb_ready for wallB only.
	listPhase.Store(2)
	svc.handleWalldEvent(Event{
		Event: "skwd.wall.scan_done",
		Data:  json.RawMessage(`{"count":1}`),
	})

	foundB := false
	for {
		line, err := reader.ReadBytes('\n')
		if err != nil {
			t.Fatalf("read broadcast: %v", err)
		}
		var msg struct {
			Type string `json:"type"`
			Data struct {
				Path    string `json:"path"`
				Thumb   string `json:"thumb"`
				ThumbSM string `json:"thumb_sm"`
			} `json:"data"`
		}
		if json.Unmarshal(line, &msg) != nil {
			continue
		}
		if msg.Type == "thumb_ready" {
			if msg.Data.Path == wallA {
				t.Errorf("unexpected thumb_ready for unchanged wallA")
			}
			if msg.Data.Path == wallB {
				if msg.Data.Thumb != thumbB || msg.Data.ThumbSM != thumbBSM {
					t.Errorf("thumb_ready for wallB = %+v, want thumb=%s thumb_sm=%s", msg.Data, thumbB, thumbBSM)
				}
				foundB = true
				break
			}
		}
	}
	if !foundB {
		t.Fatal("did not receive thumb_ready for wallB")
	}
	if listCalls.Load() != 2 {
		t.Errorf("listCalls = %d, want 2", listCalls.Load())
	}
}

func TestRefreshThumbIndexSingleFlight(t *testing.T) {
	tmpDir := t.TempDir()
	walldSock := filepath.Join(tmpDir, "mock_sf.sock")
	listener, err := net.Listen("unix", walldSock)
	if err != nil {
		t.Fatalf("listen walld mock: %v", err)
	}
	defer func() { _ = listener.Close() }()

	var listCalls atomic.Int32
	var active atomic.Int32
	var maxActive atomic.Int32
	firstStarted := make(chan struct{}, 1)
	releaseFirst := make(chan struct{})

	go func() {
		conn, err := listener.Accept()
		if err != nil {
			return
		}
		defer func() { _ = conn.Close() }()
		reader := bufio.NewReader(conn)
		for {
			line, err := reader.ReadBytes('\n')
			if err != nil {
				return
			}
			var req Request
			if json.Unmarshal(line, &req) != nil {
				continue
			}
			var resp Response
			resp.ID = req.ID
			if req.Method == "wall.list" {
				cur := active.Add(1)
				for {
					prev := maxActive.Load()
					if cur <= prev || maxActive.CompareAndSwap(prev, cur) {
						break
					}
				}
				n := listCalls.Add(1)
				if n == 1 {
					firstStarted <- struct{}{}
					<-releaseFirst
				}
				active.Add(-1)
				resp.Result = json.RawMessage(`{"wallpapers":[]}`)
			} else {
				resp.Result = json.RawMessage(`{"ok":true}`)
			}
			data, _ := json.Marshal(resp)
			_, _ = conn.Write(append(data, '\n'))
		}
	}()

	svc := &Service{
		supervisor: NewSupervisor(),
		posterDir:  t.TempDir(),
		quit:       make(chan struct{}),
	}
	svc.client = NewClient(walldSock, nil, nil)
	svc.client.Start()
	defer svc.Close()

	if !svc.waitConnected(3 * time.Second) {
		t.Fatal("mock walld never connected")
	}

	const callers = 6
	var wg sync.WaitGroup
	errs := make(chan error, callers)

	wg.Add(1)
	go func() {
		defer wg.Done()
		errs <- svc.refreshThumbIndex()
	}()
	<-firstStarted

	for i := 1; i < callers; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			errs <- svc.refreshThumbIndex()
		}()
	}
	time.Sleep(40 * time.Millisecond)
	close(releaseFirst)
	wg.Wait()
	close(errs)

	for err := range errs {
		if err != nil {
			t.Errorf("refreshThumbIndex error: %v", err)
		}
	}
	if maxActive.Load() > 1 {
		t.Errorf("max concurrent wall.list = %d, want 1", maxActive.Load())
	}
	if listCalls.Load() > 2 {
		t.Errorf("listCalls = %d, want <= 2 (single-flight + at most 1 follow-up)", listCalls.Load())
	}
}

func TestSyncFoldersProactivelyScansNewFolder(t *testing.T) {
	tmpDir := t.TempDir()
	configDir := filepath.Join(tmpDir, "config")
	oldDir := filepath.Join(tmpDir, "OldWalls")
	newDir := filepath.Join(tmpDir, "NewWalls")
	subDir := filepath.Join(newDir, "nested")
	_ = os.MkdirAll(oldDir, 0755)
	_ = os.MkdirAll(subDir, 0755)
	_ = os.MkdirAll(filepath.Join(configDir, "matushell"), 0700)
	_ = os.WriteFile(
		filepath.Join(configDir, "matushell", "config.json"),
		[]byte(`{"wallpaper":{"directories":["`+oldDir+`"]}}`),
		0600,
	)

	// Files in oldDir should NOT be re-scanned.
	_ = os.WriteFile(filepath.Join(oldDir, "existing.jpg"), []byte("x"), 0644)
	// Media files in newDir (including nested) should be scanned; readme.txt ignored.
	wantImg := filepath.Join(newDir, "sky.png")
	wantVid := filepath.Join(subDir, "waves.mp4")
	_ = os.WriteFile(wantImg, []byte("x"), 0644)
	_ = os.WriteFile(wantVid, []byte("x"), 0644)
	_ = os.WriteFile(filepath.Join(newDir, "readme.txt"), []byte("ignore"), 0644)

	t.Setenv("HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("XDG_CONFIG_HOME", configDir)
	t.Setenv("PATH", t.TempDir())

	daemonSock := filepath.Join(tmpDir, "matus_sync_scan_test.sock")
	srv := server.New(daemonSock)
	if err := srv.Start(); err != nil {
		t.Fatalf("start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	scanCh := make(chan []string, 2)
	svc := New(srv)
	defer svc.Close()
	svc.scanFn = func(paths []string) error {
		cp := append([]string(nil), paths...)
		scanCh <- cp
		return nil
	}

	conn, err := net.Dial("unix", daemonSock)
	if err != nil {
		t.Fatalf("dial daemon: %v", err)
	}
	defer func() { _ = conn.Close() }()
	_ = conn.SetReadDeadline(time.Now().Add(3 * time.Second))
	reader := bufio.NewReader(conn)

	payload, _ := json.Marshal(map[string]any{
		"action":  "skwd_sync_folders",
		"folders": []string{oldDir, newDir},
	})
	if _, err := conn.Write(append(payload, '\n')); err != nil {
		t.Fatalf("write skwd_sync_folders: %v", err)
	}
	reply := waitForReply(t, reader, "skwd_sync_folders_reply")
	dataMap, ok := reply.Data.(map[string]any)
	if !ok || dataMap["ok"] != true {
		t.Fatalf("unexpected reply: %+v", reply)
	}

	select {
	case got := <-scanCh:
		if len(got) != 2 || got[0] != wantVid || got[1] != wantImg {
			t.Errorf("scanned files = %v, want [%s %s]", got, wantVid, wantImg)
		}
	case <-time.After(2 * time.Second):
		t.Fatal("timed out waiting for proactive folder scan")
	}

	// Syncing only already-configured folders must not trigger a scan.
	payloadSame, _ := json.Marshal(map[string]any{
		"action":  "skwd_sync_folders",
		"folders": []string{oldDir},
	})
	if _, err := conn.Write(append(payloadSame, '\n')); err != nil {
		t.Fatalf("write repeat skwd_sync_folders: %v", err)
	}
	_ = waitForReply(t, reader, "skwd_sync_folders_reply")
	select {
	case got := <-scanCh:
		t.Errorf("unexpected scan for already-configured folder: %v", got)
	case <-time.After(100 * time.Millisecond):
	}
}

func TestSwapSyncedFoldersAvoidsConfigRace(t *testing.T) {
	s := &Service{
		syncedFolders:    []string{"/a"},
		syncedFoldersSet: true,
	}
	prev := s.swapSyncedFolders([]string{"/a", "/b"})
	if added := newlyAddedFolders(prev, []string{"/a", "/b"}); len(added) != 1 || added[0] != "/b" {
		t.Fatalf("added = %v, want [/b]", added)
	}
	prev2 := s.swapSyncedFolders([]string{"/a", "/b"})
	if added := newlyAddedFolders(prev2, []string{"/a", "/b"}); len(added) != 0 {
		t.Fatalf("repeat added = %v, want empty", added)
	}
}

func TestFlushScanBatchBroadcastsThumbScanDoneOnFailure(t *testing.T) {
	tmpDir := t.TempDir()
	daemonSock := filepath.Join(tmpDir, "matus_scan_fail_test.sock")
	srv := server.New(daemonSock)
	if err := srv.Start(); err != nil {
		t.Fatalf("start daemon server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := &Service{
		srv:          srv,
		quit:         make(chan struct{}),
		scanDebounce: 10 * time.Millisecond,
		scanFn: func(paths []string) error {
			return os.ErrNotExist
		},
	}
	defer svc.Close()

	conn, err := net.Dial("unix", daemonSock)
	if err != nil {
		t.Fatalf("dial daemon: %v", err)
	}
	defer func() { _ = conn.Close() }()
	_ = conn.SetReadDeadline(time.Now().Add(2 * time.Second))
	reader := bufio.NewReader(conn)

	target := filepath.Join(tmpDir, "missing.mp4")
	if !svc.enqueueThumbScan(target) {
		t.Fatal("enqueueThumbScan returned false")
	}

	msg := waitForReply(t, reader, "thumb_scan_done")
	dataMap, ok := msg.Data.(map[string]any)
	if !ok {
		t.Fatalf("unexpected thumb_scan_done data: %+v", msg.Data)
	}
	paths, ok := dataMap["paths"].([]any)
	if !ok || len(paths) != 1 || paths[0] != target {
		t.Fatalf("thumb_scan_done paths = %v, want [%s]", dataMap["paths"], target)
	}
}

func TestRunScanAndRefreshStandaloneInParallaxMode(t *testing.T) {
	cases := []struct {
		name  string
		label string
		extra bool
		file  string
		kind  string
	}{
		{
			name:  "ensure_thumb batch scan for still image",
			label: "ensure_thumb batch scan",
			file:  "aurora.png",
			kind:  wallKindStatic,
		},
		{
			name:  "proactive folder scan for video",
			label: "proactive folder scan",
			file:  "waves.mp4",
			kind:  wallKindVideo,
		},
		{
			name:  "extra library folder still image uses source hash",
			label: "ensure_thumb batch scan",
			extra: true,
			file:  "extra-aurora.png",
			kind:  wallKindStatic,
		},
		{
			name:  "extra library folder video uses source hash",
			label: "proactive folder scan",
			extra: true,
			file:  "extra-waves.mp4",
			kind:  wallKindVideo,
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			tmpDir := t.TempDir()
			binDir := filepath.Join(tmpDir, "bin")
			cacheDir := filepath.Join(tmpDir, "skwd-cache")
			configDir := filepath.Join(tmpDir, "config")
			primaryDir := filepath.Join(tmpDir, "Pictures", "Wallpapers")
			extraDir := filepath.Join(tmpDir, "ExtraWalls")
			wallDir := primaryDir
			if tc.extra {
				wallDir = extraDir
			}
			spawnMarker := filepath.Join(tmpDir, "walld-spawned")
			_ = os.MkdirAll(binDir, 0755)
			_ = os.MkdirAll(primaryDir, 0755)
			_ = os.MkdirAll(extraDir, 0755)
			_ = os.MkdirAll(filepath.Join(configDir, "matushell"), 0700)
			_ = os.WriteFile(
				filepath.Join(configDir, "matushell", "config.json"),
				[]byte(`{"wallpaper":{"enabled":true,"parallaxEnabled":true,"directories":["`+primaryDir+`","`+extraDir+`"]}}`),
				0600,
			)

			// Fake skwd-walld that leaves a marker if spawned.
			fakeWalld := filepath.Join(binDir, "skwd-walld")
			if err := os.WriteFile(fakeWalld, []byte("#!/bin/sh\ntouch "+spawnMarker+"\nexec sleep 30\n"), 0755); err != nil {
				t.Fatalf("write fake walld: %v", err)
			}

			t.Setenv("HOME", tmpDir)
			t.Setenv("XDG_RUNTIME_DIR", tmpDir)
			t.Setenv("XDG_CONFIG_HOME", configDir)
			t.Setenv("SKWD_WALL_V2_CACHE", cacheDir)
			t.Setenv("PATH", binDir)

			sockDir, err := os.MkdirTemp("", "matus-scan-*")
			if err != nil {
				t.Fatalf("mkdirtemp sock: %v", err)
			}
			t.Cleanup(func() { _ = os.RemoveAll(sockDir) })
			daemonSock := filepath.Join(sockDir, "s.sock")
			srv := server.New(daemonSock)
			if err := srv.Start(); err != nil {
				t.Fatalf("start daemon server: %v", err)
			}
			defer func() { _ = srv.Close() }()

			svc := New(srv)
			defer svc.Close()

			wpPath := filepath.Join(wallDir, tc.file)
			_ = os.WriteFile(wpPath, []byte("media"), 0644)
			wantThumb, wantThumbSM, gotKind := ResolveThumbPaths(wpPath)
			if gotKind != tc.kind {
				t.Fatalf("ResolveThumbPaths kind = %q, want %q", gotKind, tc.kind)
			}
			if tc.extra {
				wantName := sourceThumbName(wpPath)
				if !strings.Contains(wantThumb, wantName+".webp") || !strings.Contains(wantThumbSM, wantName+".webp") {
					t.Fatalf("expected source hash %q in resolved thumbs (%q, %q)", wantName, wantThumb, wantThumbSM)
				}
			}

			svc.scanFn = func(paths []string) error {
				for _, p := range paths {
					th, tsm, _ := ResolveThumbPaths(p)
					_ = os.MkdirAll(filepath.Dir(th), 0755)
					_ = os.MkdirAll(filepath.Dir(tsm), 0755)
					_ = os.WriteFile(th, []byte("thumb"), 0644)
					_ = os.WriteFile(tsm, []byte("thumb-sm"), 0644)
				}
				return nil
			}

			conn, err := net.Dial("unix", daemonSock)
			if err != nil {
				t.Fatalf("dial daemon: %v", err)
			}
			defer func() { _ = conn.Close() }()
			_ = conn.SetReadDeadline(time.Now().Add(2 * time.Second))
			reader := bufio.NewReader(conn)

			if err := svc.runScanAndRefresh([]string{wpPath}, tc.label, tc.label == "proactive folder scan"); err != nil {
				t.Fatalf("runScanAndRefresh: %v", err)
			}

			if svc.supervisor.IsRunning() {
				t.Fatal("skwd-walld must not be running after standalone scan in parallax mode")
			}
			if _, err := os.Stat(spawnMarker); err == nil {
				t.Fatal("skwd-walld binary was spawned during standalone scan in parallax mode")
			}

			msg := waitForReply(t, reader, "thumb_ready")
			dataMap, ok := msg.Data.(map[string]any)
			if !ok {
				t.Fatalf("unexpected thumb_ready data: %+v", msg.Data)
			}
			if dataMap["path"] != wpPath || dataMap["thumb"] != wantThumb || dataMap["thumb_sm"] != wantThumbSM {
				t.Errorf("thumb_ready = %+v, want path=%s thumb=%s thumb_sm=%s", dataMap, wpPath, wantThumb, wantThumbSM)
			}
		})
	}
}

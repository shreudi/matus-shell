package skwd

import (
	"bufio"
	"encoding/json"
	"net"
	"os"
	"path/filepath"
	"strings"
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

func TestResolveThumbPaths(t *testing.T) {
	cacheDir := t.TempDir()
	t.Setenv("SKWD_WALL_V2_CACHE", cacheDir)

	configDir := t.TempDir()
	t.Setenv("XDG_CONFIG_HOME", configDir)

	matusDir := filepath.Join(configDir, "matushell")
	_ = os.MkdirAll(matusDir, 0700)
	cfgJSON := `{"wallpaper": {"directories": ["/home/test/Wallpapers"]}}`
	_ = os.WriteFile(filepath.Join(matusDir, "config.json"), []byte(cfgJSON), 0600)

	tests := []struct {
		name        string
		path        string
		wantThumb   string
		wantThumbSM string
		wantKind    string
	}{
		{
			name:        "standard image",
			path:        "/home/test/Wallpapers/nature.jpg",
			wantThumb:   filepath.Join(cacheDir, "thumbs", "nature.webp"),
			wantThumbSM: filepath.Join(cacheDir, "thumbs-sm", "nature.webp"),
			wantKind:    wallKindStatic,
		},
		{
			name:        "video",
			path:        "/home/test/Wallpapers/clip.mp4",
			wantThumb:   filepath.Join(cacheDir, "video-thumbs", "clip.webp"),
			wantThumbSM: filepath.Join(cacheDir, "thumbs-sm", "vid--clip.webp"),
			wantKind:    wallKindVideo,
		},
		{
			name:        "subdirectories",
			path:        "/home/test/Wallpapers/landscapes/mountains/everest.png",
			wantThumb:   filepath.Join(cacheDir, "thumbs", "landscapes--mountains--everest.webp"),
			wantThumbSM: filepath.Join(cacheDir, "thumbs-sm", "landscapes--mountains--everest.webp"),
			wantKind:    wallKindStatic,
		},
		{
			name:        "out-of-library path",
			path:        "/home/test/OtherDir/outside.png",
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

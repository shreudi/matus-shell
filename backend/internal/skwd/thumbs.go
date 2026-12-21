package skwd

import (
	"context"
	"encoding/json"
	"fmt"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync/atomic"
	"time"

	"matus/internal/logger"
)

var scanSeq atomic.Uint64

// CacheDir returns the skwd-wall-v2 cache root (~/.cache/skwd-wall-v2).
func CacheDir() string {
	if v := os.Getenv("SKWD_WALL_V2_CACHE"); v != "" {
		return v
	}
	if v := os.Getenv("XDG_CACHE_HOME"); v != "" {
		return filepath.Join(v, "skwd-wall-v2")
	}
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}
	return filepath.Join(home, ".cache", "skwd-wall-v2")
}

// ThumbName mirrors upstream thumb_name(rel): stem with "/" -> "--".
func ThumbName(rel string) string {
	slash := filepath.ToSlash(rel)
	stem := slash
	if idx := strings.LastIndex(slash, "."); idx != -1 {
		stem = slash[:idx]
	}
	return strings.ReplaceAll(stem, "/", "--")
}

// LibraryFolders returns the scanned folders. MatusConfig directories win;
// otherwise only ~/Pictures/Wallpapers (walld default).
func LibraryFolders() []string {
	if cfg, err := readMatusConfig(); err == nil && len(cfg.Wallpaper.Directories) > 0 {
		out := make([]string, 0, len(cfg.Wallpaper.Directories))
		seen := make(map[string]bool)
		for _, d := range cfg.Wallpaper.Directories {
			clean := cleanPath(d)
			if clean == "" || seen[clean] {
				continue
			}
			seen[clean] = true
			out = append(out, clean)
		}
		if len(out) > 0 {
			return out
		}
	}
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}
	return []string{filepath.Join(home, "Pictures", "Wallpapers")}
}

// thumbKind maps a file to its thumb bucket. GIFs scan as images upstream
// (scanner is_image includes gif; is_video_path is video exts only), so they
// land in thumbs/ even when wall.apply renders them as video.
func thumbKind(path string) string {
	if IsWallpaperEngine(path) {
		return wallKindWE
	}
	ext := strings.ToLower(filepath.Ext(path))
	if videoExtensions[ext] {
		return wallKindVideo
	}
	return wallKindStatic
}

// ResolveThumbPaths recomputes the expected skwd thumb paths for a file by
// library-relative naming. Returns "" when the file is outside the library
// (scan rejects it, so no thumb will exist).
func ResolveThumbPaths(path string) (thumb, thumbSM, kind string) {
	clean := cleanPath(path)
	kind = thumbKind(clean)
	base := CacheDir()
	if kind == wallKindWE {
		id := ExtractWeID(clean)
		if id == "" {
			return "", "", kind
		}
		return filepath.Join(base, "we-thumbs", id+".webp"),
			filepath.Join(base, "thumbs-sm", "we--"+id+".webp"), kind
	}
	folders := LibraryFolders()
	abs := clean
	// Longest prefix wins so nested library roots resolve to the inner rel.
	best := ""
	for _, f := range folders {
		if abs == f {
			best = f
			continue
		}
		if strings.HasPrefix(abs, f+"/") && len(f) > len(best) {
			best = f
		}
	}
	if best == "" {
		return "", "", kind
	}
	rel := strings.TrimPrefix(strings.TrimPrefix(abs, best), "/")
	name := ThumbName(rel)
	if name == "" {
		return "", "", kind
	}
	if kind == wallKindVideo {
		return filepath.Join(base, "video-thumbs", name+".webp"),
			filepath.Join(base, "thumbs-sm", "vid--"+name+".webp"), kind
	}
	return filepath.Join(base, "thumbs", name+".webp"),
		filepath.Join(base, "thumbs-sm", name+".webp"), kind
}

// ResolveThumbSM returns the 240 thumb path when it exists on disk.
func ResolveThumbSM(path string) string {
	_, thumbSM, _ := ResolveThumbPaths(path)
	if thumbSM != "" && FileNonEmpty(thumbSM) {
		return thumbSM
	}
	return ""
}

// TriggerScanForPaths runs a delta scan for files (walld must be running).
// It reports over the walld socket; callers wait for scan_done with the id.
func TriggerScanForPaths(paths []string) error {
	if len(paths) == 0 {
		return nil
	}
	bin, err := exec.LookPath("skwd-wall-scan")
	if err != nil {
		return err
	}
	args := []string{"--paths"}
	args = append(args, paths...)
	args = append(args, "--scan-request-id", fmt.Sprintf("matus-%d-%d", time.Now().UnixNano(), scanSeq.Add(1)))
	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()
	out, err := exec.CommandContext(ctx, bin, args...).CombinedOutput()
	if err != nil {
		logger.Warnf("SKWD", "wall-scan delta failed: %v (%s)", err, string(out))
		return err
	}
	logger.Infof("SKWD", "wall-scan delta: %d paths", len(paths))
	return nil
}

// defaultPosterDir returns the local fullscreen poster cache directory
// (~/.cache/matushell/wallposters).
func defaultPosterDir() string {
	cacheBase := os.Getenv("XDG_CACHE_HOME")
	if cacheBase == "" {
		home, err := os.UserHomeDir()
		if err != nil {
			home = os.Getenv("HOME")
		}
		cacheBase = filepath.Join(home, ".cache")
	}
	return filepath.Join(cacheBase, "matushell", "wallposters")
}

// waitThumbSM polls for the skwd thumbs-sm file after a delta scan — the
// scan CLI only waits for the request to be accepted, not for frames.
func waitThumbSM(clean string) bool {
	deadline := time.Now().Add(10 * time.Second)
	for time.Now().Before(deadline) {
		if ResolveThumbSM(clean) != "" {
			return true
		}
		time.Sleep(100 * time.Millisecond)
	}
	return ResolveThumbSM(clean) != ""
}

// ensureAnimatedSource guarantees a skwd thumbs-sm frame exists for animated
// sources — matugen cannot read video/gif files. For stills the original is
// readable, so missing thumbs-sm is not fatal. When walld is down (or the
// scan times out), fall back to the local poster frame (ffmpeg frame 0) so
// the parallax path — which never runs walld — keeps working.
func (s *Service) ensureAnimatedSource(clean string) bool {
	if !IsAnimated(clean) || ResolveThumbSM(clean) != "" {
		return true
	}
	if err := TriggerScanForPaths([]string{clean}); err != nil {
		logger.Warnf("SKWD", "walld scan unavailable for %s, falling back to local poster: %v", clean, err)
	} else if waitThumbSM(clean) {
		return true
	}
	poster, err := GeneratePoster(s.posterDir, clean, 0)
	if err == nil && FileNonEmpty(poster) {
		logger.Infof("SKWD", "Using local poster for %s (walld unavailable)", clean)
		return true
	}
	logger.Warnf("SKWD", "No usable frame for %s: %v", clean, err)
	return false
}

// ResolveImage ensures an animated wallpaper has a readable frame and returns
// the best matugen-readable image path: skwd 240px thumb, else local poster
// frame, else Wallpaper Engine preview, else the original path. Returns ""
// when an animated source fails both scan and local poster extraction.
func (s *Service) ResolveImage(wpPath string) string {
	clean := cleanPath(wpPath)
	if clean == "" {
		return ""
	}
	if !s.ensureAnimatedSource(clean) {
		return ""
	}
	if thumb := ResolveThumbSM(clean); thumb != "" {
		return thumb
	}
	if IsAnimated(clean) {
		if poster := PosterPath(s.posterDir, clean); FileNonEmpty(poster) {
			return poster
		}
	}
	if wePrev := ResolveWEPreview(clean); wePrev != "" {
		return wePrev
	}
	return clean
}

// handleEnsureThumb triggers a skwd delta scan and broadcasts thumb_ready once
// the 240px thumbs-sm frame is confirmed on disk.
func (s *Service) handleEnsureThumb(client net.Conn, raw []byte) error {
	var req struct {
		Path string `json:"path"`
	}
	if err := json.Unmarshal(raw, &req); err != nil {
		return err
	}
	clean := cleanPath(req.Path)
	if clean == "" {
		return nil
	}
	s.srv.Go(func() {
		if ResolveThumbSM(clean) != "" {
			if s.srv != nil {
				s.srv.Broadcast("thumb_ready", map[string]any{"path": clean})
			}
			return
		}
		if err := TriggerScanForPaths([]string{clean}); err != nil {
			logger.Warnf("SKWD", "ensure_thumb scan unavailable for %s: %v", clean, err)
			return
		}
		if waitThumbSM(clean) {
			if s.srv != nil {
				s.srv.Broadcast("thumb_ready", map[string]any{"path": clean})
			}
			return
		}
		logger.Warnf("SKWD", "ensure_thumb: no thumbs-sm for %s within timeout; not broadcasting thumb_ready", clean)
	})
	return nil
}

// handleEnsurePoster generates a fullscreen poster frame (fixed 1920 default
// cap) for animated live previews and broadcasts thumb_ready on success.
func (s *Service) handleEnsurePoster(client net.Conn, raw []byte) error {
	var req struct {
		Path string `json:"path"`
		Cap  int    `json:"cap"`
	}
	if err := json.Unmarshal(raw, &req); err != nil {
		return err
	}
	clean := cleanPath(req.Path)
	if clean == "" {
		return nil
	}
	s.srv.Go(func() {
		dest, err := GeneratePoster(s.posterDir, clean, req.Cap)
		if err != nil {
			logger.Warnf("SKWD/Poster", "poster failed for %s: %v", clean, err)
			return
		}
		if !FileNonEmpty(dest) {
			logger.Warnf("SKWD/Poster", "poster for %s is empty; not broadcasting thumb_ready", clean)
			return
		}
		if s.srv != nil {
			s.srv.Broadcast("thumb_ready", map[string]any{"path": clean})
		}
	})
	return nil
}

package skwd

import (
	"context"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"sync"
	"time"

	"matus/internal/common"
	"matus/internal/logger"
)

const (
	// posterFrameCap is the default fullscreen poster cap when QML sends none.
	posterFrameCap = 1920
	// maxPosterOutputBytes bounds ffmpeg stderr/stdout retained on failure.
	maxPosterOutputBytes = 1 << 20
)

var posterInFlight sync.Map

// PosterPath returns the fullscreen poster path for an animated wallpaper.
func PosterPath(posterDir, src string) string {
	clean := cleanPath(src)
	return filepath.Join(posterDir, common.HashPath(clean)+"_poster.jpg")
}

// GeneratePoster extracts frame 0 at cap for an animated wallpaper.
// Frame 0 keeps the poster identical to the first live frame.
// The poster file is fixed (1920-default) and shared across caps: cache
// reuse across caps is intentional (QML always sends 0/1920).
func GeneratePoster(posterDir, src string, cap int) (string, error) {
	clean := cleanPath(src)
	dest := PosterPath(posterDir, clean)
	if FileNonEmpty(dest) {
		return dest, nil
	}
	if cap <= 0 {
		cap = posterFrameCap
	}
	// Target file is shared across callers regardless of cap.
	inFlightKey := dest
	if _, loaded := posterInFlight.LoadOrStore(inFlightKey, struct{}{}); loaded {
		for range 600 {
			time.Sleep(50 * time.Millisecond)
			if FileNonEmpty(dest) {
				return dest, nil
			}
			if _, busy := posterInFlight.Load(inFlightKey); !busy {
				break
			}
		}
		if !FileNonEmpty(dest) {
			return "", fmt.Errorf("poster generation in progress but no frame for %s", clean)
		}
		return dest, nil
	}
	defer posterInFlight.Delete(inFlightKey)
	if _, err := exec.LookPath("ffmpeg"); err != nil {
		return "", err
	}
	_ = os.MkdirAll(posterDir, 0755)
	tmp := fmt.Sprintf("%s.tmp.%d.%d", dest, os.Getpid(), time.Now().UnixNano())
	defer os.Remove(tmp)
	scale := fmt.Sprintf("scale=%d:%d:force_original_aspect_ratio=decrease:force_divisible_by=2:flags=lanczos", cap, cap)
	args := []string{"-nostdin", "-v", "error", "-y", "-i", clean, "-vf", scale, "-f", "image2", "-frames:v", "1", "-q:v", "5", tmp}
	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()
	if out, err := common.CombinedOutputCapped(exec.CommandContext(ctx, "ffmpeg", args...), maxPosterOutputBytes); err != nil {
		return "", fmt.Errorf("poster ffmpeg: %w (%s)", err, string(out))
	}
	if err := os.Rename(tmp, dest); err != nil {
		return "", err
	}
	logger.Infof("SKWD/Poster", "Poster %s (cap %d)", dest, cap)
	return dest, nil
}

package screenshot

import (
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"

	"matus/internal/hyprland"
)

// ErrCancelled is returned when the user cancels interactive slurp selection.
var ErrCancelled = errors.New("selection cancelled")

// MonitorGeometry describes a Hyprland monitor's global logical position,
// physical pixel dimensions, and scale factor.
type MonitorGeometry struct {
	Name      string  `json:"name"`
	X         int     `json:"x"`
	Y         int     `json:"y"`
	Width     int     `json:"width"`
	Height    int     `json:"height"`
	Scale     float64 `json:"scale"`
	Transform int     `json:"transform"`
	Focused   bool    `json:"focused"`
}

func (m MonitorGeometry) logicalSize() (float64, float64) {
	scale := m.Scale
	if scale <= 0 {
		scale = 1
	}
	w, h := float64(m.Width), float64(m.Height)
	if m.Transform%2 == 1 {
		w, h = h, w
	}
	return w / scale, h / scale
}

// ParseSlurpGeometry parses slurp's default "<x>,<y> <w>x<h>" output.
func ParseSlurpGeometry(raw string) (x, y, w, h int, err error) {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return 0, 0, 0, 0, errors.New("empty slurp output")
	}
	posPart, sizePart, ok := strings.Cut(trimmed, " ")
	if !ok {
		return 0, 0, 0, 0, fmt.Errorf("invalid slurp geometry %q", trimmed)
	}
	xStr, yStr, ok := strings.Cut(posPart, ",")
	if !ok {
		return 0, 0, 0, 0, fmt.Errorf("invalid slurp position %q", posPart)
	}
	wStr, hStr, ok := strings.Cut(sizePart, "x")
	if !ok {
		return 0, 0, 0, 0, fmt.Errorf("invalid slurp size %q", sizePart)
	}
	x, err = strconv.Atoi(xStr)
	if err != nil {
		return 0, 0, 0, 0, fmt.Errorf("invalid slurp x %q: %w", xStr, err)
	}
	y, err = strconv.Atoi(yStr)
	if err != nil {
		return 0, 0, 0, 0, fmt.Errorf("invalid slurp y %q: %w", yStr, err)
	}
	w, err = strconv.Atoi(wStr)
	if err != nil {
		return 0, 0, 0, 0, fmt.Errorf("invalid slurp width %q: %w", wStr, err)
	}
	h, err = strconv.Atoi(hStr)
	if err != nil {
		return 0, 0, 0, 0, fmt.Errorf("invalid slurp height %q: %w", hStr, err)
	}
	if w <= 0 || h <= 0 {
		return 0, 0, 0, 0, fmt.Errorf("non-positive slurp dimensions %dx%d", w, h)
	}
	return x, y, w, h, nil
}

// RunSlurp invokes slurp interactively and returns the selected global logical rectangle.
func RunSlurp() (x, y, w, h int, err error) {
	cmd := exec.Command("slurp")
	out, err := cmd.Output()
	if err != nil {
		var exitErr *exec.ExitError
		if errors.As(err, &exitErr) && exitErr.ExitCode() == 1 {
			return 0, 0, 0, 0, ErrCancelled
		}
		return 0, 0, 0, 0, fmt.Errorf("slurp failed: %w", err)
	}
	return ParseSlurpGeometry(string(out))
}

// QueryHyprlandMonitors fetches monitor geometries via Hyprland's native Unix
// socket (`j/monitors`), falling back to `hyprctl monitors -j` only when
// HYPRLAND_INSTANCE_SIGNATURE is unset.
func QueryHyprlandMonitors() ([]MonitorGeometry, error) {
	out, err := hyprland.Query("j/monitors")
	if errors.Is(err, hyprland.ErrNoSignature) {
		out, err = exec.Command("hyprctl", "monitors", "-j").Output()
		if err != nil {
			return nil, fmt.Errorf("hyprctl monitors -j: %w", err)
		}
	} else if err != nil {
		return nil, fmt.Errorf("hyprland j/monitors: %w", err)
	}
	var monitors []MonitorGeometry
	if err := json.Unmarshal(out, &monitors); err != nil {
		return nil, fmt.Errorf("parse hyprland monitors: %w", err)
	}
	return monitors, nil
}

// FocusedMonitorName returns the name of the focused monitor, or the first monitor if none is marked focused.
func FocusedMonitorName(monitors []MonitorGeometry) string {
	for _, m := range monitors {
		if m.Focused {
			return m.Name
		}
	}
	if len(monitors) > 0 {
		return monitors[0].Name
	}
	return ""
}

// MapGlobalRegion maps a global logical rectangle (from slurp) onto the best-matching
// monitor and converts it into output-local physical pixels for wlr_screencopy.
func MapGlobalRegion(x, y, w, h int, monitors []MonitorGeometry) (monitor string, localX, localY, localW, localH int, err error) {
	if len(monitors) == 0 {
		return "", 0, 0, 0, 0, errors.New("no monitors available")
	}
	if w <= 0 || h <= 0 {
		return "", 0, 0, 0, 0, fmt.Errorf("invalid region size %dx%d", w, h)
	}

	rx1, ry1 := float64(x), float64(y)
	rx2, ry2 := rx1+float64(w), ry1+float64(h)

	var best *MonitorGeometry
	bestArea := -1.0
	var bestIX1, bestIY1, bestIX2, bestIY2 float64

	for i := range monitors {
		m := &monitors[i]
		lw, lh := m.logicalSize()
		mx1, my1 := float64(m.X), float64(m.Y)
		mx2, my2 := mx1+lw, my1+lh

		ix1 := math.Max(rx1, mx1)
		iy1 := math.Max(ry1, my1)
		ix2 := math.Min(rx2, mx2)
		iy2 := math.Min(ry2, my2)

		if ix2 <= ix1 || iy2 <= iy1 {
			continue
		}
		area := (ix2 - ix1) * (iy2 - iy1)
		if area > bestArea {
			bestArea = area
			best = m
			bestIX1, bestIY1, bestIX2, bestIY2 = ix1, iy1, ix2, iy2
		}
	}

	if best == nil {
		return "", 0, 0, 0, 0, fmt.Errorf("region %d,%d %dx%d does not intersect any monitor", x, y, w, h)
	}

	scale := best.Scale
	if scale <= 0 {
		scale = 1
	}

	localX = int(math.Round((bestIX1 - float64(best.X)) * scale))
	localY = int(math.Round((bestIY1 - float64(best.Y)) * scale))
	localW = max(1, int(math.Round((bestIX2-bestIX1)*scale)))
	localH = max(1, int(math.Round((bestIY2-bestIY1)*scale)))

	return best.Name, localX, localY, localW, localH, nil
}

// DefaultSwappyConfigPath returns the path to swappy's config file.
func DefaultSwappyConfigPath() string {
	if cfgDir := os.Getenv("XDG_CONFIG_HOME"); cfgDir != "" {
		return filepath.Join(cfgDir, "swappy", "config")
	}
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}
	return filepath.Join(home, ".config", "swappy", "config")
}

// EnsureSwappyConfig creates ~/Pictures/Screenshots and writes a default
// swappy config if configPath (default ~/.config/swappy/config) does not exist.
func EnsureSwappyConfig(configPath string) error {
	if configPath == "" {
		configPath = DefaultSwappyConfigPath()
	}
	if _, err := os.Stat(configPath); err == nil {
		return nil
	}

	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}
	saveDir := filepath.Join(home, "Pictures", "Screenshots")
	if err := os.MkdirAll(saveDir, 0755); err != nil {
		return err
	}
	if err := os.MkdirAll(filepath.Dir(configPath), 0755); err != nil {
		return err
	}
	content := fmt.Sprintf(`[Default]
save_dir=%s
save_filename_format=screenshot-%%Y-%%m-%%d_%%H.%%M.%%S.png
show_panel=false
line_size=5
text_size=20
text_font=sans-serif
paint_mode=brush
early_exit=false
fill_shape=false
auto_save=false
`, saveDir)
	return os.WriteFile(configPath, []byte(content), 0644)
}

// CaptureFullscreenStandalone captures the focused monitor via wlr_screencopy
// and writes to dstPath (or the snip staging file if empty).
func CaptureFullscreenStandalone(dstPath string) (*SnipDoneData, error) {
	monitors, err := QueryHyprlandMonitors()
	monName := ""
	if err == nil {
		monName = FocusedMonitorName(monitors)
	}

	svc := New(nil)
	defer svc.Close()

	return svc.SnipFullscreen(SnipFullscreenRequest{
		Monitor: monName,
		Path:    dstPath,
	})
}

// CaptureRegionStandalone maps a global logical region (from slurp) to the
// intersecting output, captures and crops via wlr_screencopy, and writes to dstPath
// (or the snip staging file if empty).
func CaptureRegionStandalone(x, y, w, h int, dstPath string) (*SnipDoneData, error) {
	monitors, err := QueryHyprlandMonitors()
	if err != nil {
		return nil, err
	}
	monName, lx, ly, lw, lh, err := MapGlobalRegion(x, y, w, h, monitors)
	if err != nil {
		return nil, err
	}

	svc := New(nil)
	defer svc.Close()

	return svc.SnipRegion(SnipRegionRequest{
		Monitor: monName,
		X:       lx,
		Y:       ly,
		Width:   lw,
		Height:  lh,
		Path:    dstPath,
	})
}

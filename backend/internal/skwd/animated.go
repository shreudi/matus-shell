package skwd

import (
	"path/filepath"
	"strings"
)

// animatedExts lists wallpaper extensions rendered as animation (video or GIF).
// Keep in sync with MatusWallpaperService.animatedExtensions
// (quickshell/Services/MatusWallpaperService.qml) — the QML picker filters by
// the same list.
var animatedExts = map[string]bool{
	".mp4":  true,
	".m4v":  true,
	".mkv":  true,
	".webm": true,
	".mov":  true,
	".avi":  true,
	".gif":  true,
}

// IsAnimated reports whether path looks like an animated (video/GIF) wallpaper
// by extension. Purely extension-based, matching the QML-side check.
func IsAnimated(path string) bool {
	return animatedExts[strings.ToLower(filepath.Ext(path))]
}

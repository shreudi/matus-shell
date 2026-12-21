package matugen

import (
	"net/url"
	"strings"
)

// CleanPath removes file:// URL scheme, unescapes percent-encoded characters,
// and removes trailing slashes. Mirrors Quickshell's MatusWallpaperService.cleanPath.
func CleanPath(path string) string {
	p := strings.TrimPrefix(path, "file://")
	if unescaped, err := url.PathUnescape(p); err == nil {
		p = unescaped
	}
	p = strings.TrimRight(p, "/")
	return p
}

package skwd

import (
	"bufio"
	"bytes"
	"io"
	"os"
	"path/filepath"
	"strings"
)

// Wire kinds of the walld wall.apply contract (wall-proto renderer::kind).
// There is no GIF kind: an animated GIF applies as "video".
// Wallpaper Engine items apply as "we".
const (
	wallKindStatic = "static"
	wallKindVideo  = "video"
	wallKindWE     = "we"
)

// IsWallpaperEngine reports whether path represents a Wallpaper Engine item.
func IsWallpaperEngine(path string) bool {
	clean := cleanPath(path)
	if clean == "" {
		return false
	}
	if strings.HasPrefix(clean, "we:") {
		return ExtractWeID(clean) != ""
	}
	if strings.Contains(filepath.ToSlash(clean), "/431960/") && ExtractWeID(clean) != "" {
		return true
	}
	if strings.HasSuffix(clean, "project.json") {
		clean = filepath.Dir(clean)
		return ExtractWeID(clean) != ""
	}
	if info, err := os.Stat(filepath.Join(clean, "project.json")); err == nil && !info.IsDir() {
		return ExtractWeID(clean) != ""
	}
	return false
}

// ExtractWeID parses the numeric workshop ID from a path or key.
func ExtractWeID(path string) string {
	clean := cleanPath(path)
	if clean == "" {
		return ""
	}
	if strings.HasPrefix(clean, "we:") {
		id := strings.TrimPrefix(clean, "we:")
		if isNumeric(id) {
			return id
		}
		return ""
	}
	if strings.HasSuffix(clean, "project.json") {
		clean = filepath.Dir(clean)
	}
	base := filepath.Base(clean)
	if isNumeric(base) {
		return base
	}
	return ""
}

func isNumeric(s string) bool {
	if s == "" {
		return false
	}
	for _, r := range s {
		if r < '0' || r > '9' {
			return false
		}
	}
	return true
}

// wallpaperType maps a wallpaper path to the wall.apply wire kind.
func wallpaperType(path string) string {
	if IsWallpaperEngine(path) {
		return wallKindWE
	}
	ext := strings.ToLower(filepath.Ext(path))
	switch {
	case videoExtensions[ext]:
		return wallKindVideo
	case ext == ".gif":
		if isAnimatedGIF(path) {
			return wallKindVideo
		}
		return wallKindStatic
	default:
		return wallKindStatic
	}
}

// isAnimatedGIF walks the GIF block structure counting image descriptors
// the same ≥2-frame rule upstream uses (paper-control animated_gif) but
// without decoding pixel data, so memory stays flat regardless of GIF size.
// Any malformed structure or EOF before a second frame means "not animated".
func isAnimatedGIF(path string) bool {
	f, err := os.Open(path)
	if err != nil {
		return false
	}
	defer func() { _ = f.Close() }()

	r := bufio.NewReader(f)
	header := make([]byte, 6)
	if _, err := io.ReadFull(r, header); err != nil || !bytes.HasPrefix(header, []byte("GIF8")) {
		return false
	}

	// Logical screen descriptor (7 bytes) + optional global color table.
	lsd := make([]byte, 7)
	if _, err := io.ReadFull(r, lsd); err != nil {
		return false
	}
	if lsd[4]&0x80 != 0 {
		if _, err := io.CopyN(io.Discard, r, int64(3*(1<<((lsd[4]&0x07)+1)))); err != nil {
			return false
		}
	}

	frames := 0
	for frames < 2 {
		block, err := r.ReadByte()
		if err != nil {
			return false
		}
		switch block {
		case 0x21: // extension: label byte, then size-prefixed sub-blocks
			if _, err := r.ReadByte(); err != nil {
				return false
			}
			for {
				size, err := r.ReadByte()
				if err != nil || size == 0 {
					break
				}
				if _, err := io.CopyN(io.Discard, r, int64(size)); err != nil {
					return false
				}
			}
		case 0x2C: // image descriptor
			frames++
			desc := make([]byte, 9)
			if _, err := io.ReadFull(r, desc); err != nil {
				return false
			}
			if desc[8]&0x80 != 0 {
				if _, err := io.CopyN(io.Discard, r, int64(3*(1<<((desc[8]&0x07)+1)))); err != nil {
					return false
				}
			}
			if _, err := r.ReadByte(); err != nil { // LZW min code size
				return false
			}
			for {
				size, err := r.ReadByte()
				if err != nil || size == 0 {
					break
				}
				if _, err := io.CopyN(io.Discard, r, int64(size)); err != nil {
					return false
				}
			}
		default: // trailer (0x3B) or malformed stream before a second frame
			return false
		}
	}
	return true
}

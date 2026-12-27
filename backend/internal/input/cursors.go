package input

import (
	"bufio"
	"context"
	"encoding/binary"
	"fmt"
	"image"
	"image/png"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"time"
	"unicode"
)

const (
	xcursorWantSize   = 48
	xcursorMaxCount   = 4096
	xcursorMaxDim     = 512
	xcursorImageChunk = 0xFFFD0002
	cursorCmdTimeout  = 3 * time.Second
)

type cursorShapeDef struct {
	shape string
	files []string
}

var cursorShapes = []cursorShapeDef{
	{shape: "default", files: []string{"default", "left_ptr"}},
	{shape: "pointer", files: []string{"pointer", "hand2", "hand1"}},
	{shape: "text", files: []string{"text", "xterm"}},
	{shape: "wait", files: []string{"wait", "watch"}},
	{shape: "move", files: []string{"move", "fleur", "all-scroll"}},
	{shape: "resize", files: []string{"nwse-resize", "size_fdiag", "bottom_right_corner"}},
	{shape: "crosshair", files: []string{"crosshair", "cross"}},
	{shape: "no", files: []string{"not-allowed", "crossed_circle"}},
}

func defaultCursorCacheDir() string {
	if xdg := os.Getenv("XDG_CACHE_HOME"); xdg != "" {
		return filepath.Join(xdg, "matushell", "cursors")
	}
	home, err := os.UserHomeDir()
	if err != nil {
		return ""
	}
	return filepath.Join(home, ".cache", "matushell", "cursors")
}

func defaultCursorRoots() []string {
	var roots []string
	if home, err := os.UserHomeDir(); err == nil {
		roots = append(roots,
			filepath.Join(home, ".icons"),
			filepath.Join(home, ".local", "share", "icons"),
		)
	}
	roots = append(roots, "/usr/local/share/icons", "/usr/share/icons")
	return roots
}

// sanitizeCursorTheme strips characters unsafe for Hyprland/GTK/Xresources config values.
func sanitizeCursorTheme(theme string) string {
	var b strings.Builder
	b.Grow(len(theme))
	for _, r := range theme {
		if unicode.IsSpace(r) || unicode.IsControl(r) {
			continue
		}
		switch r {
		case '\'', '"', '\\', '/', ';', ':', '=', '[', ']':
			continue
		default:
			b.WriteRune(r)
		}
	}
	cleaned := b.String()
	if cleaned == "" {
		return "Adwaita"
	}
	return cleaned
}

// parseXcursor extracts the image frame closest to wantSize from an Xcursor binary
// and returns it as an un-premultiplied *image.NRGBA.
func parseXcursor(data []byte, wantSize int) (*image.NRGBA, error) {
	if len(data) < 16 {
		return nil, fmt.Errorf("xcursor too short: %d bytes", len(data))
	}
	if string(data[0:4]) != "Xcur" {
		return nil, fmt.Errorf("invalid xcursor magic")
	}
	count := binary.LittleEndian.Uint32(data[12:16])
	if count > xcursorMaxCount {
		return nil, fmt.Errorf("xcursor toc count %d exceeds limit", count)
	}
	tocEnd := 16 + int(count)*12
	if tocEnd > len(data) {
		return nil, fmt.Errorf("xcursor toc truncated")
	}

	found := false
	bestDiff := 0
	var bestPos uint32
	for i := 0; i < int(count); i++ {
		off := 16 + i*12
		chunkType := binary.LittleEndian.Uint32(data[off : off+4])
		if chunkType != xcursorImageChunk {
			continue
		}
		subtype := int(binary.LittleEndian.Uint32(data[off+4 : off+8]))
		pos := binary.LittleEndian.Uint32(data[off+8 : off+12])
		diff := subtype - wantSize
		if diff < 0 {
			diff = -diff
		}
		if !found || diff < bestDiff {
			found = true
			bestDiff = diff
			bestPos = pos
		}
	}
	if !found {
		return nil, fmt.Errorf("no image chunk in xcursor")
	}

	pos := int(bestPos)
	if pos+36 > len(data) {
		return nil, fmt.Errorf("xcursor image header truncated")
	}
	w := int(binary.LittleEndian.Uint32(data[pos+16 : pos+20]))
	h := int(binary.LittleEndian.Uint32(data[pos+20 : pos+24]))
	if w <= 0 || w > xcursorMaxDim || h <= 0 || h > xcursorMaxDim {
		return nil, fmt.Errorf("invalid xcursor dimensions %dx%d", w, h)
	}

	pixelStart := pos + 36
	pixelBytes := w * h * 4
	if pixelStart+pixelBytes > len(data) {
		return nil, fmt.Errorf("xcursor pixel data truncated")
	}

	img := image.NewNRGBA(image.Rect(0, 0, w, h))
	src := data[pixelStart : pixelStart+pixelBytes]
	dst := img.Pix
	for i := 0; i < pixelBytes; i += 4 {
		b := src[i]
		g := src[i+1]
		r := src[i+2]
		a := src[i+3]
		if a == 0 {
			continue
		}
		ai := int(a)
		dst[i] = uint8(min(255, int(r)*255/ai))
		dst[i+1] = uint8(min(255, int(g)*255/ai))
		dst[i+2] = uint8(min(255, int(b)*255/ai))
		dst[i+3] = a
	}
	return img, nil
}

func readIconThemeKey(dir, key string) string {
	f, err := os.Open(filepath.Join(dir, "index.theme"))
	if err != nil {
		return ""
	}
	defer f.Close()

	inSection := false
	scanner := bufio.NewScanner(f)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") || strings.HasPrefix(line, ";") {
			continue
		}
		if strings.HasPrefix(line, "[") && strings.HasSuffix(line, "]") {
			inSection = strings.EqualFold(strings.TrimSpace(line[1:len(line)-1]), "Icon Theme")
			continue
		}
		if !inSection {
			continue
		}
		k, v, ok := strings.Cut(line, "=")
		if !ok {
			continue
		}
		if strings.TrimSpace(k) == key {
			return strings.TrimSpace(v)
		}
	}
	return ""
}

func writePNGAtomic(target string, img *image.NRGBA) error {
	dir := filepath.Dir(target)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	f, err := os.CreateTemp(dir, ".cursor-preview-*.part")
	if err != nil {
		return err
	}
	part := f.Name()
	ok := false
	defer func() {
		if !ok {
			_ = os.Remove(part)
		}
	}()
	if err := png.Encode(f, img); err != nil {
		_ = f.Close()
		return err
	}
	if err := f.Chmod(0o644); err != nil {
		_ = f.Close()
		return err
	}
	if err := f.Close(); err != nil {
		return err
	}
	if err := os.Rename(part, target); err != nil {
		return err
	}
	ok = true
	return nil
}

func extractThemeShapes(folder, themeID, cacheDir string) map[string]string {
	found := make(map[string]string)
	if cacheDir == "" {
		return found
	}
	cursorsDir := filepath.Join(folder, "cursors")
	for _, def := range cursorShapes {
		var srcPath string
		var srcInfo os.FileInfo
		for _, candidate := range def.files {
			p := filepath.Join(cursorsDir, candidate)
			info, err := os.Stat(p)
			if err == nil && !info.IsDir() {
				srcPath = p
				srcInfo = info
				break
			}
		}
		if srcPath == "" {
			continue
		}

		target := filepath.Join(cacheDir, themeID, def.shape+".png")
		if targetInfo, err := os.Stat(target); err == nil && !targetInfo.ModTime().Before(srcInfo.ModTime()) {
			found[def.shape] = target
			continue
		}

		data, err := os.ReadFile(srcPath)
		if err != nil {
			continue
		}
		img, err := parseXcursor(data, xcursorWantSize)
		if err != nil {
			continue
		}
		if err := writePNGAtomic(target, img); err != nil {
			continue
		}
		found[def.shape] = target
	}
	return found
}

// ListCursorThemes scans roots for Xcursor themes, caches 48px PNG previews in
// cacheDir, and returns the sorted list along with the fallback theme from
// any `default/index.theme` Inherits entry.
func ListCursorThemes(roots []string, cacheDir string) ([]CursorTheme, string) {
	seen := make(map[string]CursorTheme)
	defaultInherit := ""

	for _, root := range roots {
		entries, err := os.ReadDir(root)
		if err != nil {
			continue
		}
		sort.Slice(entries, func(i, j int) bool {
			return entries[i].Name() < entries[j].Name()
		})
		for _, entry := range entries {
			name := entry.Name()
			folder := filepath.Join(root, name)
			if name == "default" {
				if defaultInherit == "" {
					inherits := readIconThemeKey(folder, "Inherits")
					if first, _, _ := strings.Cut(inherits, ","); strings.TrimSpace(first) != "" {
						defaultInherit = strings.TrimSpace(first)
					}
				}
				continue
			}
			if _, exists := seen[name]; exists {
				continue
			}
			info, err := os.Stat(filepath.Join(folder, "cursors"))
			if err != nil || !info.IsDir() {
				continue
			}
			shapes := extractThemeShapes(folder, name, cacheDir)
			if _, ok := shapes["default"]; !ok {
				continue
			}
			displayName := readIconThemeKey(folder, "Name")
			if displayName == "" {
				displayName = name
			}
			displayName = strings.NewReplacer("-", " ", "_", " ").Replace(displayName)
			seen[name] = CursorTheme{
				ID:     name,
				Name:   displayName,
				Shapes: shapes,
			}
		}
	}

	themes := make([]CursorTheme, 0, len(seen))
	for _, t := range seen {
		themes = append(themes, t)
	}
	sort.Slice(themes, func(i, j int) bool {
		li := strings.ToLower(themes[i].Name)
		lj := strings.ToLower(themes[j].Name)
		if li != lj {
			return li < lj
		}
		return themes[i].ID < themes[j].ID
	})
	return themes, defaultInherit
}

func defaultThemeFromRoots(roots []string) string {
	for _, root := range roots {
		inherits := readIconThemeKey(filepath.Join(root, "default"), "Inherits")
		if first, _, _ := strings.Cut(inherits, ","); strings.TrimSpace(first) != "" {
			return strings.TrimSpace(first)
		}
	}
	return ""
}

func writeFileEnsureDir(path, content string) error {
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	tmp, err := os.CreateTemp(dir, ".matus-cursor-*.tmp")
	if err != nil {
		return err
	}
	tmpName := tmp.Name()
	ok := false
	defer func() {
		if !ok {
			_ = os.Remove(tmpName)
		}
	}()
	if _, err := tmp.WriteString(content); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Chmod(0o644); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	if err := os.Rename(tmpName, path); err != nil {
		return err
	}
	ok = true
	return nil
}

func updateXresources(path, theme string, size int) error {
	var lines []string
	if data, err := os.ReadFile(path); err == nil {
		lines = strings.Split(strings.TrimRight(string(data), "\n"), "\n")
	}
	foundTheme := false
	foundSize := false
	out := make([]string, 0, len(lines)+2)
	for _, line := range lines {
		trimmed := strings.TrimSpace(line)
		switch {
		case strings.HasPrefix(trimmed, "Xcursor.theme:"):
			if !foundTheme {
				out = append(out, "Xcursor.theme: "+theme)
				foundTheme = true
			}
		case strings.HasPrefix(trimmed, "Xcursor.size:"):
			if !foundSize {
				out = append(out, "Xcursor.size: "+strconv.Itoa(size))
				foundSize = true
			}
		default:
			if len(lines) == 1 && trimmed == "" {
				continue
			}
			out = append(out, line)
		}
	}
	if !foundTheme {
		out = append(out, "Xcursor.theme: "+theme)
	}
	if !foundSize {
		out = append(out, "Xcursor.size: "+strconv.Itoa(size))
	}
	return writeFileEnsureDir(path, strings.Join(out, "\n")+"\n")
}

func updateGTKSettings(path, theme string, size int) error {
	data, err := os.ReadFile(path)
	if err != nil {
		content := fmt.Sprintf("[Settings]\ngtk-cursor-theme-name=%s\ngtk-cursor-theme-size=%d\n", theme, size)
		return writeFileEnsureDir(path, content)
	}

	lines := strings.Split(strings.TrimRight(string(data), "\n"), "\n")
	hasSettings := false
	inSettings := false
	foundTheme := false
	foundSize := false
	out := make([]string, 0, len(lines)+3)

	flushMissing := func() {
		if !foundTheme {
			out = append(out, "gtk-cursor-theme-name="+theme)
			foundTheme = true
		}
		if !foundSize {
			out = append(out, "gtk-cursor-theme-size="+strconv.Itoa(size))
			foundSize = true
		}
	}

	for _, line := range lines {
		trimmed := strings.TrimSpace(line)
		if strings.HasPrefix(trimmed, "[") && strings.HasSuffix(trimmed, "]") {
			if inSettings {
				flushMissing()
			}
			sec := strings.TrimSpace(trimmed[1 : len(trimmed)-1])
			inSettings = sec == "Settings"
			if inSettings {
				hasSettings = true
			}
			out = append(out, line)
			continue
		}
		if inSettings {
			k, _, ok := strings.Cut(trimmed, "=")
			if ok {
				key := strings.TrimSpace(k)
				if key == "gtk-cursor-theme-name" {
					if !foundTheme {
						out = append(out, "gtk-cursor-theme-name="+theme)
						foundTheme = true
					}
					continue
				}
				if key == "gtk-cursor-theme-size" {
					if !foundSize {
						out = append(out, "gtk-cursor-theme-size="+strconv.Itoa(size))
						foundSize = true
					}
					continue
				}
			}
		}
		out = append(out, line)
	}
	if !hasSettings {
		out = append(out, "[Settings]")
		flushMissing()
	} else if inSettings {
		flushMissing()
	}
	return writeFileEnsureDir(path, strings.Join(out, "\n")+"\n")
}

// applyCursorSystemFiles writes ~/.Xresources, GTK 3/4 settings.ini, and
// ~/.local/share/icons/default/index.theme, then invokes xrdb and gsettings if available.
func applyCursorSystemFiles(home, theme string, size int, runCmd func(name string, args ...string) error) error {
	if home == "" {
		return nil
	}
	theme = sanitizeCursorTheme(theme)
	if size < 1 {
		size = 24
	}
	if runCmd == nil {
		runCmd = func(name string, args ...string) error {
			bin, err := exec.LookPath(name)
			if err != nil {
				return err
			}
			ctx, cancel := context.WithTimeout(context.Background(), cursorCmdTimeout)
			defer cancel()
			return exec.CommandContext(ctx, bin, args...).Run()
		}
	}

	xresPath := filepath.Join(home, ".Xresources")
	if err := updateXresources(xresPath, theme, size); err != nil {
		return err
	}
	_ = runCmd("xrdb", "-merge", xresPath)

	for _, gtkVer := range []string{"gtk-3.0", "gtk-4.0"} {
		gtkPath := filepath.Join(home, ".config", gtkVer, "settings.ini")
		if err := updateGTKSettings(gtkPath, theme, size); err != nil {
			return err
		}
	}

	indexContent := fmt.Sprintf("[Icon Theme]\nName=Default\nComment=Default Cursor Theme\nInherits=%s\n", theme)
	if err := writeFileEnsureDir(filepath.Join(home, ".local", "share", "icons", "default", "index.theme"), indexContent); err != nil {
		return err
	}

	_ = runCmd("gsettings", "set", "org.gnome.desktop.interface", "cursor-theme", theme)
	_ = runCmd("gsettings", "set", "org.gnome.desktop.interface", "cursor-size", strconv.Itoa(size))
	return nil
}

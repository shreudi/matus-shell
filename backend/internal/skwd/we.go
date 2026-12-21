package skwd

import (
	"encoding/json"
	"os"
	"path/filepath"
	"sort"
	"strings"
)

// WEItem describes an installed Steam Workshop Wallpaper Engine item.
type WEItem struct {
	ID          string `json:"id"`
	Title       string `json:"title"`
	Type        string `json:"type"`       // "scene" or "video"
	Path        string `json:"path"`       // absolute directory path
	File        string `json:"file"`       // relative filename from project.json
	Preview     string `json:"preview"`    // absolute path to preview image/gif/webp
	Thumb       string `json:"thumb"`      // path to skwd thumb if present
	VideoFile   string `json:"video_file"` // absolute path to video file if type is video
	Description string `json:"description"`
}

// rawProjectJSON captures the fields we extract from Wallpaper Engine project.json.
type rawProjectJSON struct {
	Title       string `json:"title"`
	Type        string `json:"type"`
	File        string `json:"file"`
	Preview     string `json:"preview"`
	Description string `json:"description"`
}

// DefaultWorkshopDir resolves the Wallpaper Engine Steam Workshop directory.
// Checks STEAM_WORKSHOP_DIR environment variable, followed by standard Steam library paths.
func DefaultWorkshopDir() string {
	if custom := os.Getenv("STEAM_WORKSHOP_DIR"); custom != "" {
		if resolved, ok := ResolveWorkshopDir(custom); ok {
			return resolved
		}
	}

	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}

	candidates := []string{
		filepath.Join(home, ".steam", "steam", "steamapps", "workshop", "content", "431960"),
		filepath.Join(home, ".local", "share", "Steam", "steamapps", "workshop", "content", "431960"),
		filepath.Join(home, ".steam", "debian-installation", "steamapps", "workshop", "content", "431960"),
		filepath.Join(home, ".var", "app", "com.valvesoftware.Steam", ".local", "share", "Steam", "steamapps", "workshop", "content", "431960"),
	}

	for _, dir := range candidates {
		if info, err := os.Stat(dir); err == nil && info.IsDir() {
			return dir
		}
	}

	return filepath.Join(home, ".steam", "steam", "steamapps", "workshop", "content", "431960")
}

// ResolveWorkshopDir validates and resolves a Wallpaper Engine workshop content directory.
// Every Wallpaper Engine workshop path must contain "steamapps/workshop/content/431960".
// It accepts either the exact 431960 directory, a path containing it, or a Steam library root containing that path.
func ResolveWorkshopDir(path string) (string, bool) {
	clean := filepath.Clean(strings.TrimSpace(path))
	if clean == "" || clean == "." {
		return "", false
	}

	slash := filepath.ToSlash(clean)
	const weSubpath = "steamapps/workshop/content/431960"

	// 1. Direct match or subpath match: path contains steamapps/workshop/content/431960
	if idx := strings.Index(slash, weSubpath); idx != -1 {
		resolved := filepath.Clean(clean[:idx+len(weSubpath)])
		if info, err := os.Stat(resolved); err == nil && info.IsDir() {
			return resolved, true
		}
	}

	// 2. Library root: path is a parent directory (e.g. an external drive SteamLibrary)
	cand := filepath.Join(clean, "steamapps", "workshop", "content", "431960")
	if info, err := os.Stat(cand); err == nil && info.IsDir() {
		return cand, true
	}

	return "", false
}

// WEProjectType reads the Wallpaper Engine project type ("scene" or "video")
// from an item directory's project.json; empty when unreadable or unknown.
func WEProjectType(itemDir string) string {
	data, err := os.ReadFile(filepath.Join(itemDir, "project.json"))
	if err != nil {
		return ""
	}
	var proj rawProjectJSON
	if err := json.Unmarshal(data, &proj); err != nil {
		return ""
	}
	switch strings.ToLower(strings.TrimSpace(proj.Type)) {
	case "scene", "video":
		return strings.ToLower(strings.TrimSpace(proj.Type))
	default:
		return ""
	}
}

// ScanWEItems scans the workshop content directory for installed Wallpaper Engine items.
func ScanWEItems(workshopDir string) []WEItem {
	if workshopDir == "" {
		workshopDir = DefaultWorkshopDir()
	}

	entries, err := os.ReadDir(workshopDir)
	if err != nil {
		return make([]WEItem, 0)
	}

	home, _ := os.UserHomeDir()
	skwdThumbDir := filepath.Join(home, ".cache", "skwd-wall-v2", "we-thumbs")

	items := make([]WEItem, 0, len(entries))

	for _, entry := range entries {
		if !isNumeric(entry.Name()) {
			continue
		}

		itemDir := filepath.Join(workshopDir, entry.Name())
		info, err := os.Stat(itemDir)
		if err != nil || !info.IsDir() {
			continue
		}

		projectPath := filepath.Join(itemDir, "project.json")

		data, err := os.ReadFile(projectPath)
		if err != nil {
			continue
		}

		var proj rawProjectJSON
		if err := json.Unmarshal(data, &proj); err != nil {
			continue
		}

		id := entry.Name()
		title := strings.TrimSpace(proj.Title)
		if title == "" {
			title = id
		}

		projType := strings.ToLower(strings.TrimSpace(proj.Type))
		if projType != "video" && projType != "scene" {
			continue
		}

		// Locate preview image
		previewPath := ""
		if proj.Preview != "" {
			if candidate := safeItemJoin(itemDir, proj.Preview); candidate != "" && fileNonEmpty(candidate) {
				previewPath = candidate
			}
		}

		// Fallback preview detection if project.json preview missing
		if previewPath == "" {
			for _, ext := range []string{"preview.gif", "preview.jpg", "preview.png", "preview.webp"} {
				if candidate := safeItemJoin(itemDir, ext); candidate != "" && fileNonEmpty(candidate) {
					previewPath = candidate
					break
				}
			}
		}

		// Check skwd-wall-v2 cached thumb
		thumbPath := ""
		if skwdThumbDir != "" {
			candidate := filepath.Join(skwdThumbDir, id+".webp")
			if fileNonEmpty(candidate) {
				thumbPath = candidate
			}
		}

		// If preview was still not found, fall back to skwd thumb
		if previewPath == "" && thumbPath != "" {
			previewPath = thumbPath
		}

		videoFile := ""
		if projType == "video" && proj.File != "" {
			if candVideo := safeItemJoin(itemDir, proj.File); candVideo != "" && fileNonEmpty(candVideo) {
				videoFile = candVideo
			}
		}

		items = append(items, WEItem{
			ID:          id,
			Title:       title,
			Type:        projType,
			Path:        itemDir,
			File:        proj.File,
			Preview:     previewPath,
			Thumb:       thumbPath,
			VideoFile:   videoFile,
			Description: proj.Description,
		})
	}

	sort.Slice(items, func(i, j int) bool {
		return strings.ToLower(items[i].Title) < strings.ToLower(items[j].Title)
	})

	return items
}

// SafeItemJoin ensures rel path does not escape base directory, resolving any symlinks.
func SafeItemJoin(base, rel string) string {
	if rel == "" || filepath.IsAbs(rel) {
		return ""
	}
	realBase, err := filepath.EvalSymlinks(base)
	if err != nil {
		realBase = filepath.Clean(base)
	}
	joined := filepath.Clean(filepath.Join(realBase, rel))
	realTarget, err := filepath.EvalSymlinks(joined)
	if err != nil {
		return ""
	}
	relPath, err := filepath.Rel(realBase, realTarget)
	if err != nil || strings.HasPrefix(relPath, "..") || relPath == "." {
		return ""
	}
	return realTarget
}

var safeItemJoin = SafeItemJoin

// FileNonEmpty reports whether path exists, is a regular file, and has non-zero size.
func FileNonEmpty(path string) bool {
	info, err := os.Stat(path)
	return err == nil && info.Mode().IsRegular() && info.Size() > 0
}

var fileNonEmpty = FileNonEmpty

// ResolveWEPreview finds a valid preview image for a Wallpaper Engine item.
func ResolveWEPreview(clean string, customWorkshopDir ...string) string {
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}

	workshopDir := ""
	if len(customWorkshopDir) > 0 && customWorkshopDir[0] != "" {
		if resolved, ok := ResolveWorkshopDir(customWorkshopDir[0]); ok {
			workshopDir = resolved
		}
	}
	if workshopDir == "" {
		if cfg, err := readMatusConfig(); err == nil && cfg.Wallpaper.WeWorkshopDir != "" {
			if resolved, ok := ResolveWorkshopDir(cfg.Wallpaper.WeWorkshopDir); ok {
				workshopDir = resolved
			}
		}
	}
	if workshopDir == "" {
		workshopDir = DefaultWorkshopDir()
	}

	if strings.HasPrefix(clean, "we:") {
		id := strings.TrimPrefix(clean, "we:")
		thumb := filepath.Join(home, ".cache", "skwd-wall-v2", "we-thumbs", id+".webp")
		if FileNonEmpty(thumb) {
			return thumb
		}
		clean = filepath.Join(workshopDir, id)
	}

	if strings.HasSuffix(clean, "project.json") {
		clean = filepath.Dir(clean)
	}

	// Try skwd-wall-v2 cached thumb by workshop id first
	id := filepath.Base(clean)
	thumb := filepath.Join(home, ".cache", "skwd-wall-v2", "we-thumbs", id+".webp")
	if FileNonEmpty(thumb) {
		return thumb
	}

	projectPath := filepath.Join(clean, "project.json")
	if data, err := os.ReadFile(projectPath); err == nil {
		var proj rawProjectJSON
		if err := json.Unmarshal(data, &proj); err == nil && proj.Preview != "" {
			if cand := SafeItemJoin(clean, proj.Preview); cand != "" && FileNonEmpty(cand) {
				return cand
			}
		}
	}

	for _, ext := range []string{"preview.gif", "preview.jpg", "preview.png", "preview.webp"} {
		if cand := SafeItemJoin(clean, ext); cand != "" && FileNonEmpty(cand) {
			return cand
		}
	}

	return ""
}

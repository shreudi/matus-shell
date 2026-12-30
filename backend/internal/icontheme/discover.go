package icontheme

import (
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"unicode"
)

const (
	minUniqueIcons = 4
	maxSamples     = 4
	maxShowcase    = 8
)

var skipThemes = map[string]struct{}{
	"hicolor": {},
	"default": {},
	"locolor": {},
}

var imageExts = map[string]struct{}{
	".svg": {},
	".png": {},
	".xpm": {},
}

type showcaseSlot struct {
	label      string
	candidates []string
}

var showcaseSlots = []showcaseSlot{
	{label: "Terminal", candidates: []string{"utilities-terminal", "Alacritty", "kitty", "org.gnome.Terminal", "konsole", "foot"}},
	{label: "Browser", candidates: []string{"firefox", "org.mozilla.firefox", "zen-browser", "chromium", "web-browser", "google-chrome"}},
	{label: "Code", candidates: []string{"vscodium", "codium", "code", "visual-studio-code", "nvim", "accessories-text-editor"}},
	{label: "Files", candidates: []string{"system-file-manager", "thunar", "org.gnome.Nautilus", "dolphin", "folder", "folder-home"}},
	{label: "Settings", candidates: []string{"preferences-system", "system-settings"}},
	{label: "Chat", candidates: []string{"discord", "vesktop", "telegram", "org.telegram.desktop", "slack", "internet-chat"}},
	{label: "Games", candidates: []string{"steam", "lutris", "heroic", "applications-games"}},
	{label: "Media", candidates: []string{"spotify", "spotify-client", "vlc", "mpv", "multimedia-audio-player", "audio-x-generic"}},
}

var cardSlots = [][]string{
	{"utilities-terminal", "Alacritty", "kitty", "konsole", "computer", "drive-harddisk"},
	{"firefox", "zen-browser", "chromium", "web-browser", "network-workgroup", "text-x-generic"},
	{"vscodium", "code", "steam", "accessories-text-editor", "audio-x-generic", "video-x-generic"},
	{"system-file-manager", "thunar", "dolphin", "folder", "user-home", "preferences-system"},
}

type themeMeta struct {
	name        string
	comment     string
	inherits    []string
	directories []string
	sections    map[string]map[string]string
}

type dirRank struct {
	sym      int
	cat      int
	sizeRank int
	relDir   string
}

type appPathEntry struct {
	stem string
	path string
}

func readThemeMeta(folder string, allowHidden bool) *themeMeta {
	indexPath := filepath.Join(folder, "index.theme")
	info, err := os.Stat(indexPath)
	if err != nil || info.IsDir() {
		return nil
	}
	sections, err := parseINI(indexPath)
	if err != nil {
		return nil
	}
	sec, ok := sections["Icon Theme"]
	if !ok {
		return nil
	}
	if !allowHidden && strings.EqualFold(sec["Hidden"], "true") {
		return nil
	}
	dirs := splitCSV(sec["Directories"])
	if len(dirs) == 0 {
		return nil
	}
	name := sec["Name"]
	if name == "" {
		base := filepath.Base(folder)
		name = strings.NewReplacer("-", " ", "_", " ").Replace(base)
	}
	return &themeMeta{
		name:        name,
		comment:     sec["Comment"],
		inherits:    splitCSV(sec["Inherits"]),
		directories: dirs,
		sections:    sections,
	}
}

func rankDirectory(sections map[string]map[string]string, relDir string) dirRank {
	low := strings.ToLower(relDir)
	isSym := strings.Contains(low, "symbolic")
	isApp := strings.Contains(low, "apps") || strings.Contains(low, "applications")
	isPlace := strings.Contains(low, "places")
	isCat := strings.Contains(low, "categories")

	size := 0
	kind := ""
	if sec, ok := sections[relDir]; ok {
		kind = strings.ToLower(sec["Type"])
		if n, err := strconv.Atoi(sec["Size"]); err == nil {
			size = n
		}
	}

	isScalable := kind == "scalable" || strings.Contains(low, "scalable")
	catRank := 3
	switch {
	case isApp:
		catRank = 0
	case isPlace:
		catRank = 1
	case isCat:
		catRank = 2
	}

	var sizeRank int
	switch {
	case isScalable:
		sizeRank = 0
	case size >= 48 && size <= 128:
		diff := size - 64
		if diff < 0 {
			diff = -diff
		}
		sizeRank = 1 + diff
	case size > 128:
		sizeRank = 50 + (size - 128)
	case size >= 24:
		sizeRank = 100 + (48 - size)
	default:
		sizeRank = 200 + (24 - size)
	}

	symRank := 0
	if isSym {
		symRank = 1
	}
	return dirRank{
		sym:      symRank,
		cat:      catRank,
		sizeRank: sizeRank,
		relDir:   relDir,
	}
}

func indexThemeIcons(folder string, meta *themeMeta, appsOnly bool) (map[string]string, []appPathEntry) {
	ranked := make([]string, len(meta.directories))
	copy(ranked, meta.directories)
	sort.SliceStable(ranked, func(i, j int) bool {
		a := rankDirectory(meta.sections, ranked[i])
		b := rankDirectory(meta.sections, ranked[j])
		if a.sym != b.sym {
			return a.sym < b.sym
		}
		if a.cat != b.cat {
			return a.cat < b.cat
		}
		if a.sizeRank != b.sizeRank {
			return a.sizeRank < b.sizeRank
		}
		return a.relDir < b.relDir
	})

	icons := make(map[string]string)
	var appPaths []appPathEntry
	seenAppStems := make(map[string]struct{})

	for _, relDir := range ranked {
		low := strings.ToLower(relDir)
		isSym := strings.Contains(low, "symbolic")
		isApp := strings.Contains(low, "apps") || strings.Contains(low, "applications")
		if appsOnly {
			if isSym {
				continue
			}
			if !strings.Contains(low, "apps") &&
				!strings.Contains(low, "applications") &&
				!strings.Contains(low, "categories") &&
				!strings.Contains(low, "places") &&
				!strings.Contains(low, "devices") {
				continue
			}
		}

		sub := filepath.Join(folder, relDir)
		entries, err := os.ReadDir(sub)
		if err != nil {
			continue
		}
		sort.Slice(entries, func(i, j int) bool {
			return entries[i].Name() < entries[j].Name()
		})

		for _, entry := range entries {
			name := entry.Name()
			ext := strings.ToLower(filepath.Ext(name))
			if _, ok := imageExts[ext]; !ok {
				continue
			}
			fullPath := filepath.Join(sub, name)
			// Follow symlinks safely; skip broken links and subdirectories.
			info, err := os.Stat(fullPath)
			if err != nil || info.IsDir() {
				continue
			}
			stem := name[:len(name)-len(ext)]
			if appsOnly && strings.HasSuffix(stem, "-symbolic") {
				continue
			}
			if _, exists := icons[stem]; !exists {
				icons[stem] = fullPath
				lowStem := strings.ToLower(stem)
				if _, exists := icons[lowStem]; !exists {
					icons[lowStem] = fullPath
				}
			}
			if isApp && !isSym && !strings.HasSuffix(stem, "-symbolic") {
				if _, seen := seenAppStems[stem]; !seen {
					seenAppStems[stem] = struct{}{}
					appPaths = append(appPaths, appPathEntry{stem: stem, path: fullPath})
				}
			}
		}
	}

	return icons, appPaths
}

func lookupAny(icons map[string]string, candidates []string) string {
	for _, name := range candidates {
		if hit, ok := icons[name]; ok {
			return hit
		}
		if hit, ok := icons[strings.ToLower(name)]; ok {
			return hit
		}
	}
	return ""
}

func prettyAppLabel(stem string) string {
	short := stem
	if idx := strings.LastIndex(short, "."); idx >= 0 && idx+1 < len(short) {
		short = short[idx+1:]
	}
	low := strings.ToLower(short)
	for _, prefix := range []string{
		"accessories-", "preferences-", "system-",
		"applications-", "utilities-", "multimedia-", "internet-",
	} {
		if strings.HasPrefix(low, prefix) {
			short = short[len(prefix):]
			break
		}
	}
	short = strings.TrimSpace(strings.NewReplacer("-", " ", "_", " ").Replace(short))
	if short == "" {
		return "App"
	}
	words := strings.Fields(short)
	for i, w := range words {
		runes := []rune(strings.ToLower(w))
		if len(runes) > 0 {
			runes[0] = unicode.ToUpper(runes[0])
		}
		words[i] = string(runes)
	}
	label := strings.Join(words, " ")
	if len(label) > 14 {
		label = label[:14]
	}
	return label
}

func pickPreviews(icons map[string]string, appPaths []appPathEntry) ([]string, []ShowcaseItem) {
	samples := make([]string, 0, maxSamples)
	usedSamples := make(map[string]struct{})

	for _, candidates := range cardSlots {
		if p := lookupAny(icons, candidates); p != "" {
			if _, used := usedSamples[p]; !used {
				samples = append(samples, p)
				usedSamples[p] = struct{}{}
			}
		}
	}
	for _, ap := range appPaths {
		if len(samples) >= maxSamples {
			break
		}
		if _, used := usedSamples[ap.path]; !used {
			samples = append(samples, ap.path)
			usedSamples[ap.path] = struct{}{}
		}
	}
	if len(samples) < maxSamples {
		stems := make([]string, 0, len(icons))
		for stem := range icons {
			stems = append(stems, stem)
		}
		sort.Strings(stems)
		seenPrefix := make(map[string]struct{})
		for _, stem := range stems {
			if len(samples) >= maxSamples {
				break
			}
			if strings.HasSuffix(stem, "-symbolic") {
				continue
			}
			p := icons[stem]
			if _, used := usedSamples[p]; used {
				continue
			}
			prefix, _, _ := strings.Cut(stem, "-")
			if _, seen := seenPrefix[prefix]; seen {
				continue
			}
			seenPrefix[prefix] = struct{}{}
			samples = append(samples, p)
			usedSamples[p] = struct{}{}
		}
	}

	showcase := make([]ShowcaseItem, 0, maxShowcase)
	usedShow := make(map[string]struct{})

	for _, slot := range showcaseSlots {
		if len(showcase) >= maxShowcase {
			break
		}
		if p := lookupAny(icons, slot.candidates); p != "" {
			if _, used := usedShow[p]; !used {
				showcase = append(showcase, ShowcaseItem{Label: slot.label, Path: p})
				usedShow[p] = struct{}{}
			}
		}
	}
	for _, ap := range appPaths {
		if len(showcase) >= maxShowcase {
			break
		}
		if _, used := usedShow[ap.path]; !used {
			showcase = append(showcase, ShowcaseItem{
				Label: prettyAppLabel(ap.stem),
				Path:  ap.path,
			})
			usedShow[ap.path] = struct{}{}
		}
	}

	return samples, showcase
}

// List scans the configured icon roots and returns discovered themes, active system theme,
// and whether Matushell's matugen setup manages GTK/Qt icon themes.
func (s *Service) List() ListPayload {
	active := s.detectSystemTheme()
	found := make(map[string]Theme)

	for _, root := range s.backend.IconRoots {
		entries, err := os.ReadDir(root)
		if err != nil {
			continue
		}
		sort.Slice(entries, func(i, j int) bool {
			return strings.ToLower(entries[i].Name()) < strings.ToLower(entries[j].Name())
		})

		for _, entry := range entries {
			tid := entry.Name()
			if _, exists := found[tid]; exists {
				continue
			}
			if _, skip := skipThemes[strings.ToLower(tid)]; skip {
				continue
			}
			folder := filepath.Join(root, tid)
			info, err := os.Stat(folder)
			if err != nil || !info.IsDir() {
				continue
			}
			meta := readThemeMeta(folder, tid == active)
			if meta == nil {
				continue
			}
			icons, appPaths := indexThemeIcons(folder, meta, false)
			unique := make(map[string]struct{}, len(icons))
			for _, p := range icons {
				unique[p] = struct{}{}
			}
			if len(unique) < minUniqueIcons {
				continue
			}
			samples, showcase := pickPreviews(icons, appPaths)
			if len(samples) == 0 {
				continue
			}
			found[tid] = Theme{
				ID:       tid,
				Name:     meta.name,
				Comment:  meta.comment,
				Count:    len(unique),
				Samples:  samples,
				Showcase: showcase,
			}
		}
	}

	themes := make([]Theme, 0, len(found))
	for _, t := range found {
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

	return ListPayload{
		SystemTheme:    active,
		MatugenManaged: s.IsMatugenManaged(),
		Themes:         themes,
	}
}

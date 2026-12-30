package icontheme

import (
	"bufio"
	"context"
	"encoding/json"
	"fmt"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
	"unicode"

	"matus/internal/logger"
	"matus/internal/server"
)

const (
	cmdTimeout      = 3 * time.Second
	maxInheritDepth = 8
	minUniqueIcons  = 4
	maxSamples      = 4
	maxShowcase     = 8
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

// Backend abstracts filesystem paths, environment lookup, and command execution for testing.
type Backend struct {
	HomeDir        string
	ConfigDir      string
	CacheDir       string
	QtEngineConfig string
	IconRoots      []string
	GetEnv         func(key string) string
	RunCmd         func(name string, args ...string) error
	RunOutput      func(name string, args ...string) (string, error)
}

func defaultBackend() Backend {
	home, _ := os.UserHomeDir()
	dataHome := os.Getenv("XDG_DATA_HOME")
	if dataHome == "" && home != "" {
		dataHome = filepath.Join(home, ".local", "share")
	}
	configDir := os.Getenv("XDG_CONFIG_HOME")
	if configDir == "" && home != "" {
		configDir = filepath.Join(home, ".config")
	}
	cacheDir := os.Getenv("XDG_CACHE_HOME")
	if cacheDir == "" && home != "" {
		cacheDir = filepath.Join(home, ".cache")
	}
	qtEngineCfg := os.Getenv("QTENGINE_CONFIG")
	if qtEngineCfg == "" && configDir != "" {
		qtEngineCfg = filepath.Join(configDir, "qtengine", "config.json")
	}

	var roots []string
	if dataHome != "" {
		roots = append(roots, filepath.Join(dataHome, "icons"))
	}
	if home != "" {
		roots = append(roots, filepath.Join(home, ".icons"))
	}
	roots = append(roots, "/usr/local/share/icons", "/usr/share/icons")

	return Backend{
		HomeDir:        home,
		ConfigDir:      configDir,
		CacheDir:       cacheDir,
		QtEngineConfig: qtEngineCfg,
		IconRoots:      roots,
		GetEnv:         os.Getenv,
		RunCmd:         defaultRunCmd,
		RunOutput:      defaultRunOutput,
	}
}

func defaultRunCmd(name string, args ...string) error {
	bin, err := exec.LookPath(name)
	if err != nil {
		return err
	}
	ctx, cancel := context.WithTimeout(context.Background(), cmdTimeout)
	defer cancel()
	return exec.CommandContext(ctx, bin, args...).Run()
}

func defaultRunOutput(name string, args ...string) (string, error) {
	bin, err := exec.LookPath(name)
	if err != nil {
		return "", err
	}
	ctx, cancel := context.WithTimeout(context.Background(), cmdTimeout)
	defer cancel()
	out, err := exec.CommandContext(ctx, bin, args...).Output()
	if err != nil {
		return "", err
	}
	return string(out), nil
}

// Service manages Freedesktop icon theme discovery, resolution, and application
// over the daemon IPC socket.
type Service struct {
	srv     *server.Server
	backend Backend
	mu      sync.Mutex
}

// New creates the icon theme service and registers its IPC handlers.
func New(srv *server.Server) *Service {
	return newWithBackend(srv, defaultBackend())
}

func newWithBackend(srv *server.Server, b Backend) *Service {
	if b.GetEnv == nil {
		b.GetEnv = os.Getenv
	}
	if b.RunCmd == nil {
		b.RunCmd = defaultRunCmd
	}
	if b.RunOutput == nil {
		b.RunOutput = defaultRunOutput
	}
	if b.QtEngineConfig == "" && b.ConfigDir != "" {
		b.QtEngineConfig = filepath.Join(b.ConfigDir, "qtengine", "config.json")
	}

	s := &Service{
		srv:     srv,
		backend: b,
	}

	if srv != nil {
		srv.RegisterHandler("icon_theme_list", s.handleList)
		srv.RegisterHandler("icon_theme_resolve", s.handleResolve)
		srv.RegisterHandler("icon_theme_apply", s.handleApply)
	}

	return s
}

// Close releases resources held by the service.
func (s *Service) Close() {}

func (s *Service) handleList(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		payload := s.List()
		if err := s.srv.ReplyWithID(client, reqID, "icon_theme_list", payload); err != nil {
			logger.Warnf("IconTheme", "icon_theme_list reply failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleResolve(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	var req ResolveRequest
	if len(raw) > 0 {
		if err := json.Unmarshal(raw, &req); err != nil {
			return fmt.Errorf("invalid icon_theme_resolve payload: %w", err)
		}
	}
	s.srv.Go(func() {
		icons := s.Resolve(req.Theme)
		if err := s.srv.ReplyWithID(client, reqID, "icon_theme_resolve", ResolvePayload{
			Theme: req.Theme,
			Icons: icons,
		}); err != nil {
			logger.Warnf("IconTheme", "icon_theme_resolve reply failed: %v", err)
		}
	})
	return nil
}

func (s *Service) handleApply(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	var req ApplyRequest
	if len(raw) > 0 {
		if err := json.Unmarshal(raw, &req); err != nil {
			return fmt.Errorf("invalid icon_theme_apply payload: %w", err)
		}
	}
	s.srv.Go(func() {
		res := s.Apply(req.Theme, req.IsDark)
		if err := s.srv.ReplyWithID(client, reqID, "icon_theme_apply", res); err != nil {
			logger.Warnf("IconTheme", "icon_theme_apply reply failed: %v", err)
		}
	})
	return nil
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

func parseINI(path string) (map[string]map[string]string, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()

	sections := make(map[string]map[string]string)
	current := ""
	scanner := bufio.NewScanner(f)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") || strings.HasPrefix(line, ";") {
			continue
		}
		if strings.HasPrefix(line, "[") && strings.HasSuffix(line, "]") {
			current = strings.TrimSpace(line[1 : len(line)-1])
			if _, ok := sections[current]; !ok {
				sections[current] = make(map[string]string)
			}
			continue
		}
		if current == "" {
			continue
		}
		k, v, ok := strings.Cut(line, "=")
		if !ok {
			continue
		}
		key := strings.TrimSpace(k)
		if _, exists := sections[current][key]; !exists {
			sections[current][key] = strings.TrimSpace(v)
		}
	}
	return sections, scanner.Err()
}

func splitCSV(raw string) []string {
	var out []string
	for _, part := range strings.Split(raw, ",") {
		trimmed := strings.TrimSpace(part)
		if trimmed != "" {
			out = append(out, trimmed)
		}
	}
	return out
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

func (s *Service) findThemeFolder(themeID string) string {
	if themeID == "" {
		return ""
	}
	for _, root := range s.backend.IconRoots {
		candidate := filepath.Join(root, themeID)
		info, err := os.Stat(candidate)
		if err != nil || !info.IsDir() {
			continue
		}
		idxInfo, err := os.Stat(filepath.Join(candidate, "index.theme"))
		if err == nil && !idxInfo.IsDir() {
			return candidate
		}
	}
	return ""
}

func (s *Service) detectSystemTheme() string {
	if env := strings.TrimSpace(s.backend.GetEnv("QS_ICON_THEME")); env != "" {
		return env
	}

	if s.backend.QtEngineConfig != "" {
		if data, err := os.ReadFile(s.backend.QtEngineConfig); err == nil {
			var cfg struct {
				Theme struct {
					IconTheme string `json:"iconTheme"`
				} `json:"theme"`
			}
			if json.Unmarshal(data, &cfg) == nil {
				if t := strings.TrimSpace(cfg.Theme.IconTheme); t != "" {
					return t
				}
			}
		}
	}

	if s.backend.ConfigDir != "" {
		for _, ver := range []string{"gtk-3.0", "gtk-4.0"} {
			iniPath := filepath.Join(s.backend.ConfigDir, ver, "settings.ini")
			if sections, err := parseINI(iniPath); err == nil {
				if val := strings.TrimSpace(sections["Settings"]["gtk-icon-theme-name"]); val != "" {
					return val
				}
			}
		}
	}

	if out, err := s.backend.RunOutput("gsettings", "get", "org.gnome.desktop.interface", "icon-theme"); err == nil {
		trimmed := strings.Trim(strings.TrimSpace(out), "'\"")
		if trimmed != "" {
			return trimmed
		}
	}

	return "Adwaita"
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

// Resolve walks themeID and its Inherits chain (up to 8 levels) returning a map
// of icon stem (and lowercase stem) to absolute file path.
func (s *Service) Resolve(themeID string) map[string]string {
	merged := make(map[string]string)
	visited := make(map[string]struct{})
	queue := []string{strings.TrimSpace(themeID)}

	for len(queue) > 0 && len(visited) < maxInheritDepth {
		tid := queue[0]
		queue = queue[1:]
		if tid == "" {
			continue
		}
		if _, seen := visited[tid]; seen {
			continue
		}
		if _, skip := skipThemes[strings.ToLower(tid)]; skip {
			continue
		}
		visited[tid] = struct{}{}

		folder := s.findThemeFolder(tid)
		if folder == "" {
			continue
		}
		meta := readThemeMeta(folder, true)
		if meta == nil {
			continue
		}
		icons, _ := indexThemeIcons(folder, meta, true)
		for k, v := range icons {
			if _, exists := merged[k]; !exists {
				merged[k] = v
			}
		}
		for _, parent := range meta.inherits {
			if _, seen := visited[parent]; seen {
				continue
			}
			if _, skip := skipThemes[strings.ToLower(parent)]; skip {
				continue
			}
			queue = append(queue, parent)
		}
	}

	return merged
}

// ResolveVariant resolves the dark/light sibling of themeID if installed.
// An empty themeID falls back to Papirus-Dark / Papirus-Light.
func (s *Service) ResolveVariant(themeID string, isDark bool) string {
	themeID = strings.TrimSpace(themeID)
	if themeID == "" {
		if isDark {
			return "Papirus-Dark"
		}
		return "Papirus-Light"
	}

	type suffixPair struct {
		dark  string
		light string
	}
	pairs := []suffixPair{
		{dark: "-Dark", light: "-Light"},
		{dark: "-dark", light: "-light"},
	}

	for _, p := range pairs {
		if strings.HasSuffix(themeID, p.dark) {
			if isDark {
				return themeID
			}
			candidate := strings.TrimSuffix(themeID, p.dark) + p.light
			if s.findThemeFolder(candidate) != "" {
				return candidate
			}
			return themeID
		}
		if strings.HasSuffix(themeID, p.light) {
			if !isDark {
				return themeID
			}
			candidate := strings.TrimSuffix(themeID, p.light) + p.dark
			if s.findThemeFolder(candidate) != "" {
				return candidate
			}
			return themeID
		}
	}

	return themeID
}

// IsMatugenManaged reports whether Matushell's matugen integration is active.
func (s *Service) IsMatugenManaged() bool {
	if s.backend.ConfigDir == "" {
		return false
	}
	configPath := filepath.Join(s.backend.ConfigDir, "matugen", "config.toml")
	if data, err := os.ReadFile(configPath); err == nil {
		content := string(data)
		if strings.Contains(content, "apply-gtk.sh") || strings.Contains(content, "qtengine") {
			return true
		}
	}
	scriptPath := filepath.Join(s.backend.ConfigDir, "matugen", "scripts", "apply-gtk.sh")
	if info, err := os.Stat(scriptPath); err == nil && !info.IsDir() {
		return true
	}
	return false
}

func (s *Service) stateFilePath() string {
	if s.backend.CacheDir == "" {
		return ""
	}
	return filepath.Join(s.backend.CacheDir, "matushell", "icon-theme")
}

// Apply resolves the dark/light variant for themeID and, when matugen manages
// icon theming, persists the configured theme and updates gsettings, GTK 3/4,
// and qtengine configuration atomically.
func (s *Service) Apply(themeID string, isDark bool) ApplyResult {
	s.mu.Lock()
	defer s.mu.Unlock()

	themeID = strings.TrimSpace(themeID)
	applied := s.ResolveVariant(themeID, isDark)
	managed := s.IsMatugenManaged()

	if !managed {
		return ApplyResult{
			AppliedTheme:   applied,
			MatugenManaged: false,
		}
	}

	if statePath := s.stateFilePath(); statePath != "" {
		if themeID == "" {
			if err := os.Remove(statePath); err != nil && !os.IsNotExist(err) {
				logger.Warnf("IconTheme", "failed to remove icon-theme state %s: %v", statePath, err)
			}
		} else {
			if err := writeFileAtomic(statePath, []byte(themeID+"\n"), 0o644); err != nil {
				logger.Warnf("IconTheme", "failed to persist icon-theme state %s: %v", statePath, err)
			}
		}
	}

	if err := s.backend.RunCmd("gsettings", "set", "org.gnome.desktop.interface", "icon-theme", applied); err != nil {
		logger.Debugf("IconTheme", "gsettings icon-theme apply skipped: %v", err)
	}

	if s.backend.ConfigDir != "" {
		for _, ver := range []string{"gtk-3.0", "gtk-4.0"} {
			iniPath := filepath.Join(s.backend.ConfigDir, ver, "settings.ini")
			if err := updateINIKey(iniPath, "Settings", "gtk-icon-theme-name", applied, true); err != nil {
				logger.Warnf("IconTheme", "failed to update %s: %v", iniPath, err)
			}
		}
	}

	if s.backend.QtEngineConfig != "" {
		if err := updateQtEngineConfig(s.backend.QtEngineConfig, applied); err != nil {
			logger.Warnf("IconTheme", "failed to update qtengine config: %v", err)
		}
	}

	return ApplyResult{
		AppliedTheme:   applied,
		MatugenManaged: true,
	}
}

func writeFileAtomic(path string, content []byte, perm os.FileMode) error {
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	tmp, err := os.CreateTemp(dir, ".matus-icontheme-*.tmp")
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
	if _, err := tmp.Write(content); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Chmod(perm); err != nil {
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

func updateINIKey(path, section, key, value string, createIfMissing bool) error {
	data, err := os.ReadFile(path)
	if err != nil {
		if !os.IsNotExist(err) || !createIfMissing {
			return nil
		}
		content := fmt.Sprintf("[%s]\n%s=%s\n", section, key, value)
		return writeFileAtomic(path, []byte(content), 0o644)
	}

	trimmedContent := strings.TrimRight(string(data), "\n")
	var lines []string
	if trimmedContent != "" {
		lines = strings.Split(trimmedContent, "\n")
	}

	secHdr := "[" + section + "]"
	inSec := false
	foundSec := false
	written := false
	out := make([]string, 0, len(lines)+3)

	for _, line := range lines {
		stripped := strings.TrimSpace(line)
		if strings.HasPrefix(stripped, "[") && strings.HasSuffix(stripped, "]") {
			if inSec && !written {
				out = append(out, key+"="+value)
				written = true
			}
			inSec = stripped == secHdr
			if inSec {
				foundSec = true
			}
			out = append(out, line)
			continue
		}
		if inSec {
			if k, _, ok := strings.Cut(stripped, "="); ok && strings.TrimSpace(k) == key {
				if !written {
					out = append(out, key+"="+value)
					written = true
				}
				continue
			}
		}
		out = append(out, line)
	}

	if !foundSec {
		if len(out) > 0 && strings.TrimSpace(out[len(out)-1]) != "" {
			out = append(out, "")
		}
		out = append(out, secHdr, key+"="+value)
	} else if inSec && !written {
		out = append(out, key+"="+value)
	}

	return writeFileAtomic(path, []byte(strings.Join(out, "\n")+"\n"), 0o644)
}

func updateQtEngineConfig(cfgPath, themeID string) error {
	info, err := os.Lstat(cfgPath)
	if err != nil {
		if os.IsNotExist(err) {
			return nil
		}
		return err
	}
	target := cfgPath
	if info.Mode()&os.ModeSymlink != 0 {
		resolved, err := filepath.EvalSymlinks(cfgPath)
		if err != nil {
			return err
		}
		target = resolved
		info, err = os.Stat(target)
		if err != nil {
			return err
		}
	}
	data, err := os.ReadFile(target)
	if err != nil {
		return err
	}
	var root map[string]any
	if err := json.Unmarshal(data, &root); err != nil {
		return err
	}
	if root == nil {
		root = make(map[string]any)
	}
	themeObj, ok := root["theme"].(map[string]any)
	if !ok || themeObj == nil {
		themeObj = make(map[string]any)
		root["theme"] = themeObj
	}
	themeObj["iconTheme"] = themeID
	encoded, err := json.MarshalIndent(root, "", "  ")
	if err != nil {
		return err
	}
	encoded = append(encoded, '\n')
	return writeFileAtomic(target, encoded, info.Mode().Perm())
}

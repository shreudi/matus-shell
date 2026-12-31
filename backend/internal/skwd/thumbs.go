package skwd

import (
	"context"
	"encoding/json"
	"fmt"
	"io/fs"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strings"
	"sync/atomic"
	"time"

	"matus/internal/logger"
	"matus/internal/server"
)

const defaultScanDebounce = 100 * time.Millisecond

var stillScanExts = map[string]bool{
	".jpg":  true,
	".jpeg": true,
	".png":  true,
	".webp": true,
	".avif": true,
}

func isScannableMedia(name string) bool {
	ext := strings.ToLower(filepath.Ext(name))
	return stillScanExts[ext] || animatedExts[ext]
}

func newlyAddedFolders(prev, next []string) []string {
	existing := make(map[string]struct{}, len(prev))
	for _, f := range prev {
		if clean := cleanPath(f); clean != "" {
			existing[clean] = struct{}{}
		}
	}
	seen := make(map[string]struct{}, len(next))
	var added []string
	for _, f := range next {
		clean := cleanPath(f)
		if clean == "" {
			continue
		}
		if _, ok := existing[clean]; ok {
			continue
		}
		if _, ok := seen[clean]; ok {
			continue
		}
		seen[clean] = struct{}{}
		added = append(added, clean)
	}
	return added
}

func collectMediaFiles(folders []string) []string {
	seen := make(map[string]struct{})
	var files []string
	for _, folder := range folders {
		_ = filepath.WalkDir(folder, func(p string, d fs.DirEntry, err error) error {
			if err != nil || d.IsDir() {
				return nil
			}
			if !isScannableMedia(d.Name()) {
				return nil
			}
			clean := cleanPath(p)
			if clean == "" {
				return nil
			}
			if _, ok := seen[clean]; ok {
				return nil
			}
			seen[clean] = struct{}{}
			files = append(files, clean)
			return nil
		})
	}
	sort.Strings(files)
	return files
}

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

// primaryWallpaperDir returns skwd-wall-v2's configured paths.wallpaper
// directory, falling back to ~/Pictures/Wallpapers (walld default).
func primaryWallpaperDir() string {
	configDir := os.Getenv("XDG_CONFIG_HOME")
	if configDir == "" {
		home, err := os.UserHomeDir()
		if err != nil {
			home = os.Getenv("HOME")
		}
		configDir = filepath.Join(home, ".config")
	}
	cfgPath := filepath.Join(configDir, "skwd-wall-v2", "config.json")
	if data, err := os.ReadFile(cfgPath); err == nil {
		var cfg struct {
			Paths struct {
				Wallpaper string `json:"wallpaper"`
			} `json:"paths"`
		}
		if err := json.Unmarshal(data, &cfg); err == nil {
			if clean := cleanPath(cfg.Paths.Wallpaper); clean != "" {
				return clean
			}
		}
	}
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}
	return filepath.Join(home, "Pictures", "Wallpapers")
}

// ResolveThumbPaths recomputes the expected skwd thumb paths for a file.
// Files under the primary paths.wallpaper folder use library-relative naming;
// files under extra library.folders use upstream source-<hex> hashing.
// Returns "" when the file is outside the library (scan rejects it, so no
// thumb will exist).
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
	var name string
	primary := primaryWallpaperDir()
	if best == primary || strings.HasPrefix(abs, primary+"/") {
		rel := strings.TrimPrefix(strings.TrimPrefix(abs, primary), "/")
		name = ThumbName(rel)
	} else {
		name = sourceThumbName(abs)
	}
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

// TriggerScanForPaths runs a delta scan for files. skwd-wall-scan writes
// wall.sqlite and thumbnail caches directly, so it works both standalone
// (parallax mode, no wall.sock) and while walld is running (reports scan_done
// over wall.sock).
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

type thumbEntry struct {
	thumb   string
	thumbSM string
}

type wallListItem struct {
	Key       string `json:"key"`
	Path      string `json:"path"`
	VideoFile string `json:"video_file"`
	Thumb     string `json:"thumb"`
	ThumbSM   string `json:"thumb_sm"`
}

func (it wallListItem) resolvedPath() string {
	if clean := cleanPath(it.Path); clean != "" {
		return clean
	}
	if clean := cleanPath(it.VideoFile); clean != "" {
		return clean
	}
	if idx := strings.IndexByte(it.Key, ':'); idx != -1 {
		rest := it.Key[idx+1:]
		if filepath.IsAbs(rest) {
			return cleanPath(rest)
		}
	}
	return ""
}

func parseWallList(raw json.RawMessage) ([]wallListItem, error) {
	trimmed := strings.TrimSpace(string(raw))
	if trimmed == "" || trimmed == "null" {
		return nil, nil
	}
	if strings.HasPrefix(trimmed, "[") {
		var items []wallListItem
		if err := json.Unmarshal(raw, &items); err != nil {
			return nil, err
		}
		return items, nil
	}
	var wrapper struct {
		Wallpapers []wallListItem `json:"wallpapers"`
		Items      []wallListItem `json:"items"`
	}
	if err := json.Unmarshal(raw, &wrapper); err != nil {
		return nil, err
	}
	if len(wrapper.Wallpapers) > 0 {
		return wrapper.Wallpapers, nil
	}
	return wrapper.Items, nil
}

func (s *Service) lookupThumb(clean string) (thumbEntry, bool) {
	s.thumbMu.RLock()
	entry, ok := s.thumbIndex[clean]
	s.thumbMu.RUnlock()
	return entry, ok
}

func (s *Service) lookupThumbOnDisk(clean string) (thumb, thumbSM string) {
	entry, ok := s.lookupThumb(clean)
	if !ok {
		return "", ""
	}
	if entry.thumb != "" && FileNonEmpty(entry.thumb) {
		thumb = entry.thumb
	}
	if entry.thumbSM != "" && FileNonEmpty(entry.thumbSM) {
		thumbSM = entry.thumbSM
	}
	return thumb, thumbSM
}

func (s *Service) snapshotThumbs() map[string]string {
	s.thumbMu.RLock()
	out := make(map[string]string, len(s.thumbIndex))
	for path, entry := range s.thumbIndex {
		if entry.thumb != "" {
			out[path] = entry.thumb
		} else if entry.thumbSM != "" {
			out[path] = entry.thumbSM
		}
	}
	s.thumbMu.RUnlock()
	return out
}

func (s *Service) broadcastThumbReady(clean, thumb, thumbSM string) {
	if s.srv == nil || clean == "" {
		return
	}
	payload := map[string]any{"path": clean}
	if thumb != "" {
		payload["thumb"] = thumb
	}
	if thumbSM != "" {
		payload["thumb_sm"] = thumbSM
	}
	s.srv.Broadcast("thumb_ready", payload)
}

func (s *Service) hasScanInFlight() bool {
	s.scanMu.Lock()
	inFlight := len(s.scanInFlight) > 0
	s.scanMu.Unlock()
	return inFlight
}

func (s *Service) handleWalldScanDone(raw json.RawMessage) {
	s.scanDoneSeq.Add(1)
	var ev struct {
		Count *int `json:"count"`
	}
	_ = json.Unmarshal(raw, &ev)
	if ev.Count != nil && *ev.Count <= 0 && !s.hasScanInFlight() {
		return
	}
	go func() {
		if err := s.refreshThumbIndex(); err != nil {
			logger.Debugf("SKWD", "scan_done wall.list refresh failed: %v", err)
		}
	}()
}

// refreshThumbIndex performs a single-flight wall.list refresh. Concurrent
// callers coalesce into at most one follow-up pass instead of issuing N
// parallel wall.list RPCs.
func (s *Service) refreshThumbIndex() error {
	if s.client == nil || !s.client.IsConnected() {
		return ErrNotConnected
	}

	waitCh := make(chan error, 1)
	s.refreshMu.Lock()
	if s.refreshRunning {
		s.refreshAgain = true
		s.refreshWaiters = append(s.refreshWaiters, waitCh)
		s.refreshMu.Unlock()
		return <-waitCh
	}
	s.refreshRunning = true
	s.refreshWaiters = append(s.refreshWaiters, waitCh)
	s.refreshMu.Unlock()

	var lastErr error
	for {
		lastErr = s.doRefreshThumbIndex()

		s.refreshMu.Lock()
		if s.refreshAgain {
			s.refreshAgain = false
			s.refreshMu.Unlock()
			continue
		}
		waiters := s.refreshWaiters
		s.refreshWaiters = nil
		s.refreshRunning = false
		s.refreshMu.Unlock()

		for _, ch := range waiters {
			ch <- lastErr
			close(ch)
		}
		return lastErr
	}
}

func (s *Service) doRefreshThumbIndex() error {
	if s.client == nil || !s.client.IsConnected() {
		return ErrNotConnected
	}
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	raw, err := s.client.Call(ctx, "wall.list", map[string]any{})
	if err != nil {
		return err
	}
	items, err := parseWallList(raw)
	if err != nil {
		return err
	}

	newIndex := make(map[string]thumbEntry, len(items))
	newKeys := make(map[string]string, len(items))
	for _, it := range items {
		clean := it.resolvedPath()
		if clean == "" {
			continue
		}
		if it.Key != "" {
			newKeys[it.Key] = clean
		}
		t := cleanPath(it.Thumb)
		tsm := cleanPath(it.ThumbSM)
		if t != "" || tsm != "" {
			newIndex[clean] = thumbEntry{thumb: t, thumbSM: tsm}
		}
	}

	s.thumbMu.Lock()
	prevIndex := s.thumbIndex
	s.thumbIndex = newIndex
	s.thumbKeyToPath = newKeys
	s.thumbMu.Unlock()

	for path, entry := range newIndex {
		prev, existed := prevIndex[path]
		if !existed || prev.thumb != entry.thumb || prev.thumbSM != entry.thumbSM {
			s.broadcastThumbReady(path, entry.thumb, entry.thumbSM)
		}
	}

	if s.srv != nil {
		s.srv.Broadcast("skwd_thumb_index", map[string]any{"thumbs": s.snapshotThumbs()})
	}
	return nil
}

func (s *Service) handleWalldThumbnailUpdated(raw json.RawMessage) {
	var ev struct {
		Key   string `json:"key"`
		Thumb string `json:"thumb"`
	}
	if err := json.Unmarshal(raw, &ev); err != nil {
		return
	}
	thumb := cleanPath(ev.Thumb)

	var clean string
	var entry thumbEntry
	var found bool
	if ev.Key != "" {
		s.thumbMu.Lock()
		if p, ok := s.thumbKeyToPath[ev.Key]; ok && p != "" {
			clean = p
			entry = s.thumbIndex[clean]
			if thumb != "" {
				entry.thumb = thumb
				if s.thumbIndex == nil {
					s.thumbIndex = make(map[string]thumbEntry)
				}
				s.thumbIndex[clean] = entry
			}
			found = true
		}
		s.thumbMu.Unlock()
	}

	if found && (entry.thumb != "" || entry.thumbSM != "") {
		s.broadcastThumbReady(clean, entry.thumb, entry.thumbSM)
		return
	}
	go func() {
		if err := s.refreshThumbIndex(); err != nil {
			logger.Debugf("SKWD", "thumbnail_updated wall.list refresh failed: %v", err)
		}
	}()
}

// ResolveThumbSM returns the 240 thumb path when it exists on disk,
// consulting the wall.list index before falling back to relative-path naming.
func (s *Service) ResolveThumbSM(path string) string {
	clean := cleanPath(path)
	if clean == "" {
		return ""
	}
	if _, thumbSM := s.lookupThumbOnDisk(clean); thumbSM != "" {
		return thumbSM
	}
	return ResolveThumbSM(clean)
}

// waitThumbForIndex polls for a usable thumbnail (from wall.list index or
// legacy relative-path naming) after triggering a delta scan.
func (s *Service) waitThumbForIndex(clean string) (thumb, thumbSM string) {
	deadline := time.Now().Add(10 * time.Second)
	lastRefresh := time.Time{}
	for {
		if t, tsm := s.lookupThumbOnDisk(clean); t != "" || tsm != "" {
			return t, tsm
		}
		legacyThumb, legacyThumbSM, _ := ResolveThumbPaths(clean)
		if legacyThumb != "" && FileNonEmpty(legacyThumb) {
			thumb = legacyThumb
		}
		if legacyThumbSM != "" && FileNonEmpty(legacyThumbSM) {
			thumbSM = legacyThumbSM
		}
		if thumb != "" || thumbSM != "" {
			return thumb, thumbSM
		}
		if time.Now().After(deadline) {
			return "", ""
		}
		if s.client != nil && s.client.IsConnected() && time.Since(lastRefresh) >= 400*time.Millisecond {
			lastRefresh = time.Now()
			_ = s.refreshThumbIndex()
			if t, tsm := s.lookupThumbOnDisk(clean); t != "" || tsm != "" {
				return t, tsm
			}
		}
		time.Sleep(100 * time.Millisecond)
	}
}

// ensureAnimatedSource guarantees a skwd thumbs-sm frame exists for animated
// sources — matugen cannot read video/gif files. For stills the original is
// readable, so missing thumbs-sm is not fatal. When walld is down (or the
// scan times out), fall back to the local poster frame (ffmpeg frame 0) so
// the parallax path — which never runs walld — keeps working.
func (s *Service) ensureAnimatedSource(clean string) bool {
	if !IsAnimated(clean) || s.ResolveThumbSM(clean) != "" {
		return true
	}
	if err := TriggerScanForPaths([]string{clean}); err != nil {
		logger.Warnf("SKWD", "walld scan unavailable for %s, falling back to local poster: %v", clean, err)
	} else if _, tsm := s.waitThumbForIndex(clean); tsm != "" {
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
	if thumb := s.ResolveThumbSM(clean); thumb != "" {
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

func (s *Service) swapSyncedFolders(next []string) []string {
	s.syncedFoldersMu.Lock()
	defer s.syncedFoldersMu.Unlock()
	var prev []string
	if s.syncedFoldersSet {
		prev = s.syncedFolders
	} else {
		prev = LibraryFolders()
	}
	s.syncedFolders = append([]string(nil), next...)
	s.syncedFoldersSet = true
	return prev
}

func (s *Service) refreshConnectedIndex(logLabel string) {
	if s.client == nil || !s.client.IsConnected() {
		return
	}
	if err := s.refreshThumbIndex(); err != nil {
		logger.Debugf("SKWD", "%s wall.list refresh failed: %v", logLabel, err)
	}
}

func (s *Service) broadcastLegacyThumb(clean string) bool {
	legacyThumb, legacyThumbSM, _ := ResolveThumbPaths(clean)
	if legacyThumbSM == "" || !FileNonEmpty(legacyThumbSM) {
		return false
	}
	t := ""
	if legacyThumb != "" && FileNonEmpty(legacyThumb) {
		t = legacyThumb
	}
	s.broadcastThumbReady(clean, t, legacyThumbSM)
	return true
}

func (s *Service) runScanAndRefresh(paths []string, logLabel string, trackInFlight bool) error {
	if trackInFlight {
		s.scanMu.Lock()
		if s.scanInFlight == nil {
			s.scanInFlight = make(map[string]struct{})
		}
		for _, p := range paths {
			s.scanInFlight[p] = struct{}{}
		}
		s.scanMu.Unlock()
		defer func() {
			s.scanMu.Lock()
			for _, p := range paths {
				delete(s.scanInFlight, p)
			}
			s.scanMu.Unlock()
		}()
	}

	if s.quit != nil {
		select {
		case <-s.quit:
			return context.Canceled
		default:
		}
	}

	seqBefore := s.scanDoneSeq.Load()
	if err := s.runScan(paths); err != nil {
		logger.Warnf("SKWD", "%s failed (%d paths): %v", logLabel, len(paths), err)
		return err
	}
	if s.client != nil && s.client.IsConnected() {
		if s.scanDoneSeq.Load() == seqBefore {
			if err := s.refreshThumbIndex(); err != nil {
				logger.Debugf("SKWD", "%s wall.list refresh failed: %v", logLabel, err)
			}
		}
		for _, clean := range paths {
			if _, ok := s.lookupThumb(clean); !ok {
				s.broadcastLegacyThumb(clean)
			}
		}
		return nil
	}
	for _, clean := range paths {
		s.broadcastLegacyThumb(clean)
	}
	return nil
}

// handleSyncFolders immediately writes library.folders to skwd-wall-v2/config.json
// without waiting for QML's debounced config write, proactively scans newly
// added folders, and refreshes wall.list if walld is connected.
func (s *Service) handleSyncFolders(client net.Conn, raw []byte) error {
	rawCopy := append([]byte(nil), raw...)
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		var req struct {
			Folders []string `json:"folders"`
		}
		_ = json.Unmarshal(rawCopy, &req)
		prevFolders := s.swapSyncedFolders(req.Folders)
		ensureSkwdConfig(s.supervisor.batteryMode(), req.Folders)

		if len(req.Folders) > 0 {
			if added := newlyAddedFolders(prevFolders, req.Folders); len(added) > 0 {
				if files := collectMediaFiles(added); len(files) > 0 {
					s.srv.Go(func() {
						_ = s.runScanAndRefresh(files, "proactive folder scan", true)
					})
				}
			}
		}

		s.refreshConnectedIndex("skwd_sync_folders")
		_ = s.srv.ReplyWithID(client, reqID, "skwd_sync_folders_reply", map[string]any{
			"ok": true,
		})
	})
	return nil
}

// handleThumbIndex returns the cached cleanPath -> thumbPath map from wall.list,
// refreshing from walld when connected.
func (s *Service) handleThumbIndex(client net.Conn, raw []byte) error {
	reqID := server.RequestID(raw)
	s.srv.Go(func() {
		s.refreshConnectedIndex("skwd_thumb_index")
		_ = s.srv.ReplyWithID(client, reqID, "skwd_thumb_index_reply", map[string]any{
			"ok":     true,
			"thumbs": s.snapshotThumbs(),
		})
	})
	return nil
}

func (s *Service) scanDebounceDuration() time.Duration {
	if s.scanDebounce > 0 {
		return s.scanDebounce
	}
	return defaultScanDebounce
}

func (s *Service) runScan(paths []string) error {
	if s.scanFn != nil {
		return s.scanFn(paths)
	}
	return TriggerScanForPaths(paths)
}

func (s *Service) stopScanTimer() {
	s.scanMu.Lock()
	if s.scanTimer != nil {
		s.scanTimer.Stop()
		s.scanTimer = nil
	}
	clear(s.scanPending)
	s.scanMu.Unlock()
}

// enqueueThumbScan adds a path to the coalescing scan queue if it is not
// already pending or in flight, and resets the debounce timer.
func (s *Service) enqueueThumbScan(clean string) bool {
	s.scanMu.Lock()
	defer s.scanMu.Unlock()
	if s.scanPending == nil {
		s.scanPending = make(map[string]struct{})
	}
	if s.scanInFlight == nil {
		s.scanInFlight = make(map[string]struct{})
	}
	if _, ok := s.scanPending[clean]; ok {
		return false
	}
	if _, ok := s.scanInFlight[clean]; ok {
		return false
	}
	s.scanPending[clean] = struct{}{}
	if s.scanTimer != nil {
		s.scanTimer.Stop()
	}
	s.scanTimer = time.AfterFunc(s.scanDebounceDuration(), func() {
		s.flushScanBatch()
	})
	return true
}

func (s *Service) flushScanBatch() {
	s.scanMu.Lock()
	if len(s.scanPending) == 0 {
		s.scanTimer = nil
		s.scanMu.Unlock()
		return
	}
	batch := make([]string, 0, len(s.scanPending))
	for p := range s.scanPending {
		batch = append(batch, p)
		s.scanInFlight[p] = struct{}{}
	}
	sort.Strings(batch)
	clear(s.scanPending)
	s.scanTimer = nil
	s.scanMu.Unlock()

	defer func() {
		s.scanMu.Lock()
		for _, p := range batch {
			delete(s.scanInFlight, p)
		}
		s.scanMu.Unlock()
		if s.srv != nil {
			s.srv.Broadcast("thumb_scan_done", map[string]any{
				"paths": batch,
			})
		}
	}()

	// Keep skwd-wall-v2/config.json in sync so newly added folders are scan-visible.
	if s.supervisor != nil {
		EnsureSkwdConfig(s.supervisor.batteryMode())
	}
	_ = s.runScanAndRefresh(batch, "ensure_thumb batch scan", false)
}

// handleEnsureThumb queues a coalesced skwd delta scan and broadcasts
// thumb_ready once the thumbnail is confirmed on disk (preferring wall.list).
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
		if t, tsm := s.lookupThumbOnDisk(clean); t != "" || tsm != "" {
			s.broadcastThumbReady(clean, t, tsm)
			return
		}
		if s.broadcastLegacyThumb(clean) {
			return
		}
		s.enqueueThumbScan(clean)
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
	if clean == "" || !IsAnimated(clean) {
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

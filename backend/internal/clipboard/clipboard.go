package clipboard

import (
	"bufio"
	"bytes"
	"context"
	"crypto/md5"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"sync"
	"time"
	"unicode/utf8"

	"matus/internal/logger"
	"matus/internal/server"
)

func runtimePath(subpaths ...string) string {
	base := os.Getenv("XDG_RUNTIME_DIR")
	if base == "" {
		// Matches the QML fallback (ClipboardView.qml clipImageDir); see
		// screenshot.DefaultSnipDir for why there is no uid suffix.
		base = "/tmp"
	}
	elem := append([]string{base, "matushell"}, subpaths...)
	return filepath.Join(elem...)
}

func statePath(subpaths ...string) string {
	base := os.Getenv("XDG_STATE_HOME")
	if base == "" {
		home, err := os.UserHomeDir()
		if err != nil || home == "" {
			base = "/tmp"
		} else {
			base = filepath.Join(home, ".local", "state")
		}
	}
	elem := append([]string{base, "matushell"}, subpaths...)
	return filepath.Join(elem...)
}

func getClipDir() string      { return runtimePath("clipboard-notif") }
func getClipImageDir() string { return runtimePath("cliphist-image") }
func getLastHashFile() string { return runtimePath("clipboard-notif", ".last_hash") }
func getStateFile() string    { return statePath("clipboard.json") }
func getPinDir() string       { return statePath("clipboard-pins") }

const (
	maxClips = 10
	// Bounds for subprocess output held/streamed by this package: a
	// pathological cliphist store must not grow daemon RSS without limit.
	maxCliphistListBytes = 16 << 20
	maxClipImageBytes    = 64 << 20
	maxDecodedTextBytes  = 12000
	ownCopyWindow        = 3 * time.Second
)

var (
	dimRegex  = regexp.MustCompile(`(\d+)x(\d+)`)
	typeRegex = regexp.MustCompile(`(?i)\b(png|jpg|jpeg|gif|webp)\b`)
	sizeRegex = regexp.MustCompile(`(?i)\bbinary data\s+(\d+(?:\.\d+)?\s*(?:B|KiB|MiB|GiB|KB|MB|GB))\b`)
)

// Service supervises the Wayland clipboard watchers and daemon clipboard handlers.
type Service struct {
	srv            *server.Server
	cmd            *exec.Cmd
	changeCmd      *exec.Cmd
	activeWindowFn func() string
	mu             sync.Mutex
	saveMu         sync.Mutex

	times        map[int]EntryMeta
	pins         []PinnedEntry
	lastSeenID   int
	ownCopyUntil time.Time
	ownCopyAppID string
	ownCopyPinID string
}

// New creates and starts the clipboard watcher service and registers IPC handlers.
// activeWindowFn is queried when a new external copy is detected; it may be nil.
func New(srv *server.Server, activeWindowFn func() string) *Service {
	s := &Service{
		srv:            srv,
		activeWindowFn: activeWindowFn,
		times:          map[int]EntryMeta{},
		pins:           []PinnedEntry{},
	}

	_ = os.MkdirAll(getClipDir(), 0700)
	_ = os.MkdirAll(getClipImageDir(), 0700)
	_ = os.MkdirAll(getPinDir(), 0700)

	s.loadState()
	s.registerHandlers()

	if _, err := exec.LookPath("wl-paste"); err != nil {
		logger.Infof("Clipboard", "wl-paste not found in PATH, clipboard watchers disabled")
		return s
	}

	s.seedInitialHash()
	s.seedInitialID()
	s.startWatcher()
	s.startChangeWatcher()

	return s
}

// Close stops the clipboard watcher child processes.
func (s *Service) Close() {
	s.mu.Lock()
	defer s.mu.Unlock()

	if s.cmd != nil && s.cmd.Process != nil {
		_ = s.cmd.Process.Kill()
		s.cmd = nil
	}
	if s.changeCmd != nil && s.changeCmd.Process != nil {
		_ = s.changeCmd.Process.Kill()
		s.changeCmd = nil
	}
}

func (s *Service) ensureCollectionsLocked() {
	if s.times == nil {
		s.times = map[int]EntryMeta{}
	}
	if s.pins == nil {
		s.pins = []PinnedEntry{}
	}
}

func (s *Service) loadState() {
	data, err := os.ReadFile(getStateFile())
	if err != nil {
		return
	}
	var st PersistedState
	if err := json.Unmarshal(data, &st); err != nil {
		logger.Warnf("Clipboard", "Failed to parse %s: %v", getStateFile(), err)
		return
	}
	s.mu.Lock()
	if st.Times != nil {
		s.times = st.Times
	} else {
		s.times = map[int]EntryMeta{}
	}
	if st.Pins != nil {
		s.pins = st.Pins
	} else {
		s.pins = []PinnedEntry{}
	}
	s.mu.Unlock()
}

func (s *Service) saveState() error {
	s.mu.Lock()
	s.ensureCollectionsLocked()
	timesCopy := make(map[int]EntryMeta, len(s.times))
	for k, v := range s.times {
		timesCopy[k] = v
	}
	pinsCopy := make([]PinnedEntry, len(s.pins))
	copy(pinsCopy, s.pins)
	s.mu.Unlock()

	data, err := json.Marshal(PersistedState{
		Times: timesCopy,
		Pins:  pinsCopy,
	})
	if err != nil {
		return err
	}

	s.saveMu.Lock()
	defer s.saveMu.Unlock()

	stateFile := getStateFile()
	dir := filepath.Dir(stateFile)
	if err := os.MkdirAll(dir, 0700); err != nil {
		return err
	}
	tmp := fmt.Sprintf("%s.tmp.%d.%d", stateFile, os.Getpid(), time.Now().UnixNano())
	if err := os.WriteFile(tmp, data, 0600); err != nil {
		return err
	}
	if err := os.Rename(tmp, stateFile); err != nil {
		_ = os.Remove(tmp)
		return err
	}
	return nil
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("get_clipboard_history", func(client net.Conn, raw []byte) error {
		s.srv.Go(func() {
			resp, err := s.GetHistory()
			if err != nil {
				logger.Warnf("Clipboard", "get_clipboard_history error: %v", err)
			}
			_ = s.srv.Reply(client, "clipboard_history", resp)
		})
		return nil
	})

	s.srv.RegisterHandler("copy_clipboard_entry", func(client net.Conn, raw []byte) error {
		var req CopyClipboardEntryRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			if err := s.CopyEntry(req.ID, req.PinID, req.IsImage, req.ImageType); err != nil {
				logger.Errorf("Clipboard", "Failed to copy entry (id=%d pinId=%s): %v", req.ID, req.PinID, err)
			}
		})
		return nil
	})

	s.srv.RegisterHandler("delete_clipboard_entry", func(client net.Conn, raw []byte) error {
		var req DeleteClipboardEntryRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			if err := s.DeleteEntry(req.ID, req.PinID); err != nil {
				logger.Errorf("Clipboard", "Failed to delete entry (id=%d pinId=%s): %v", req.ID, req.PinID, err)
			}
		})
		return nil
	})

	s.srv.RegisterHandler("pin_clipboard_entry", func(client net.Conn, raw []byte) error {
		var req PinClipboardEntryRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			pins, err := s.PinEntry(req.ID)
			if err != nil {
				logger.Errorf("Clipboard", "Failed to pin entry %d: %v", req.ID, err)
				return
			}
			_ = s.srv.Reply(client, "clipboard_pins_updated", ClipboardPinsUpdatedResponse{Pins: pins})
		})
		return nil
	})

	s.srv.RegisterHandler("unpin_clipboard_entry", func(client net.Conn, raw []byte) error {
		var req UnpinClipboardEntryRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			pins, err := s.UnpinEntry(req.PinID)
			if err != nil {
				logger.Errorf("Clipboard", "Failed to unpin entry %s: %v", req.PinID, err)
				return
			}
			_ = s.srv.Reply(client, "clipboard_pins_updated", ClipboardPinsUpdatedResponse{Pins: pins})
		})
		return nil
	})

	s.srv.RegisterHandler("wipe_clipboard", func(client net.Conn, raw []byte) error {
		s.srv.Go(func() {
			if err := s.Wipe(); err != nil {
				logger.Errorf("Clipboard", "Failed to wipe clipboard: %v", err)
			}
		})
		return nil
	})

	s.srv.RegisterHandler("decode_clipboard_text", func(client net.Conn, raw []byte) error {
		var req DecodeClipboardTextRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			resp, err := s.DecodeText(req.ID, req.PinID)
			if err != nil {
				logger.Warnf("Clipboard", "Failed to decode text entry (id=%d pinId=%s): %v", req.ID, req.PinID, err)
				return
			}
			_ = s.srv.Reply(client, "clipboard_text_decoded", resp)
		})
		return nil
	})

	s.srv.RegisterHandler("decode_clipboard_image", func(client net.Conn, raw []byte) error {
		var req DecodeClipboardImageRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			ext, path, err := DecodeImage(req.ID, req.ImageType)
			if err != nil {
				logger.Warnf("Clipboard", "Failed to decode image entry %d: %v", req.ID, err)
				return
			}
			s.srv.Broadcast("clipboard_image_decoded", ImageDecodedResponse{
				ID:   req.ID,
				Ext:  ext,
				Path: path,
			})
		})
		return nil
	})
}

func (s *Service) pinsSnapshot() []PinnedEntry {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.ensureCollectionsLocked()
	out := make([]PinnedEntry, len(s.pins))
	copy(out, s.pins)
	return out
}

// GetHistory queries cliphist list, enriches entries with tracked metadata, prunes stale times,
// and returns entries, pins, and existing decoded image cache.
func (s *Service) GetHistory() (ClipboardHistoryResponse, error) {
	empty := ClipboardHistoryResponse{
		Entries:       []ClipboardEntry{},
		Pins:          s.pinsSnapshot(),
		DecodedImages: map[int]string{},
	}
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, "cliphist", "list")
	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return empty, err
	}
	if err := cmd.Start(); err != nil {
		return empty, err
	}
	entries, parseErr := parseCliphistList(stdout)
	if parseErr != nil {
		cancel() // unblock a producer still writing to the pipe
	}
	waitErr := cmd.Wait()
	if parseErr != nil {
		return empty, parseErr
	}
	if waitErr != nil {
		return empty, waitErr
	}

	liveIDs := make(map[int]struct{}, len(entries))
	for _, e := range entries {
		liveIDs[e.ID] = struct{}{}
	}

	s.mu.Lock()
	s.ensureCollectionsLocked()
	for i := range entries {
		if meta, ok := s.times[entries[i].ID]; ok {
			entries[i].Timestamp = meta.Timestamp
			entries[i].AppID = meta.AppID
		}
	}
	pruned := false
	for id := range s.times {
		if _, ok := liveIDs[id]; !ok {
			delete(s.times, id)
			pruned = true
		}
	}
	pinsCopy := make([]PinnedEntry, len(s.pins))
	copy(pinsCopy, s.pins)
	s.mu.Unlock()

	if pruned {
		if err := s.saveState(); err != nil {
			logger.Warnf("Clipboard", "Failed to save pruned state: %v", err)
		}
	}

	return ClipboardHistoryResponse{
		Entries:       entries,
		Pins:          pinsCopy,
		DecodedImages: scanDecodedImages(getClipImageDir()),
	}, nil
}

// scanCliphistLines streams cliphist list output line by line, stopping
// (with an error) once maxCliphistListBytes have been consumed. fn return
// false stops the scan early without error.
func scanCliphistLines(r io.Reader, fn func(line []byte) bool) error {
	scanner := bufio.NewScanner(io.LimitReader(r, maxCliphistListBytes+1))
	scanner.Buffer(make([]byte, 0, 64*1024), maxCliphistListBytes)
	total := 0
	for scanner.Scan() {
		line := scanner.Bytes()
		total += len(line) + 1
		if total > maxCliphistListBytes {
			return fmt.Errorf("cliphist list output exceeds %d bytes", maxCliphistListBytes)
		}
		if !fn(line) {
			return nil
		}
	}
	return scanner.Err()
}

func parseCliphistList(r io.Reader) ([]ClipboardEntry, error) {
	entries := []ClipboardEntry{}
	err := scanCliphistLines(r, func(line []byte) bool {
		if entry, ok := parseCliphistLine(line); ok {
			entries = append(entries, entry)
		}
		return true
	})
	if err != nil {
		return nil, err
	}
	return entries, nil
}

// ParseCliphistList parses raw output from cliphist list into typed ClipboardEntry slices.
func ParseCliphistList(output []byte) []ClipboardEntry {
	entries, err := parseCliphistList(bytes.NewReader(output))
	if err != nil {
		return []ClipboardEntry{}
	}
	return entries
}

func parseCliphistLine(line []byte) (ClipboardEntry, bool) {
	if len(line) == 0 {
		return ClipboardEntry{}, false
	}
	tabIdx := bytes.IndexByte(line, '\t')
	if tabIdx == -1 {
		return ClipboardEntry{}, false
	}
	id, err := strconv.Atoi(string(line[:tabIdx]))
	if err != nil {
		return ClipboardEntry{}, false
	}
	content := string(line[tabIdx+1:])
	entry := ClipboardEntry{ID: id, Content: content}
	if strings.HasPrefix(content, "%%binary:") {
		entry.IsImage = true
		meta := strings.Split(content[9:], ":")
		if len(meta) >= 2 {
			entry.Dimensions = meta[0]
			entry.ImageType = meta[1]
		}
		if entry.ImageType == "" {
			entry.ImageType = "image/png"
		}
		entry.Content = ""
	} else if strings.HasPrefix(content, "[[") && strings.Contains(content, "binary data") {
		entry.IsImage = true
		if sizeMatch := sizeRegex.FindStringSubmatch(content); len(sizeMatch) >= 2 {
			entry.SizeBytes = strings.TrimSpace(sizeMatch[1])
		}
		if dimMatch := dimRegex.FindString(content); dimMatch != "" {
			entry.Dimensions = dimMatch
		}
		if typeMatch := typeRegex.FindString(content); typeMatch != "" {
			entry.ImageType = "image/" + strings.ToLower(typeMatch)
		} else {
			entry.ImageType = "image/png"
		}
		entry.Content = ""
	}
	return entry, true
}

// findLineForID streams cliphist list output and returns a copy of the
// first line beginning with `<id>\t`, capped at maxCliphistListBytes.
func findLineForID(r io.Reader, id int) ([]byte, error) {
	prefix := []byte(strconv.Itoa(id) + "\t")
	var found []byte
	err := scanCliphistLines(r, func(line []byte) bool {
		if bytes.HasPrefix(line, prefix) {
			found = bytes.Clone(line)
			return false
		}
		return true
	})
	if err != nil {
		return nil, err
	}
	return found, nil
}

// FindLineForID scans cliphist list output for the exact line beginning with `<id>\t`.
func FindLineForID(listOutput []byte, id int) []byte {
	prefix := []byte(strconv.Itoa(id) + "\t")
	lines := bytes.Split(listOutput, []byte{'\n'})
	for _, l := range lines {
		if bytes.HasPrefix(l, prefix) {
			return l
		}
	}
	return nil
}

func (s *Service) markOwnCopy(appID, pinID string) {
	s.mu.Lock()
	s.ownCopyUntil = time.Now().Add(ownCopyWindow)
	s.ownCopyAppID = appID
	s.ownCopyPinID = pinID
	s.mu.Unlock()
}

func (s *Service) findPin(pinID string) (PinnedEntry, bool) {
	s.mu.Lock()
	defer s.mu.Unlock()
	for _, p := range s.pins {
		if p.PinID == pinID {
			return p, true
		}
	}
	return PinnedEntry{}, false
}

func pinFilePath(p PinnedEntry) string {
	if p.IsImage && p.ImagePath != "" {
		return p.ImagePath
	}
	if p.IsImage {
		return filepath.Join(getPinDir(), p.PinID+"."+ExtForMime(p.ImageType))
	}
	return filepath.Join(getPinDir(), p.PinID+".txt")
}

// CopyEntry copies either a pinned entry (from disk) or a cliphist entry by ID to wl-copy,
// and arms the own-copy window so the watcher preserves its original appId.
func (s *Service) CopyEntry(id int, pinID string, isImage bool, imageType string) error {
	if pinID != "" {
		pin, ok := s.findPin(pinID)
		if !ok {
			return fmt.Errorf("pin %q not found", pinID)
		}
		s.markOwnCopy(pin.AppID, pin.PinID)
		path := pinFilePath(pin)
		useImage := isImage || pin.IsImage
		mime := imageType
		if mime == "" {
			mime = pin.ImageType
		}
		return copyFileToClipboard(path, useImage, mime)
	}

	s.mu.Lock()
	var origAppID string
	if s.times != nil {
		origAppID = s.times[id].AppID
	}
	s.mu.Unlock()
	s.markOwnCopy(origAppID, "")

	return CopyEntry(id, isImage, imageType)
}

func copyFileToClipboard(path string, isImage bool, imageType string) error {
	f, err := os.Open(path)
	if err != nil {
		return err
	}
	defer f.Close()

	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	var copyCmd *exec.Cmd
	if isImage {
		mime := imageType
		if mime == "" {
			mime = "image/png"
		}
		copyCmd = exec.CommandContext(ctx, "wl-copy", "-t", mime)
	} else {
		copyCmd = exec.CommandContext(ctx, "wl-copy")
	}
	copyCmd.Stdin = f
	return copyCmd.Run()
}

// CopyEntry decodes a cliphist entry by ID and streams it directly to wl-copy.
func CopyEntry(id int, isImage bool, imageType string) error {
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	decodeCmd := exec.CommandContext(ctx, "cliphist", "decode", strconv.Itoa(id))
	var copyCmd *exec.Cmd
	if isImage {
		mime := imageType
		if mime == "" {
			mime = "image/png"
		}
		copyCmd = exec.CommandContext(ctx, "wl-copy", "-t", mime)
	} else {
		copyCmd = exec.CommandContext(ctx, "wl-copy")
	}

	r, w := io.Pipe()
	decodeCmd.Stdout = w
	copyCmd.Stdin = r
	var closeWOnce sync.Once
	closeW := func() { closeWOnce.Do(func() { _ = w.Close() }) }

	if err := decodeCmd.Start(); err != nil {
		_ = r.Close()
		closeW()
		return err
	}
	// Single owner of decodeCmd.Wait(): closing w after it returns gives
	// wl-copy EOF; closeWOnce makes the main goroutine's close a no-op then.
	decodeDone := make(chan error, 1)
	go func() {
		err := decodeCmd.Wait()
		closeW()
		decodeDone <- err
	}()

	if err := copyCmd.Start(); err != nil {
		_ = r.Close()
		closeW()
		cancel()
		<-decodeDone
		return err
	}

	copyErr := copyCmd.Wait()
	_ = r.Close()
	closeW()
	cancel()
	decodeErr := <-decodeDone
	if copyErr != nil {
		return copyErr
	}
	return decodeErr
}

// DeleteEntry deletes a pinned entry (and its cliphist source if fromId > 0) or a cliphist entry by ID.
func (s *Service) DeleteEntry(id int, pinID string) error {
	if pinID != "" {
		removed, found := s.removePin(pinID)
		if !found {
			return fmt.Errorf("pin %q not found", pinID)
		}
		_ = os.Remove(pinFilePath(removed))
		if err := s.saveState(); err != nil {
			logger.Warnf("Clipboard", "Failed to save state after deleting pin %s: %v", pinID, err)
		}
		if removed.FromID > 0 {
			if err := DeleteEntry(removed.FromID); err != nil {
				logger.Warnf("Clipboard", "Failed to delete cliphist entry %d for pin %s: %v", removed.FromID, pinID, err)
			}
			s.deleteTime(removed.FromID)
		}
		return nil
	}

	err := DeleteEntry(id)
	s.deleteTime(id)
	return err
}

func (s *Service) deleteTime(id int) {
	s.mu.Lock()
	var existed bool
	if s.times != nil {
		if _, ok := s.times[id]; ok {
			delete(s.times, id)
			existed = true
		}
	}
	s.mu.Unlock()
	if existed {
		if err := s.saveState(); err != nil {
			logger.Warnf("Clipboard", "Failed to save state after deleting time %d: %v", id, err)
		}
	}
}

func (s *Service) removePin(pinID string) (PinnedEntry, bool) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.ensureCollectionsLocked()
	for i, p := range s.pins {
		if p.PinID == pinID {
			s.pins = append(s.pins[:i], s.pins[i+1:]...)
			return p, true
		}
	}
	return PinnedEntry{}, false
}

// DeleteEntry deletes an entry by ID from cliphist and deletes any cached thumbnail file.
func DeleteEntry(id int) error {
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	listCmd := exec.CommandContext(ctx, "cliphist", "list")
	stdout, err := listCmd.StdoutPipe()
	if err != nil {
		cancel()
		return err
	}
	if err := listCmd.Start(); err != nil {
		cancel()
		return err
	}
	line, scanErr := findLineForID(stdout, id)
	if line != nil || scanErr != nil {
		cancel() // found (or overflow): no need to drain the rest
	}
	waitErr := listCmd.Wait()
	cancel()
	if scanErr != nil {
		return scanErr
	}
	if len(line) == 0 {
		if waitErr != nil {
			return waitErr
		}
		return fmt.Errorf("entry with id %d not found in cliphist list", id)
	}

	deleteCtx, deleteCancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer deleteCancel()
	cmd := exec.CommandContext(deleteCtx, "cliphist", "delete")
	cmd.Stdin = bytes.NewReader(line)
	if err := cmd.Run(); err != nil {
		return err
	}

	// Remove cached decoded image if any
	pattern := filepath.Join(getClipImageDir(), fmt.Sprintf("%d.*", id))
	if matches, err := filepath.Glob(pattern); err == nil {
		for _, m := range matches {
			_ = os.Remove(m)
		}
	}

	return nil
}

// PinEntry decodes a cliphist entry to persistent pin storage, prepends it to pins, and saves state.
func (s *Service) PinEntry(id int) ([]PinnedEntry, error) {
	entry, err := lookupCliphistEntry(id)
	if err != nil {
		return nil, err
	}

	pinDir := getPinDir()
	if err := os.MkdirAll(pinDir, 0700); err != nil {
		return nil, err
	}

	pinID := fmt.Sprintf("pin_%d_%d", id, time.Now().UnixNano())
	var dest string
	if entry.IsImage {
		dest = filepath.Join(pinDir, fmt.Sprintf("%s.%s", pinID, ExtForMime(entry.ImageType)))
	} else {
		dest = filepath.Join(pinDir, fmt.Sprintf("%s.txt", pinID))
	}

	if err := decodeCliphistToFile(id, dest, 0600); err != nil {
		return nil, err
	}

	s.mu.Lock()
	s.ensureCollectionsLocked()
	meta := s.times[id]
	pin := PinnedEntry{
		PinID:      pinID,
		FromID:     entry.ID,
		Content:    entry.Content,
		IsImage:    entry.IsImage,
		ImageType:  entry.ImageType,
		Dimensions: entry.Dimensions,
		SizeBytes:  entry.SizeBytes,
		Timestamp:  meta.Timestamp,
		AppID:      meta.AppID,
	}
	if entry.IsImage {
		pin.ImagePath = dest
	}
	s.pins = append([]PinnedEntry{pin}, s.pins...)
	pinsCopy := make([]PinnedEntry, len(s.pins))
	copy(pinsCopy, s.pins)
	s.mu.Unlock()

	if err := s.saveState(); err != nil {
		return nil, err
	}
	return pinsCopy, nil
}

// UnpinEntry removes a pin from state, deletes its file on disk, and persists state.
func (s *Service) UnpinEntry(pinID string) ([]PinnedEntry, error) {
	removed, found := s.removePin(pinID)
	if found {
		_ = os.Remove(pinFilePath(removed))
		if err := s.saveState(); err != nil {
			return nil, err
		}
	}
	return s.pinsSnapshot(), nil
}

// Wipe clears cliphist history, image cache, and tracked timestamps while preserving pins.
func (s *Service) Wipe() error {
	if err := Wipe(); err != nil {
		return err
	}
	s.mu.Lock()
	s.times = map[int]EntryMeta{}
	s.lastSeenID = 0
	s.mu.Unlock()
	return s.saveState()
}

// Wipe clears all clipboard entries and wipes the image cache.
func Wipe() error {
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	if err := exec.CommandContext(ctx, "cliphist", "wipe").Run(); err != nil {
		return err
	}

	if matches, err := filepath.Glob(filepath.Join(getClipImageDir(), "*")); err == nil {
		for _, m := range matches {
			_ = os.Remove(m)
		}
	}
	return nil
}

// DecodeText reads full text for a pin or cliphist entry, capped at 12000 bytes.
func (s *Service) DecodeText(id int, pinID string) (TextDecodedResponse, error) {
	var data []byte
	var err error

	if pinID != "" {
		pin, ok := s.findPin(pinID)
		if !ok {
			return TextDecodedResponse{}, fmt.Errorf("pin %q not found", pinID)
		}
		data, err = readFileLimited(pinFilePath(pin), maxDecodedTextBytes+1)
		if err != nil {
			return TextDecodedResponse{}, err
		}
	} else {
		data, err = decodeCliphistBytes(id, maxDecodedTextBytes+1)
		if err != nil {
			return TextDecodedResponse{}, err
		}
	}

	text, truncated := truncateUTF8(data, maxDecodedTextBytes)
	return TextDecodedResponse{
		ID:        id,
		PinID:     pinID,
		Text:      text,
		Truncated: truncated,
	}, nil
}

func truncateUTF8(data []byte, limit int) (string, bool) {
	if len(data) <= limit {
		return string(data), false
	}
	cut := limit
	for cut > 0 && !utf8.RuneStart(data[cut]) {
		cut--
	}
	if cut == 0 {
		cut = limit
	}
	return string(data[:cut]), true
}

func readFileLimited(path string, limit int64) ([]byte, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	return io.ReadAll(io.LimitReader(f, limit))
}

func decodeCliphistBytes(id int, limit int64) ([]byte, error) {
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, "cliphist", "decode", strconv.Itoa(id))
	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return nil, err
	}
	if err := cmd.Start(); err != nil {
		return nil, err
	}
	data, readErr := io.ReadAll(io.LimitReader(stdout, limit))
	if readErr != nil || int64(len(data)) >= limit {
		cancel()
	}
	waitErr := cmd.Wait()
	if readErr != nil {
		return nil, readErr
	}
	if int64(len(data)) < limit && waitErr != nil {
		return nil, waitErr
	}
	return data, nil
}

// runCliphistStdout runs cliphist with the given args under a timeout, passes
// its stdout pipe to fn, and cancels early if fn returns earlyStop=true or an error.
func runCliphistStdout(timeout time.Duration, args []string, fn func(r io.Reader) (earlyStop bool, err error)) error {
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, "cliphist", args...)
	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return err
	}
	if err := cmd.Start(); err != nil {
		return err
	}
	earlyStop, readErr := fn(stdout)
	if earlyStop || readErr != nil {
		cancel()
	}
	waitErr := cmd.Wait()
	if readErr != nil {
		return readErr
	}
	if earlyStop {
		return nil
	}
	return waitErr
}

func lookupCliphistEntry(id int) (ClipboardEntry, error) {
	var line []byte
	err := runCliphistStdout(10*time.Second, []string{"list"}, func(stdout io.Reader) (bool, error) {
		var scanErr error
		line, scanErr = findLineForID(stdout, id)
		return line != nil, scanErr
	})
	if err != nil {
		return ClipboardEntry{}, err
	}
	if len(line) == 0 {
		return ClipboardEntry{}, fmt.Errorf("entry with id %d not found in cliphist list", id)
	}
	entry, ok := parseCliphistLine(line)
	if !ok {
		return ClipboardEntry{}, fmt.Errorf("failed to parse cliphist entry %d", id)
	}
	return entry, nil
}

func decodeCliphistToFile(id int, dest string, perm os.FileMode) error {
	tmp := fmt.Sprintf("%s.tmp.%d.%d", dest, os.Getpid(), time.Now().UnixNano())
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, "cliphist", "decode", strconv.Itoa(id))
	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return err
	}
	if err := cmd.Start(); err != nil {
		return fmt.Errorf("failed to decode entry %d: %w", id, err)
	}
	f, err := os.Create(tmp)
	if err != nil {
		cancel()
		_ = cmd.Wait()
		return err
	}
	n, copyErr := io.Copy(f, io.LimitReader(stdout, maxClipImageBytes+1))
	if copyErr != nil || n > maxClipImageBytes {
		cancel()
	}
	closeErr := f.Close()
	waitErr := cmd.Wait()
	if copyErr != nil || waitErr != nil || closeErr != nil || n == 0 || n > maxClipImageBytes {
		_ = os.Remove(tmp)
		switch {
		case copyErr != nil:
			return fmt.Errorf("failed to decode entry %d: %w", id, copyErr)
		case n > maxClipImageBytes:
			return fmt.Errorf("failed to decode entry %d: exceeds %d bytes", id, maxClipImageBytes)
		case waitErr != nil:
			return fmt.Errorf("failed to decode entry %d: %w", id, waitErr)
		case closeErr != nil:
			return closeErr
		default:
			return fmt.Errorf("failed to decode entry %d: empty output", id)
		}
	}
	_ = os.Chmod(tmp, perm)
	if err := os.Rename(tmp, dest); err != nil {
		_ = os.Remove(tmp)
		return err
	}
	return nil
}

// DecodeImage decodes an image entry by ID to cliphist-image/<id>.<ext>.
func DecodeImage(id int, imageType string) (string, string, error) {
	clipImageDir := getClipImageDir()
	_ = os.MkdirAll(clipImageDir, 0700)
	ext := ExtForMime(imageType)
	dest := filepath.Join(clipImageDir, fmt.Sprintf("%d.%s", id, ext))

	if info, err := os.Stat(dest); err == nil && info.Size() > 0 {
		return ext, dest, nil
	}

	tmp := fmt.Sprintf("%s.tmp.%d.%d", dest, os.Getpid(), time.Now().UnixNano())
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, "cliphist", "decode", strconv.Itoa(id))
	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return "", "", err
	}
	if err := cmd.Start(); err != nil {
		return "", "", fmt.Errorf("failed to decode image entry %d: %w", id, err)
	}
	f, err := os.Create(tmp)
	if err != nil {
		cancel()
		_ = cmd.Wait()
		return "", "", err
	}
	n, copyErr := io.Copy(f, io.LimitReader(stdout, maxClipImageBytes+1))
	if copyErr != nil || n > maxClipImageBytes {
		cancel() // unblock a producer still writing to the pipe
	}
	closeErr := f.Close()
	waitErr := cmd.Wait()
	if copyErr != nil || waitErr != nil || closeErr != nil || n == 0 || n > maxClipImageBytes {
		_ = os.Remove(tmp)
		switch {
		case copyErr != nil:
			return "", "", fmt.Errorf("failed to decode image entry %d: %w", id, copyErr)
		case n > maxClipImageBytes:
			return "", "", fmt.Errorf("failed to decode image entry %d: image exceeds %d bytes", id, maxClipImageBytes)
		case waitErr != nil:
			return "", "", fmt.Errorf("failed to decode image entry %d: %w", id, waitErr)
		case closeErr != nil:
			return "", "", closeErr
		default:
			return "", "", fmt.Errorf("failed to decode image entry %d: empty output", id)
		}
	}
	_ = os.Chmod(tmp, 0644)

	if err := os.Rename(tmp, dest); err != nil {
		_ = os.Remove(tmp)
		return "", "", err
	}

	return ext, dest, nil
}

// ExtForMime maps an image MIME string to a clean file extension.
func ExtForMime(mime string) string {
	switch {
	case strings.Contains(mime, "jpeg") || strings.Contains(mime, "jpg"):
		return "jpg"
	case strings.Contains(mime, "webp"):
		return "webp"
	case strings.Contains(mime, "gif"):
		return "gif"
	default:
		return "png"
	}
}

func scanDecodedImages(dir string) map[int]string {
	out := make(map[int]string)
	entries, err := os.ReadDir(dir)
	if err != nil {
		return out
	}
	for _, entry := range entries {
		if entry.IsDir() {
			continue
		}
		name := entry.Name()
		dotIdx := strings.LastIndexByte(name, '.')
		if dotIdx == -1 {
			continue
		}
		idStr := name[:dotIdx]
		ext := name[dotIdx+1:]
		if id, err := strconv.Atoi(idStr); err == nil {
			out[id] = ext
		}
	}
	return out
}

func (s *Service) seedInitialHash() {
	typesCtx, typesCancel := context.WithTimeout(context.Background(), 5*time.Second)
	out, err := exec.CommandContext(typesCtx, "wl-paste", "-l").Output()
	typesCancel()
	if err != nil {
		return
	}

	hasImage := false
	for _, line := range strings.Split(string(out), "\n") {
		if strings.HasPrefix(strings.TrimSpace(line), "image/") {
			hasImage = true
			break
		}
	}

	if !hasImage {
		return
	}

	imgCtx, imgCancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer imgCancel()
	imgCmd := exec.CommandContext(imgCtx, "wl-paste", "--type", "image")
	stdout, err := imgCmd.StdoutPipe()
	if err != nil {
		return
	}
	if err := imgCmd.Start(); err != nil {
		return
	}
	// Stream through the hash instead of holding the whole image in RAM.
	hasher := md5.New()
	n, copyErr := io.Copy(hasher, stdout)
	if copyErr != nil {
		imgCancel() // unblock a producer still writing to the pipe
	}
	waitErr := imgCmd.Wait()
	if copyErr != nil || n == 0 || waitErr != nil {
		return
	}

	hashStr := hex.EncodeToString(hasher.Sum(nil))
	_ = os.MkdirAll(getClipDir(), 0700)
	_ = os.WriteFile(getLastHashFile(), []byte(hashStr), 0600)
}

func newestCliphistID() (int, bool) {
	var id int
	var ok bool
	_ = runCliphistStdout(3*time.Second, []string{"-preview-width", "1", "list"}, func(stdout io.Reader) (bool, error) {
		scanner := bufio.NewScanner(io.LimitReader(stdout, 4096))
		if scanner.Scan() {
			line := scanner.Bytes()
			if tabIdx := bytes.IndexByte(line, '\t'); tabIdx > 0 {
				if parsed, err := strconv.Atoi(string(line[:tabIdx])); err == nil && parsed > 0 {
					id = parsed
					ok = true
				}
			}
		}
		return true, nil
	})
	return id, ok
}

func (s *Service) activeWindowClass() string {
	if s.activeWindowFn == nil {
		return ""
	}
	return s.activeWindowFn()
}

func (s *Service) seedInitialID() {
	if id, ok := newestCliphistID(); ok {
		s.mu.Lock()
		s.lastSeenID = id
		s.mu.Unlock()
	}
}

func (s *Service) recordLatestClip() {
	id, ok := newestCliphistID()
	if !ok {
		return
	}

	s.mu.Lock()
	if id == s.lastSeenID {
		s.mu.Unlock()
		return
	}
	s.lastSeenID = id

	isOwn := time.Now().Before(s.ownCopyUntil)
	var appID string
	var ownPinID string
	if isOwn {
		appID = s.ownCopyAppID
		ownPinID = s.ownCopyPinID
		s.ownCopyUntil = time.Time{}
		s.ownCopyAppID = ""
		s.ownCopyPinID = ""
	}
	s.mu.Unlock()

	if !isOwn {
		appID = s.activeWindowClass()
	}

	s.mu.Lock()
	s.ensureCollectionsLocked()
	s.times[id] = EntryMeta{
		Timestamp: time.Now().Unix(),
		AppID:     appID,
	}
	if ownPinID != "" {
		for i := range s.pins {
			if s.pins[i].PinID == ownPinID {
				s.pins[i].FromID = id
				break
			}
		}
	}
	s.mu.Unlock()

	if err := s.saveState(); err != nil {
		logger.Warnf("Clipboard", "Failed to save clipboard state: %v", err)
	}
}

func (s *Service) startChangeWatcher() {
	// Long-lived watcher: no timeout context (killed via Service.Close).
	cmd := exec.CommandContext(context.Background(), "wl-paste", "--watch", "echo", "1")
	stdout, err := cmd.StdoutPipe()
	if err != nil {
		logger.Errorf("Clipboard", "Failed to pipe wl-paste change watcher stdout: %v", err)
		return
	}
	if err := cmd.Start(); err != nil {
		logger.Errorf("Clipboard", "Failed to start wl-paste change watcher: %v", err)
		return
	}

	s.mu.Lock()
	s.changeCmd = cmd
	s.mu.Unlock()

	logger.Infof("Clipboard", "Clipboard change watcher started (PID %d)", cmd.Process.Pid)

	go func() {
		scanner := bufio.NewScanner(stdout)
		for scanner.Scan() {
			time.Sleep(150 * time.Millisecond)
			s.recordLatestClip()
		}
		_ = cmd.Wait()
		s.mu.Lock()
		if s.changeCmd == cmd {
			s.changeCmd = nil
		}
		s.mu.Unlock()
	}()
}

func (s *Service) startWatcher() {
	exe, err := os.Executable()
	if err != nil {
		exe = "matus"
	}

	// Long-lived watcher: no timeout context (killed via Service.Close).
	cmd := exec.CommandContext(context.Background(), "wl-paste", "--type", "image", "--watch", exe, "clipnotify")
	if err := cmd.Start(); err != nil {
		logger.Errorf("Clipboard", "Failed to start wl-paste watcher: %v", err)
		return
	}

	s.mu.Lock()
	s.cmd = cmd
	s.mu.Unlock()

	logger.Infof("Clipboard", "Clipboard image watcher started (PID %d)", cmd.Process.Pid)

	go func() {
		_ = cmd.Wait()
		s.mu.Lock()
		if s.cmd == cmd {
			s.cmd = nil
		}
		s.mu.Unlock()
	}()
}

// HandleClipNotify processes image bytes piped via stdin from wl-paste --watch.
func HandleClipNotify() {
	data, err := io.ReadAll(os.Stdin)
	if err != nil || len(data) == 0 {
		return
	}

	h := md5.Sum(data)
	hashStr := hex.EncodeToString(h[:])

	lastHashFile := getLastHashFile()
	if lastHash, err := os.ReadFile(lastHashFile); err == nil {
		if strings.TrimSpace(string(lastHash)) == hashStr {
			return
		}
	}

	clipDir := getClipDir()
	_ = os.MkdirAll(clipDir, 0700)
	_ = os.WriteFile(lastHashFile, []byte(hashStr), 0600)

	outPath := filepath.Join(clipDir, fmt.Sprintf("clip_%d.png", time.Now().UnixNano()))
	if err := os.WriteFile(outPath, data, 0600); err != nil {
		return
	}

	notifyCtx, notifyCancel := context.WithTimeout(context.Background(), 5*time.Second)
	_ = exec.CommandContext(notifyCtx, "notify-send", "-a", "Clipboard", "-i", "file://"+outPath,
		"-h", "string:image-path:file://"+outPath, "-t", "4000",
		"Image copied", "Image copied to clipboard").Run()
	notifyCancel()

	PruneOldClips(clipDir, maxClips)
}

// PruneOldClips deletes all but the N most recent clip_*.png files in the target directory.
func PruneOldClips(dir string, keepCount int) {
	entries, err := os.ReadDir(dir)
	if err != nil {
		return
	}

	type fileWithTime struct {
		name    string
		modTime time.Time
	}

	var clips []fileWithTime
	for _, entry := range entries {
		if entry.IsDir() || !strings.HasPrefix(entry.Name(), "clip_") || !strings.HasSuffix(entry.Name(), ".png") {
			continue
		}
		info, err := entry.Info()
		if err != nil {
			continue
		}
		clips = append(clips, fileWithTime{name: entry.Name(), modTime: info.ModTime()})
	}

	if len(clips) <= keepCount {
		return
	}

	slices.SortFunc(clips, func(a, b fileWithTime) int {
		return b.modTime.Compare(a.modTime)
	})

	for _, old := range clips[keepCount:] {
		_ = os.Remove(filepath.Join(dir, old.name))
	}
}

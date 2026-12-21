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

func getClipDir() string      { return runtimePath("clipboard-notif") }
func getClipImageDir() string { return runtimePath("cliphist-image") }
func getLastHashFile() string { return runtimePath("clipboard-notif", ".last_hash") }

const (
	maxClips = 10
	// Bounds for subprocess output held/streamed by this package: a
	// pathological cliphist store must not grow daemon RSS without limit.
	maxCliphistListBytes = 16 << 20
	maxClipImageBytes    = 64 << 20
)

var (
	dimRegex  = regexp.MustCompile(`(\d+)x(\d+)`)
	typeRegex = regexp.MustCompile(`(?i)\b(png|jpg|jpeg|gif|webp)\b`)
)

// Service supervises the Wayland clipboard image watcher and daemon clipboard handlers.
type Service struct {
	srv *server.Server
	cmd *exec.Cmd
	mu  sync.Mutex
}

// New creates and starts the clipboard watcher service and registers IPC handlers.
func New(srv *server.Server) *Service {
	s := &Service{
		srv: srv,
	}

	_ = os.MkdirAll(getClipDir(), 0700)
	_ = os.MkdirAll(getClipImageDir(), 0700)

	s.registerHandlers()

	if _, err := exec.LookPath("wl-paste"); err != nil {
		logger.Infof("Clipboard", "wl-paste not found in PATH, image watcher disabled")
		return s
	}

	s.seedInitialHash()
	s.startWatcher()

	return s
}

// Close stops the clipboard watcher child process.
func (s *Service) Close() {
	s.mu.Lock()
	defer s.mu.Unlock()

	if s.cmd != nil && s.cmd.Process != nil {
		_ = s.cmd.Process.Kill()
		s.cmd = nil
	}
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("get_clipboard_history", func(client net.Conn, raw []byte) error {
		resp, err := GetHistory()
		if err != nil {
			logger.Warnf("Clipboard", "get_clipboard_history error: %v", err)
		}
		return s.srv.Reply(client, "clipboard_history", resp)
	})

	s.srv.RegisterHandler("copy_clipboard_entry", func(client net.Conn, raw []byte) error {
		var req CopyClipboardEntryRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			if err := CopyEntry(req.ID, req.IsImage, req.ImageType); err != nil {
				logger.Errorf("Clipboard", "Failed to copy entry %d: %v", req.ID, err)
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
			if err := DeleteEntry(req.ID); err != nil {
				logger.Errorf("Clipboard", "Failed to delete entry %d: %v", req.ID, err)
			}
		})
		return nil
	})

	s.srv.RegisterHandler("wipe_clipboard", func(client net.Conn, raw []byte) error {
		s.srv.Go(func() {
			if err := Wipe(); err != nil {
				logger.Errorf("Clipboard", "Failed to wipe clipboard: %v", err)
			}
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

// GetHistory queries cliphist list and returns parsed entries plus existing decoded image cache.
func GetHistory() (ClipboardHistoryResponse, error) {
	empty := ClipboardHistoryResponse{
		Entries:       []ClipboardEntry{},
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

	return ClipboardHistoryResponse{
		Entries:       entries,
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

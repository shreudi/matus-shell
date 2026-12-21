package skwd

import (
	"bufio"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"strings"
	"time"

	"matus/internal/logger"
)

// SteamSearchItem is one Wallpaper Engine workshop search result, enriched
// with local subscription/install flags merged from the inventory probe.
type SteamSearchItem struct {
	ID            string `json:"id"`
	Title         string `json:"title"`
	PreviewURL    string `json:"preview_url"`
	FileSize      uint64 `json:"file_size"`
	Subscriptions uint64 `json:"subscriptions"`
	Tags          string `json:"tags"`
	Subscribed    bool   `json:"subscribed"`
	Installed     bool   `json:"installed"`
}

// SteamInventory mirrors the helper's inventory JSON object.
type SteamInventory struct {
	Account    string            `json:"account"`
	Subscribed []string          `json:"subscribed"`
	Installed  map[string]string `json:"installed"`
}

// SteamProgress is one NDJSON progress line emitted by the helper while
// subscribing/downloading a workshop item.
type SteamProgress struct {
	ID       string  `json:"id"`
	Status   string  `json:"status"`
	Progress float64 `json:"progress"`
	Message  string  `json:"message"`
	Folder   string  `json:"folder"`
}

// Timeouts matching the walld reference client (steam_download.rs).
const (
	steamSearchTimeout      = 25 * time.Second
	steamInventoryTimeout   = 8 * time.Second
	steamUnsubscribeTimeout = 30 * time.Second
	steamDownloadTimeout    = 30 * time.Minute

	errMissingSteamworks = "Steam Client support requires the optional skwd-deck-steamworks package"
)

// steamBin resolves the skwd-steam helper: $SKWD_STEAM_BIN override, then
// PATH. Empty string means the optional skwd-deck-steamworks package is not
// installed.
func steamBin() string {
	if custom := os.Getenv("SKWD_STEAM_BIN"); custom != "" {
		if info, err := os.Stat(custom); err == nil && !info.IsDir() {
			return custom
		}
		return ""
	}
	if path, err := exec.LookPath("skwd-steam"); err == nil {
		return path
	}
	return ""
}

// SteamHelperAvailable reports whether the skwd-steam workshop bridge is installed.
func SteamHelperAvailable() bool {
	return steamBin() != ""
}

// steamSearch runs `skwd-steam search '<json>'` and parses the result object.
func steamSearch(query string, queryType int, days, page int, tags, excludedTags []string) ([]SteamSearchItem, error) {
	bin := steamBin()
	if bin == "" {
		return nil, errors.New(errMissingSteamworks)
	}
	if days < 1 {
		days = 1
	}
	if page < 1 {
		page = 1
	}
	params := map[string]any{
		"query":      query,
		"query_type": queryType,
		"days":       days,
		"page":       page,
	}
	if len(tags) > 0 {
		params["tags"] = tags
	}
	if len(excludedTags) > 0 {
		params["excluded_tags"] = excludedTags
	}
	payload, err := json.Marshal(params)
	if err != nil {
		return nil, err
	}

	ctx, cancel := context.WithTimeout(context.Background(), steamSearchTimeout)
	defer cancel()
	out, err := exec.CommandContext(ctx, bin, "search", string(payload)).Output()
	if err != nil {
		if len(out) == 0 {
			return nil, fmt.Errorf("skwd-steam search failed: %w", err)
		}
	}
	return parseSearchOutput(out)
}

// cleanSteamError normalizes verbose or redundant errors from the skwd-steam
// helper (e.g. stripping redundant parenthetical error details).
func cleanSteamError(raw string) string {
	msg := strings.TrimSpace(raw)
	const prefix = "Steam is not running, or the account does not own Wallpaper Engine"
	if strings.HasPrefix(msg, prefix) {
		return prefix
	}
	return msg
}

// parseSearchOutput decodes the helper's search result object: either
// {"results":[...]} on success or {"error":"..."} on failure.
func parseSearchOutput(data []byte) ([]SteamSearchItem, error) {
	line := lastJSONObject(data)
	if line == nil {
		return nil, fmt.Errorf("skwd-steam search produced no output")
	}
	var errObj struct {
		Error string `json:"error"`
	}
	if err := json.Unmarshal(line, &errObj); err == nil && errObj.Error != "" {
		return nil, fmt.Errorf("%s", cleanSteamError(errObj.Error))
	}
	var wrapper struct {
		Results []SteamSearchItem `json:"results"`
	}
	if err := json.Unmarshal(line, &wrapper); err != nil {
		return nil, fmt.Errorf("invalid skwd-steam search output: %w", err)
	}
	return wrapper.Results, nil
}

// steamInventory probes the helper for the account's subscribed ids and the
// install folders of the requested ids.
func steamInventory(ids []string) (*SteamInventory, error) {
	bin := steamBin()
	if bin == "" {
		return nil, errors.New(errMissingSteamworks)
	}
	args := append([]string{"inventory"}, ids...)
	ctx, cancel := context.WithTimeout(context.Background(), steamInventoryTimeout)
	defer cancel()
	out, err := exec.CommandContext(ctx, bin, args...).Output()
	if err != nil {
		return nil, fmt.Errorf("skwd-steam inventory failed (is Steam running and logged in?)")
	}
	inv, err := parseInventoryOutput(out)
	if err != nil {
		return nil, err
	}
	if inv.Account == "" {
		return nil, fmt.Errorf("Steam Client returned no account")
	}
	return inv, nil
}

// parseInventoryOutput decodes the helper's inventory JSON object (the last
// {...} line on stdout).
func parseInventoryOutput(data []byte) (*SteamInventory, error) {
	line := lastJSONObject(data)
	if line == nil {
		return nil, fmt.Errorf("skwd-steam inventory produced no output")
	}
	var inv SteamInventory
	if err := json.Unmarshal(line, &inv); err != nil {
		return nil, fmt.Errorf("invalid skwd-steam inventory output: %w", err)
	}
	if inv.Subscribed == nil {
		inv.Subscribed = []string{}
	}
	if inv.Installed == nil {
		inv.Installed = map[string]string{}
	}
	return &inv, nil
}

// steamSubscribe subscribes to and downloads one workshop item, forwarding
// each NDJSON progress line to onProgress. Returns the install folder on
// success.
func steamSubscribe(parentCtx context.Context, id string, onProgress func(SteamProgress)) (string, error) {
	bin := steamBin()
	if bin == "" {
		return "", errors.New(errMissingSteamworks)
	}

	if parentCtx == nil {
		parentCtx = context.Background()
	}
	ctx, cancel := context.WithTimeout(parentCtx, steamDownloadTimeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, bin, id)
	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return "", err
	}
	if err := cmd.Start(); err != nil {
		return "", fmt.Errorf("failed to start skwd-steam: %w", err)
	}

	var lastErr string
	folder := ""
	scanner := bufio.NewScanner(stdout)
	scanner.Buffer(make([]byte, 0, 64*1024), 1024*1024)
	for scanner.Scan() {
		prog, err := parseProgressLine(scanner.Bytes())
		if err != nil {
			continue
		}
		if prog.Status == "error" && prog.Message != "" {
			lastErr = cleanSteamError(prog.Message)
		}
		if prog.Status == "done" && prog.Folder != "" {
			folder = prog.Folder
		}
		if onProgress != nil {
			onProgress(*prog)
		}
	}
	scanErr := scanner.Err()
	if scanErr != nil {
		_ = stdout.Close()
		cancel()
	}
	waitErr := cmd.Wait()
	if folder != "" {
		return folder, nil
	}
	if scanErr != nil {
		return "", fmt.Errorf("error reading steam output: %w", scanErr)
	}
	if lastErr != "" {
		return "", fmt.Errorf("%s", cleanSteamError(lastErr))
	}
	if waitErr != nil {
		return "", fmt.Errorf("skwd-steam exited: %v", waitErr)
	}
	return "", fmt.Errorf("skwd-steam finished without completing the download")
}

// parseProgressLine decodes one NDJSON progress line.
func parseProgressLine(line []byte) (*SteamProgress, error) {
	trimmed := strings.TrimSpace(string(line))
	if trimmed == "" || trimmed[0] != '{' {
		return nil, fmt.Errorf("not a JSON object line")
	}
	var prog SteamProgress
	if err := json.Unmarshal([]byte(trimmed), &prog); err != nil {
		return nil, err
	}
	if prog.ID == "" {
		return nil, fmt.Errorf("progress line missing id")
	}
	return &prog, nil
}

// steamUnsubscribe removes a workshop subscription (exit-status contract).
func steamUnsubscribe(id string) error {
	bin := steamBin()
	if bin == "" {
		return errors.New(errMissingSteamworks)
	}
	ctx, cancel := context.WithTimeout(context.Background(), steamUnsubscribeTimeout)
	defer cancel()
	out, err := exec.CommandContext(ctx, bin, "unsub", id).CombinedOutput()
	if err != nil {
		msg := strings.TrimSpace(string(out))
		if msg != "" {
			return fmt.Errorf("unsubscribe failed: %s", cleanSteamError(msg))
		}
		return fmt.Errorf("unsubscribe failed (is Steam running?)")
	}
	return nil
}

// lastJSONObject returns the last line of data that starts with '{'. The
// helper prints progress lines before the final object in some flows.
func lastJSONObject(data []byte) []byte {
	lines := strings.Split(strings.TrimSpace(string(data)), "\n")
	for i := len(lines) - 1; i >= 0; i-- {
		trimmed := strings.TrimSpace(lines[i])
		if strings.HasPrefix(trimmed, "{") {
			return []byte(trimmed)
		}
	}
	return nil
}

// enqueueSteamSubscribe runs a subscribe with in-flight dedup and broadcasts
// progress to all clients.
func (s *Service) enqueueSteamSubscribe(id string) bool {
	s.steamMu.Lock()
	if s.steamInflight == nil {
		s.steamInflight = make(map[string]bool)
	}
	if s.steamInflight[id] {
		s.steamMu.Unlock()
		return false
	}
	s.steamInflight[id] = true
	s.steamMu.Unlock()

	s.srv.Go(func() {
		defer func() {
			s.steamMu.Lock()
			delete(s.steamInflight, id)
			s.steamMu.Unlock()
		}()

		logger.Infof("SKWD", "Subscribing to workshop item %s", id)
		var lastStatus string
		folder, err := steamSubscribe(s.ctx, id, func(prog SteamProgress) {
			lastStatus = prog.Status
			s.srv.Broadcast("skwd_we_download", map[string]any{
				"id":       prog.ID,
				"status":   prog.Status,
				"progress": prog.Progress,
				"message":  cleanSteamError(prog.Message),
				"folder":   prog.Folder,
			})
		})
		if err != nil {
			logger.Warnf("SKWD", "Workshop subscribe %s failed: %v", id, err)
			if lastStatus != "error" {
				s.srv.Broadcast("skwd_we_download", map[string]any{
					"id":       id,
					"status":   "error",
					"progress": 0.0,
					"message":  cleanSteamError(err.Error()),
					"folder":   "",
				})
			}
			return
		}
		logger.Infof("SKWD", "Workshop item %s installed at %s", id, folder)
		if lastStatus != "done" {
			s.srv.Broadcast("skwd_we_download", map[string]any{
				"id":       id,
				"status":   "done",
				"progress": 1.0,
				"message":  "",
				"folder":   folder,
			})
		}
	})
	return true
}

package notifications

import (
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"

	"matus/internal/logger"
)

const (
	// DefaultMaxPerGroup caps stored history entries per app group.
	DefaultMaxPerGroup = 30
	// DefaultMaxTotal caps total stored history entries.
	DefaultMaxTotal = 300
	// saveDebounce coalesces bursts of history mutations into a single disk write.
	saveDebounce = 1500 * time.Millisecond
)

type persistedHistory struct {
	Notifications []HistoryEntry `json:"notifications"`
}

// Store manages bounded notification history with coalesced atomic persistence.
type Store struct {
	path        string
	maxPerGroup int
	maxTotal    int

	mu        sync.Mutex
	entries   []HistoryEntry
	dirty     bool
	saveTimer *time.Timer
	closed    bool
}

// NewStore creates a Store backed by path and loads any existing entries.
func NewStore(path string, maxPerGroup, maxTotal int) *Store {
	if maxPerGroup <= 0 {
		maxPerGroup = DefaultMaxPerGroup
	}
	if maxTotal <= 0 {
		maxTotal = DefaultMaxTotal
	}
	s := &Store{
		path:        path,
		maxPerGroup: maxPerGroup,
		maxTotal:    maxTotal,
		entries:     []HistoryEntry{},
	}
	s.load()
	return s
}

func (s *Store) load() {
	data, err := os.ReadFile(s.path)
	if err != nil {
		if !os.IsNotExist(err) {
			logger.Warnf("Notifications", "failed to read history file %s: %v", s.path, err)
		}
		return
	}

	var parsed persistedHistory
	if err := json.Unmarshal(data, &parsed); err != nil {
		logger.Warnf("Notifications", "failed to parse history file %s: %v", s.path, err)
		return
	}

	cleaned := make([]HistoryEntry, 0, len(parsed.Notifications))
	for _, entry := range parsed.Notifications {
		if strings.HasPrefix(entry.Image, "image://qsimage/") {
			entry.Image = ""
		}
		if entry.Actions == nil {
			entry.Actions = []Action{}
		}
		cleaned = append(cleaned, entry)
	}

	s.mu.Lock()
	s.entries = cleaned
	evicted := s.enforceCapsLocked()
	s.mu.Unlock()

	if evicted {
		s.scheduleSave()
	}
}

// List returns a snapshot copy of all history entries (newest first).
func (s *Store) List() []HistoryEntry {
	s.mu.Lock()
	defer s.mu.Unlock()
	out := make([]HistoryEntry, len(s.entries))
	copy(out, s.entries)
	return out
}

// Add prepends a history entry, enforces per-group and total caps, and schedules a save.
// Returns true if any older entry was evicted.
func (s *Store) Add(entry HistoryEntry) bool {
	if entry.Actions == nil {
		entry.Actions = []Action{}
	}
	s.mu.Lock()
	s.entries = append([]HistoryEntry{entry}, s.entries...)
	evicted := s.enforceCapsLocked()
	s.dirty = true
	s.mu.Unlock()

	s.scheduleSave()
	return evicted
}

// Remove deletes all entries whose NotifID is in ids. Returns true if any were removed.
func (s *Store) Remove(ids []string) bool {
	if len(ids) == 0 {
		return false
	}
	drop := make(map[string]struct{}, len(ids))
	for _, id := range ids {
		drop[id] = struct{}{}
	}

	s.mu.Lock()
	filtered := make([]HistoryEntry, 0, len(s.entries))
	for _, e := range s.entries {
		if _, ok := drop[e.NotifID]; !ok {
			filtered = append(filtered, e)
		}
	}
	changed := len(filtered) != len(s.entries)
	if changed {
		s.entries = filtered
		s.dirty = true
	}
	s.mu.Unlock()

	if changed {
		s.scheduleSave()
	}
	return changed
}

// Clear removes all history entries.
func (s *Store) Clear() bool {
	s.mu.Lock()
	changed := len(s.entries) > 0
	s.entries = []HistoryEntry{}
	if changed {
		s.dirty = true
	}
	s.mu.Unlock()

	if changed {
		s.scheduleSave()
	}
	return changed
}

// Flush immediately writes any pending changes to disk.
func (s *Store) Flush() {
	s.mu.Lock()
	if s.saveTimer != nil {
		s.saveTimer.Stop()
		s.saveTimer = nil
	}
	if !s.dirty {
		s.mu.Unlock()
		return
	}
	snapshot := make([]HistoryEntry, len(s.entries))
	copy(snapshot, s.entries)
	s.dirty = false
	s.mu.Unlock()

	s.writeFile(snapshot)
}

// Close flushes pending writes and prevents further scheduled timers.
func (s *Store) Close() {
	s.mu.Lock()
	s.closed = true
	s.mu.Unlock()
	s.Flush()
}

func (s *Store) scheduleSave() {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.closed {
		return
	}
	if s.saveTimer != nil {
		s.saveTimer.Reset(saveDebounce)
		return
	}
	s.saveTimer = time.AfterFunc(saveDebounce, func() {
		s.Flush()
	})
}

func (s *Store) writeFile(entries []HistoryEntry) {
	if s.path == "" {
		return
	}
	dir := filepath.Dir(s.path)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		logger.Warnf("Notifications", "failed to create history dir %s: %v", dir, err)
		return
	}

	payload, err := json.Marshal(persistedHistory{Notifications: entries})
	if err != nil {
		logger.Warnf("Notifications", "failed to marshal history: %v", err)
		return
	}

	tmp, err := os.CreateTemp(dir, ".notification_history-*.json.tmp")
	if err != nil {
		logger.Warnf("Notifications", "failed to create temp history file: %v", err)
		return
	}
	tmpPath := tmp.Name()
	_, wErr := tmp.Write(payload)
	cErr := tmp.Close()
	if wErr != nil || cErr != nil {
		_ = os.Remove(tmpPath)
		logger.Warnf("Notifications", "failed to write temp history file (write=%v, close=%v)", wErr, cErr)
		return
	}

	if err := os.Rename(tmpPath, s.path); err != nil {
		_ = os.Remove(tmpPath)
		logger.Warnf("Notifications", "failed to rename history file: %v", err)
	}
}

func groupKeyForEntry(e HistoryEntry) string {
	for _, candidate := range []string{e.AppName, e.DesktopEntry, e.DisplayAppName} {
		if trimmed := strings.TrimSpace(candidate); trimmed != "" {
			return trimmed
		}
	}
	return "System"
}

// enforceCapsLocked evicts lowest urgency then oldest Timestamp until both
// maxPerGroup and maxTotal are satisfied. Caller must hold s.mu.
func (s *Store) enforceCapsLocked() bool {
	evicted := false

	// 1. Per-group cap
	counts := make(map[string]int)
	for _, e := range s.entries {
		counts[groupKeyForEntry(e)]++
	}
	for key, count := range counts {
		for count > s.maxPerGroup {
			idx := s.findEvictionIndexLocked(key)
			if idx < 0 {
				break
			}
			s.entries = append(s.entries[:idx], s.entries[idx+1:]...)
			count--
			evicted = true
		}
	}

	// 2. Total cap
	for len(s.entries) > s.maxTotal {
		idx := s.findEvictionIndexLocked("")
		if idx < 0 {
			break
		}
		s.entries = append(s.entries[:idx], s.entries[idx+1:]...)
		evicted = true
	}

	return evicted
}

// findEvictionIndexLocked returns the index of the entry with the lowest urgency,
// breaking ties by oldest Timestamp (and then furthest in the slice).
// If filterGroup is non-empty, only entries matching that group key are considered.
func (s *Store) findEvictionIndexLocked(filterGroup string) int {
	bestIdx := -1
	for i, e := range s.entries {
		if filterGroup != "" && groupKeyForEntry(e) != filterGroup {
			continue
		}
		if bestIdx == -1 {
			bestIdx = i
			continue
		}
		best := s.entries[bestIdx]
		if e.Urgency < best.Urgency {
			bestIdx = i
		} else if e.Urgency == best.Urgency && e.Timestamp <= best.Timestamp {
			bestIdx = i
		}
	}
	return bestIdx
}

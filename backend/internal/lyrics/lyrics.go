// Package lyrics exposes synchronized lyrics over the daemon socket.
// The heavy lifting (6 providers raced with word-sync priority, sidecar
// files, LRC/TTML/KRC parsing, SHA-256-keyed disk cache with negative TTL
// and word-sync upgrade retry) lives in github.com/duxlabs-dev/dux-go/lyrics.
// This package is a thin matushell IPC adapter around it, mirroring the
// Dux Shell core/internal/server/lyrics handler.
package lyrics

import (
	"context"
	"encoding/json"
	"net"
	"os"
	"path/filepath"
	"time"

	"github.com/duxlabs-dev/dux-go/lyrics"
	"matus/internal/logger"
	"matus/internal/server"
)

// Service wraps a dux-go lyrics client and registers the socket handlers.
type Service struct {
	srv    *server.Server
	client *lyrics.Client
}

// lyricsReply wraps a dux-go Result with the caller's correlation serial so
// stale in-flight replies can be discarded QML-side, plus the synced lines
// pre-shaped by shapeLines (grouped parts with inferred ends) and the
// deduplicated cue-time index the QML playback clock arms its timer from.
// `shaped`/`cueTimes` are always present (empty slices, never omitted) so
// QML can tell the daemon shaped a result, even if every line was filtered.
type lyricsReply struct {
	*lyrics.Result
	Serial   uint64        `json:"serial"`
	Shaped   []shapedGroup `json:"shaped"`
	CueTimes []cueTime     `json:"cueTimes"`
}

func newLyricsReply(result *lyrics.Result, serial uint64, trackLength float64) *lyricsReply {
	if result == nil {
		result = &lyrics.Result{}
	}
	shaped, cueTimes := shapeLines(result.Synced, result.Voices, trackLength)
	return &lyricsReply{Result: result, Serial: serial, Shaped: shaped, CueTimes: cueTimes}
}

// New creates and initializes the lyrics service.
func New(srv *server.Server) *Service {
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}
	cacheDir := filepath.Join(home, ".cache", "matushell", "lyrics")
	_ = os.MkdirAll(cacheDir, 0755)

	s := &Service{
		srv: srv,
		client: lyrics.New(lyrics.Options{
			CacheDir:  cacheDir,
			UserAgent: "matushell (Matushell Desktop Shell)",
		}),
	}
	s.registerHandlers()
	return s
}

// Close releases any resources held by the service.
func (s *Service) Close() {}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("fetch_lyrics", func(client net.Conn, raw []byte) error {
		var req FetchRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		reqID := server.RequestID(raw)
		s.srv.Go(func() {
			// No caller deadline needed: dux-go bounds every provider fetch
			// internally (12s lookup, 3s dial), so this goroutine always ends.
			result, err := s.client.Lookup(context.Background(), lyrics.Request{
				Title:     string(req.Title),
				Artist:    string(req.Artist),
				Album:     string(req.Album),
				Duration:  time.Duration(req.Duration) * time.Second,
				FileURL:   req.FileURL,
				CacheOnly: req.CacheOnly,
			})
			if err != nil {
				logger.Warnf("Lyrics", "Lookup failed for %s - %s: %v", req.Artist, req.Title, err)
				// Reply found:false (with serial) so QML resets its loading state
				_ = s.srv.ReplyWithID(client, reqID, "lyrics", newLyricsReply(&lyrics.Result{}, req.Serial, req.TrackLength))
				return
			}
			_ = s.srv.ReplyWithID(client, reqID, "lyrics", newLyricsReply(result, req.Serial, req.TrackLength))
			// Prune stale cache entries in the background, like Dux Shell does
			s.srv.Go(s.client.Prune)
		})
		return nil
	})
}

// Package mpris exposes MPRIS player state reads over the daemon socket.
// Quickshell's Mpris service fetches Position only on track, state and seek
// events and extrapolates from there, so a player whose Position lagged at
// fetch time stays off until the next seek. The lyrics service uses this
// action as its periodic truth probe.
package mpris

import (
	"context"
	"encoding/json"
	"fmt"
	"net"
	"sync"
	"time"

	"github.com/godbus/dbus/v5"

	"matus/internal/logger"
	"matus/internal/server"
)

const (
	playerIface  = "org.mpris.MediaPlayer2.Player"
	playerPath   = "/org/mpris/MediaPlayer2"
	propertyCall = "org.freedesktop.DBus.Properties.Get"
	probeTimeout = time.Second
	microsPerSec = 1e6
)

// positionRequest is an incoming probe for a player's current position.
type positionRequest struct {
	// BusName is the player's unique bus name (org.mpris.MediaPlayer2.* or
	// the :1.NN unique name Quickshell exposes as MprisPlayer.dbusName).
	BusName string `json:"busName"`
	// Serial is the caller's correlation id, echoed verbatim in the reply.
	Serial uint64 `json:"serial"`
}

// positionReply answers a probe with the player's Position in seconds.
type positionReply struct {
	Position float64 `json:"position"`
	Found    bool    `json:"found"`
	Serial   uint64  `json:"serial"`
}

// Service registers the MPRIS socket handlers and maintains a lazily
// initialized persistent session D-Bus connection.
type Service struct {
	srv       *server.Server
	mu        sync.Mutex
	conn      *dbus.Conn
	closed    bool
	connectFn func() (*dbus.Conn, error)
}

// connectSessionBus is the default connection factory (test seams may override).
func connectSessionBus() (*dbus.Conn, error) {
	return dbus.ConnectSessionBus()
}

// New creates and initializes the MPRIS service.
func New(srv *server.Server) *Service {
	s := &Service{
		srv:       srv,
		connectFn: connectSessionBus,
	}
	s.registerHandlers()
	return s
}

// Close releases the persistent session D-Bus connection if open.
func (s *Service) Close() {
	s.mu.Lock()
	s.closed = true
	conn := s.conn
	s.conn = nil
	s.mu.Unlock()

	if conn != nil {
		_ = conn.Close()
	}
}

func (s *Service) getConn() (*dbus.Conn, error) {
	s.mu.Lock()
	defer s.mu.Unlock()

	if s.closed {
		return nil, fmt.Errorf("mpris service closed")
	}
	if s.conn != nil && s.conn.Connected() {
		return s.conn, nil
	}
	if s.conn != nil {
		_ = s.conn.Close()
		s.conn = nil
	}
	connect := s.connectFn
	if connect == nil {
		connect = connectSessionBus
	}
	conn, err := connect()
	if err != nil {
		return nil, fmt.Errorf("session bus: %w", err)
	}
	s.conn = conn
	return conn, nil
}

func (s *Service) resetConn(bad *dbus.Conn) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.conn == bad && bad != nil {
		_ = bad.Close()
		s.conn = nil
	}
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("mpris_position", func(client net.Conn, raw []byte) error {
		var req positionRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		reqID := server.RequestID(raw)
		s.srv.Go(func() {
			reply := positionReply{Serial: req.Serial}
			position, err := s.probePosition(req.BusName)
			if err != nil {
				logger.Warnf("Mpris", "Position probe failed for %s: %v", req.BusName, err)
			} else {
				reply.Position = position
				reply.Found = true
			}
			_ = s.srv.ReplyWithID(client, reqID, "mpris_position", &reply)
		})
		return nil
	})
}

// probePosition reads org.mpris.MediaPlayer2.Player.Position (microseconds)
// over the persistent session bus connection and converts it to seconds.
// If the underlying connection dropped, it reconnects automatically and retries once.
func (s *Service) probePosition(busName string) (float64, error) {
	if busName == "" {
		return 0, fmt.Errorf("empty busName")
	}

	var lastErr error
	for attempt := 0; attempt < 2; attempt++ {
		conn, err := s.getConn()
		if err != nil {
			return 0, err
		}

		obj := conn.Object(busName, playerPath)
		ctx, cancel := context.WithTimeout(context.Background(), probeTimeout)
		position, err := readPosition(ctx, func(ctx context.Context) (dbus.Variant, error) {
			var value dbus.Variant
			err := obj.CallWithContext(ctx, propertyCall, 0, playerIface, "Position").Store(&value)
			return value, err
		})
		cancel()

		if err == nil {
			return position, nil
		}
		lastErr = err
		if !conn.Connected() {
			s.resetConn(conn)
			continue
		}
		break
	}
	return 0, fmt.Errorf("get Position: %w", lastErr)
}

func readPosition(ctx context.Context, fetch func(context.Context) (dbus.Variant, error)) (float64, error) {
	value, err := fetch(ctx)
	if err != nil {
		return 0, err
	}
	micros, ok := value.Value().(int64)
	if !ok {
		return 0, fmt.Errorf("unexpected Position type %T", value.Value())
	}
	return float64(micros) / microsPerSec, nil
}

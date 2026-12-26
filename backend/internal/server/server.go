package server

import (
	"bufio"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"os"
	"sync"
	"sync/atomic"
	"time"

	"matus/internal/about"
	"matus/internal/logger"
)

// writeTimeout bounds each socket write so a client that stopped reading can
// never wedge the broadcast goroutine or daemon shutdown.
const writeTimeout = 5 * time.Second

// clientConn serializes writes per connection: the metrics ticker, matugen
// goroutines, and action handlers can target the same socket concurrently,
// and interleaved writes corrupt the newline-delimited JSON framing.
type clientConn struct {
	conn      net.Conn
	mu        sync.Mutex
	lastReqID atomic.Value
}

func (c *clientConn) setLastReqID(id string) {
	c.lastReqID.Store(id)
}

func (c *clientConn) getLastReqID() string {
	if v := c.lastReqID.Load(); v != nil {
		if id, ok := v.(string); ok {
			return id
		}
	}
	return ""
}

func (c *clientConn) write(payload []byte) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	_ = c.conn.SetWriteDeadline(time.Now().Add(writeTimeout))
	_, err := c.conn.Write(payload)
	return err
}

// ActionHandler processes an incoming command payload from a client.
type ActionHandler func(client net.Conn, raw []byte) error

// Request represents the base structure of incoming command JSON.
type Request struct {
	Action string `json:"action"`
	ID     string `json:"req_id,omitempty"`
}

// OutgoingMessage represents standard downstream messages from daemon to clients.
type OutgoingMessage struct {
	Type string `json:"type"`
	ID   string `json:"req_id,omitempty"`
	Data any    `json:"data"`
}

// Server manages the Unix domain socket server and connected clients.
type Server struct {
	socketPath string
	listener   net.Listener
	clients    map[net.Conn]*clientConn
	clientsMu  sync.RWMutex
	clientSnap atomic.Pointer[[]*clientConn]
	handlers   map[string]ActionHandler
	handlersMu sync.RWMutex
	aboutCfg   atomic.Pointer[about.Config]
	quit       chan struct{}
	wg         sync.WaitGroup
	closed     bool
	closedMu   sync.RWMutex
}

// New creates a new Unix socket server instance.
func New(socketPath string) *Server {
	s := &Server{
		socketPath: socketPath,
		clients:    make(map[net.Conn]*clientConn),
		handlers:   make(map[string]ActionHandler),
		quit:       make(chan struct{}),
	}
	s.registerAboutHandler()
	return s
}

// SetAboutConfig stores build metadata used by the built-in get_about_info handler.
func (s *Server) SetAboutConfig(cfg about.Config) {
	c := cfg
	s.aboutCfg.Store(&c)
}

func (s *Server) registerAboutHandler() {
	s.RegisterHandler("get_about_info", func(client net.Conn, raw []byte) error {
		var req struct {
			CheckRemote bool `json:"checkRemote"`
		}
		if len(raw) > 0 {
			if err := json.Unmarshal(raw, &req); err != nil {
				return fmt.Errorf("invalid get_about_info payload: %w", err)
			}
		}
		reqID := RequestID(raw)
		var cfg about.Config
		if p := s.aboutCfg.Load(); p != nil {
			cfg = *p
		}
		s.Go(func() {
			ctx, cancel := context.WithCancel(context.Background())
			defer cancel()
			go func() {
				select {
				case <-s.quit:
					cancel()
				case <-ctx.Done():
				}
			}()
			info := about.Collect(ctx, cfg, req.CheckRemote)
			if err := s.ReplyWithID(client, reqID, "about_info", info); err != nil {
				logger.Debugf("Server", "Failed to send about_info reply: %v", err)
			}
		})
		return nil
	})
}

// RegisterHandler registers a callback for a specific incoming action name.
func (s *Server) RegisterHandler(action string, handler ActionHandler) {
	s.handlersMu.Lock()
	defer s.handlersMu.Unlock()
	s.handlers[action] = handler
}

// RequestID extracts the optional correlation req_id from a raw JSON request frame.
func RequestID(raw []byte) string {
	var req struct {
		ID string `json:"req_id"`
	}
	if len(raw) == 0 || json.Unmarshal(raw, &req) != nil {
		return ""
	}
	return req.ID
}

// HandleJSON registers an action handler that unmarshals the raw JSON request
// into Req before invoking fn.
func HandleJSON[Req any](s *Server, action string, fn func(client net.Conn, req Req) error) {
	s.RegisterHandler(action, func(client net.Conn, raw []byte) error {
		var req Req
		if len(raw) > 0 {
			if err := json.Unmarshal(raw, &req); err != nil {
				return fmt.Errorf("invalid %s payload: %w", action, err)
			}
		}
		return fn(client, req)
	})
}

// Go runs fn on a goroutine tracked by the server's WaitGroup, so Close waits
// for in-flight handler work instead of racing it at shutdown.
func (s *Server) Go(fn func()) {
	// Add must happen under the read lock: Close takes the write lock before
	// Wait, so no Add can land on a zero counter once draining has started.
	s.closedMu.RLock()
	defer s.closedMu.RUnlock()
	if s.closed {
		return
	}
	s.wg.Add(1)
	go func() {
		defer s.wg.Done()
		fn()
	}()
}

// Start begins listening on the Unix domain socket and accepting connections.
func (s *Server) Start() error {
	// Clean up any stale socket file from previous abnormal termination.
	if err := os.Remove(s.socketPath); err != nil && !os.IsNotExist(err) {
		return fmt.Errorf("failed to remove stale socket %s: %w", s.socketPath, err)
	}

	listener, err := net.Listen("unix", s.socketPath)
	if err != nil {
		return fmt.Errorf("failed to listen on socket %s: %w", s.socketPath, err)
	}
	s.listener = listener

	// Owner-only: the daemon executes commands on behalf of socket clients,
	// so it must never be reachable by other local users.
	if err := os.Chmod(s.socketPath, 0600); err != nil {
		logger.Warnf("Server", "failed to chmod socket %s: %v", s.socketPath, err)
	}

	logger.Infof("Server", "Listening on Unix socket: %s", s.socketPath)

	s.wg.Add(1)
	go s.acceptLoop()

	return nil
}

// acceptLoop accepts incoming connections until the server is closed.
func (s *Server) acceptLoop() {
	defer s.wg.Done()

	for {
		conn, err := s.listener.Accept()
		if err != nil {
			select {
			case <-s.quit:
				return
			default:
				logger.Errorf("Server", "Accept error: %v", err)
				return
			}
		}

		s.clientsMu.Lock()
		s.clients[conn] = &clientConn{conn: conn}
		s.publishClientsLocked()
		clientCount := len(s.clients)
		s.clientsMu.Unlock()

		logger.Debugf("Server", "New client connected (active clients: %d)", clientCount)

		s.wg.Add(1)
		go s.handleClient(conn)
	}
}

// handleClient reads newline-delimited JSON commands from a connected client.
func (s *Server) handleClient(conn net.Conn) {
	defer func() {
		s.removeClient(conn)
		_ = conn.Close()
		s.wg.Done()
	}()

	scanner := bufio.NewScanner(conn)
	// Support up to 1MB payloads (e.g. large images or batch lists if needed).
	buf := make([]byte, 64*1024)
	scanner.Buffer(buf, 1024*1024)

	for scanner.Scan() {
		line := scanner.Bytes()
		if len(line) == 0 {
			continue
		}

		var req Request
		if err := json.Unmarshal(line, &req); err != nil {
			logger.Warnf("Server", "Invalid JSON from client: %v (raw: %s)", err, string(line))
			continue
		}

		if req.Action == "" {
			logger.Warnf("Server", "Missing 'action' field in request: %s", string(line))
			continue
		}

		s.handlersMu.RLock()
		handler, exists := s.handlers[req.Action]
		s.handlersMu.RUnlock()

		if !exists {
			logger.Warnf("Server", "Unhandled action: %s", req.Action)
			continue
		}

		s.clientsMu.RLock()
		c := s.clients[conn]
		s.clientsMu.RUnlock()
		if c != nil {
			c.setLastReqID(req.ID)
		}

		raw := append([]byte(nil), line...)
		if err := handler(conn, raw); err != nil {
			logger.Errorf("Server", "Error executing handler for action %s: %v", req.Action, err)
		}
	}

	if err := scanner.Err(); err != nil && !errors.Is(err, io.EOF) && !errors.Is(err, net.ErrClosed) {
		logger.Warnf("Server", "Client scan error: %v", err)
	}
}

// Reply sends a typed message to a single client, serialized with broadcasts.
// If the client's most recent request carried a req_id, it is echoed automatically.
func (s *Server) Reply(conn net.Conn, msgType string, data any) error {
	c := s.lookupClient(conn)
	if c == nil {
		return fmt.Errorf("reply to unregistered client")
	}
	return s.replyTo(c, c.getLastReqID(), msgType, data)
}

// ReplyWithID sends a typed message with an explicit correlation req_id to a single client.
func (s *Server) ReplyWithID(conn net.Conn, id, msgType string, data any) error {
	c := s.lookupClient(conn)
	if c == nil {
		return fmt.Errorf("reply to unregistered client")
	}
	return s.replyTo(c, id, msgType, data)
}

func (s *Server) lookupClient(conn net.Conn) *clientConn {
	s.clientsMu.RLock()
	c := s.clients[conn]
	s.clientsMu.RUnlock()
	return c
}

func (s *Server) replyTo(c *clientConn, id, msgType string, data any) error {
	payload, err := json.Marshal(OutgoingMessage{
		Type: msgType,
		ID:   id,
		Data: data,
	})
	if err != nil {
		return err
	}
	return c.write(append(payload, '\n'))
}

// publishClientsLocked stores a fresh copy-on-write client slice snapshot.
// Caller must hold s.clientsMu.
func (s *Server) publishClientsLocked() {
	snap := make([]*clientConn, 0, len(s.clients))
	for _, c := range s.clients {
		snap = append(snap, c)
	}
	s.clientSnap.Store(&snap)
}

// removeClient safely untracks a client connection.
func (s *Server) removeClient(conn net.Conn) {
	s.clientsMu.Lock()
	delete(s.clients, conn)
	s.publishClientsLocked()
	clientCount := len(s.clients)
	s.clientsMu.Unlock()
	logger.Debugf("Server", "Client disconnected (active clients: %d)", clientCount)
}

// ClientCount returns the number of currently connected clients.
// Periodic producers (e.g. the metrics ticker) use it to skip work
// nobody is listening for.
func (s *Server) ClientCount() int {
	s.clientsMu.RLock()
	defer s.clientsMu.RUnlock()
	return len(s.clients)
}

// Broadcast sends a typed message payload as a newline-delimited JSON line to all clients.
func (s *Server) Broadcast(msgType string, data any) {
	snap := s.clientSnap.Load()
	if snap == nil || len(*snap) == 0 {
		return
	}

	payload, err := json.Marshal(OutgoingMessage{
		Type: msgType,
		Data: data,
	})
	if err != nil {
		logger.Errorf("Server", "Failed to marshal broadcast message (type: %s): %v", msgType, err)
		return
	}

	payload = append(payload, '\n')
	s.broadcastTo(*snap, payload)
}

// BroadcastRaw sends a pre-formatted, newline-terminated JSON payload to all
// connected clients without marshaling or locking the client map.
func (s *Server) BroadcastRaw(payload []byte) {
	snap := s.clientSnap.Load()
	if snap == nil || len(*snap) == 0 {
		return
	}
	s.broadcastTo(*snap, payload)
}

func (s *Server) broadcastTo(conns []*clientConn, payload []byte) {
	var failed []net.Conn
	for _, c := range conns {
		if writeErr := c.write(payload); writeErr != nil {
			logger.Warnf("Server", "Broadcast write error, dropping client: %v", writeErr)
			failed = append(failed, c.conn)
		}
	}

	// Drop clients whose writes fail so a dead connection cannot linger.
	for _, conn := range failed {
		s.removeClient(conn)
		_ = conn.Close()
	}
}

// Close stops the server, closes all client connections, and cleans up the socket file.
func (s *Server) Close() error {
	s.closedMu.Lock()
	if s.closed {
		s.closedMu.Unlock()
		return nil
	}
	s.closed = true
	s.closedMu.Unlock()

	close(s.quit)

	var err error
	if s.listener != nil {
		err = s.listener.Close()
	}

	s.clientsMu.Lock()
	for conn := range s.clients {
		_ = conn.Close()
	}
	s.clients = make(map[net.Conn]*clientConn)
	s.publishClientsLocked()
	s.clientsMu.Unlock()

	s.wg.Wait()

	if rmErr := os.Remove(s.socketPath); rmErr != nil && !os.IsNotExist(rmErr) {
		logger.Warnf("Server", "failed to remove socket file on close %s: %v", s.socketPath, rmErr)
	}

	logger.Infof("Server", "Server closed and socket cleaned up")
	return err
}

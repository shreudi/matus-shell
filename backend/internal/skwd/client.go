package skwd

import (
	"bufio"
	"context"
	"encoding/json"
	"fmt"
	"net"
	"os"
	"path/filepath"
	"sync"
	"sync/atomic"
	"time"

	"matus/internal/logger"
)

// Client manages the Unix domain socket connection to skwd-walld.
type Client struct {
	socketPath    string
	conn          net.Conn
	connMu        sync.RWMutex
	writeMu       sync.Mutex
	inFlight      map[uint64]chan *Response
	inFlightMu    sync.Mutex
	nextID        atomic.Uint64
	connected     atomic.Bool
	paused        atomic.Bool
	onEvent       func(Event)
	onStateChange func(bool)
	quit          chan struct{}
	nudge         chan struct{}
	closeOnce     sync.Once
}

// ResolveSocketPath mirrors wall-proto's resolution exactly
// (crates/wall-proto/src/socket.rs): walld CREATES its socket at
// $XDG_RUNTIME_DIR/skwd-wall-v2/wall.sock and honors SKWD_WALL_V2_SOCK.
func ResolveSocketPath() string {
	if sock := os.Getenv("SKWD_WALL_V2_SOCK"); sock != "" {
		return sock
	}
	if runtimeDir := os.Getenv("XDG_RUNTIME_DIR"); runtimeDir != "" {
		return filepath.Join(runtimeDir, "skwd-wall-v2", "wall.sock")
	}
	return filepath.Join(os.TempDir(), "skwd-wall-v2", "wall.sock")
}

// NewClient creates a new skwd IPC client.
func NewClient(socketPath string, onEvent func(Event), onStateChange func(bool)) *Client {
	if socketPath == "" {
		socketPath = ResolveSocketPath()
	}
	c := &Client{
		socketPath:    socketPath,
		inFlight:      make(map[uint64]chan *Response),
		onEvent:       onEvent,
		onStateChange: onStateChange,
		quit:          make(chan struct{}),
		nudge:         make(chan struct{}, 1),
	}
	return c
}

// SetPaused suspends or resumes background reconnect polling. When paused
// (e.g. after walld is intentionally unloaded), reconnectLoop waits for a
// nudge or Close instead of polling os.Stat every reconnectBackoff.
func (c *Client) SetPaused(paused bool) {
	c.paused.Store(paused)
	if !paused {
		c.Nudge()
	}
}

// Nudge wakes the reconnect loop so a just-created socket is picked up
// immediately instead of up to one backoff later.
func (c *Client) Nudge() {
	select {
	case c.nudge <- struct{}{}:
	default:
	}
}

// Start launches the background reconnect loop.
func (c *Client) Start() {
	go c.reconnectLoop()
}

// IsConnected returns whether the client is actively connected to wall.sock.
func (c *Client) IsConnected() bool {
	return c.connected.Load()
}

// Close disconnects and cleans up all in-flight calls and background loops.
func (c *Client) Close() error {
	c.closeOnce.Do(func() {
		close(c.quit)
		c.connMu.Lock()
		if c.conn != nil {
			_ = c.conn.Close()
			c.conn = nil
		}
		c.connected.Store(false)
		c.connMu.Unlock()

		c.failInFlight()
		if c.onStateChange != nil {
			c.onStateChange(false)
		}
	})
	return nil
}

// Call sends a JSON-RPC request and synchronously awaits the response or ctx cancellation.
func (c *Client) Call(ctx context.Context, method string, params any) (json.RawMessage, error) {
	if !c.connected.Load() {
		return nil, ErrNotConnected
	}

	id := c.nextID.Add(1)
	req := Request{
		Method: method,
		Params: params,
		ID:     id,
	}

	payload, err := json.Marshal(req)
	if err != nil {
		return nil, fmt.Errorf("failed to marshal request: %w", err)
	}
	payload = append(payload, '\n')

	ch := make(chan *Response, 1)
	c.inFlightMu.Lock()
	c.inFlight[id] = ch
	c.inFlightMu.Unlock()

	defer func() {
		c.inFlightMu.Lock()
		delete(c.inFlight, id)
		c.inFlightMu.Unlock()
	}()

	c.connMu.RLock()
	conn := c.conn
	c.connMu.RUnlock()

	if conn == nil {
		return nil, ErrNotConnected
	}

	c.writeMu.Lock()
	_ = conn.SetWriteDeadline(time.Now().Add(writeDeadline))
	_, writeErr := conn.Write(payload)
	c.writeMu.Unlock()

	if writeErr != nil {
		logger.Warnf("SKWD", "Socket write failed for method %s (id %d): %v", method, id, writeErr)
		_ = conn.Close()
		return nil, fmt.Errorf("write error: %w", writeErr)
	}

	select {
	case <-ctx.Done():
		return nil, ctx.Err()
	case <-c.quit:
		return nil, ErrClientClosed
	case resp, ok := <-ch:
		if !ok || resp == nil {
			return nil, ErrNotConnected
		}
		if resp.Error != nil {
			return nil, resp.Error
		}
		return resp.Result, nil
	}
}

func (c *Client) reconnectLoop() {
	for {
		select {
		case <-c.quit:
			return
		default:
		}

		if c.paused.Load() {
			select {
			case <-c.quit:
				return
			case <-c.nudge:
			}
			continue
		}

		if !c.connected.Load() {
			c.tryConnect()
		}

		select {
		case <-c.quit:
			return
		case <-c.nudge:
		case <-time.After(reconnectBackoff):
		}
	}
}

func (c *Client) tryConnect() {
	if _, err := os.Stat(c.socketPath); err != nil {
		// Socket file doesn't exist yet
		return
	}

	conn, err := net.Dial("unix", c.socketPath)
	if err != nil {
		return
	}

	// Close may have fired while we were dialing; discard the connection
	// instead of republishing it over Close's teardown.
	c.connMu.Lock()
	select {
	case <-c.quit:
		c.connMu.Unlock()
		_ = conn.Close()
		return
	default:
	}
	c.conn = conn
	c.connected.Store(true)
	c.connMu.Unlock()

	logger.Infof("SKWD", "Connected to skwd-walld at %s", c.socketPath)
	if c.onStateChange != nil {
		c.onStateChange(true)
	}

	// Auto-subscribe to all events
	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
		defer cancel()
		if _, err := c.Call(ctx, "subscribe", map[string]any{}); err != nil {
			logger.Warnf("SKWD", "Failed to subscribe to walld events: %v", err)
		} else {
			logger.Debugf("SKWD", "Subscribed to walld event stream")
		}
	}()

	// Read loop blocks until connection drops
	c.readLoop(conn)
}

func (c *Client) readLoop(conn net.Conn) {
	// Bounded scanner so a misbehaving walld cannot grow daemon memory with an
	// unbounded line
	scanner := bufio.NewScanner(conn)
	scanner.Buffer(make([]byte, 64*1024), maxWalldLineSize)
	for scanner.Scan() {
		line := scanner.Bytes()
		if len(line) == 0 {
			continue
		}
		c.handleLine(line)
	}
	if err := scanner.Err(); err != nil {
		logger.Warnf("SKWD", "Disconnected from skwd-walld socket: %v", err)
	}

	c.connMu.Lock()
	if c.conn == conn {
		_ = conn.Close()
		c.conn = nil
	}
	c.connected.Store(false)
	c.connMu.Unlock()

	c.failInFlight()
	if c.onStateChange != nil {
		c.onStateChange(false)
	}
}

func (c *Client) handleLine(raw []byte) {
	var in inboundLine
	if err := json.Unmarshal(raw, &in); err != nil {
		logger.Warnf("SKWD", "Malformed NDJSON line: %v (raw: %s)", err, string(raw))
		return
	}

	// Route 1: Outbound request response
	if in.ID != 0 {
		c.inFlightMu.Lock()
		ch, ok := c.inFlight[in.ID]
		if ok && ch != nil {
			select {
			case ch <- &Response{
				ID:     in.ID,
				Result: in.Result,
				Error:  in.Error,
			}:
			default:
			}
		}
		c.inFlightMu.Unlock()
		return
	}

	// Route 2: Server-pushed event
	if in.Event != "" {
		if c.onEvent != nil {
			c.onEvent(Event{
				Event: in.Event,
				Data:  in.Data,
			})
		}
	}
}

// failInFlight closes every pending call channel so blocked Call sites wake
// with ErrNotConnected
func (c *Client) failInFlight() {
	c.inFlightMu.Lock()
	defer c.inFlightMu.Unlock()

	for id, ch := range c.inFlight {
		close(ch)
		delete(c.inFlight, id)
	}
}

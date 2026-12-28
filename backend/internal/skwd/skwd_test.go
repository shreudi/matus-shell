package skwd

import (
	"bufio"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"

	"matus/internal/server"
)

func TestMain(m *testing.M) {
	// Re-exec guard: the on-demand spawn test runs this binary as a fake walld.
	if os.Getenv("SKWD_TEST_FAKE_WALLD") == "1" {
		runFakeWalld()
		return
	}
	os.Exit(m.Run())
}

// runFakeWalld serves a fake wall.sock under $XDG_RUNTIME_DIR until killed.
func runFakeWalld() {
	sockPath := filepath.Join(os.Getenv("XDG_RUNTIME_DIR"), "skwd-wall-v2", "wall.sock")
	if err := os.MkdirAll(filepath.Dir(sockPath), 0700); err != nil {
		os.Exit(1)
	}
	_ = os.Remove(sockPath)
	listener, err := net.Listen("unix", sockPath)
	if err != nil {
		os.Exit(1)
	}
	for {
		conn, err := listener.Accept()
		if err != nil {
			return
		}
		go func(c net.Conn) {
			defer func() { _ = c.Close() }()
			reader := bufio.NewReader(c)
			for {
				line, err := reader.ReadBytes('\n')
				if err != nil {
					return
				}
				var req Request
				if json.Unmarshal(line, &req) != nil {
					continue
				}
				resp := Response{ID: req.ID, Result: json.RawMessage(`{"ok":true}`)}
				data, _ := json.Marshal(resp)
				_, _ = c.Write(append(data, '\n'))
			}
		}(conn)
	}
}

func TestResolveSocketPath(t *testing.T) {
	tests := []struct {
		name       string
		envSock    string
		runtimeDir string
		wantPrefix string
	}{
		{
			name:       "custom socket override",
			envSock:    "/custom/socket.sock",
			wantPrefix: "/custom/socket.sock",
		},
		{
			name:       "xdg runtime dir",
			runtimeDir: "/run/user/1000",
			wantPrefix: "/run/user/1000/skwd-wall-v2/wall.sock",
		},
		{
			name:       "temp dir fallback",
			runtimeDir: "",
			wantPrefix: filepath.Join(os.TempDir(), "skwd-wall-v2", "wall.sock"),
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			origSock := os.Getenv("SKWD_WALL_V2_SOCK")
			origRuntime := os.Getenv("XDG_RUNTIME_DIR")
			defer func() {
				_ = os.Setenv("SKWD_WALL_V2_SOCK", origSock)
				_ = os.Setenv("XDG_RUNTIME_DIR", origRuntime)
			}()

			_ = os.Setenv("SKWD_WALL_V2_SOCK", tt.envSock)
			_ = os.Setenv("XDG_RUNTIME_DIR", tt.runtimeDir)

			got := ResolveSocketPath()
			if got != tt.wantPrefix {
				t.Errorf("ResolveSocketPath() = %q; want %q", got, tt.wantPrefix)
			}
		})
	}
}

func TestClientCallAndResponse(t *testing.T) {
	tmpDir := t.TempDir()
	sockPath := filepath.Join(tmpDir, "mock_wall.sock")

	listener, err := net.Listen("unix", sockPath)
	if err != nil {
		t.Fatalf("failed to listen on mock socket: %v", err)
	}
	defer func() { _ = listener.Close() }()

	// Mock server that echoes results
	go func() {
		conn, err := listener.Accept()
		if err != nil {
			return
		}
		defer func() { _ = conn.Close() }()

		reader := bufio.NewReader(conn)
		for {
			line, err := reader.ReadBytes('\n')
			if err != nil {
				return
			}

			var req Request
			if err := json.Unmarshal(line, &req); err != nil {
				continue
			}

			// Respond with dummy success
			resp := Response{
				ID:     req.ID,
				Result: json.RawMessage(fmt.Sprintf(`{"methodEcho":"%s","ok":true}`, req.Method)),
			}
			data, _ := json.Marshal(resp)
			data = append(data, '\n')
			_, _ = conn.Write(data)
		}
	}()

	client := NewClient(sockPath, nil, nil)
	client.Start()
	defer func() { _ = client.Close() }()

	// Wait briefly for connection
	for i := 0; i < 20; i++ {
		if client.IsConnected() {
			break
		}
		time.Sleep(50 * time.Millisecond)
	}

	if !client.IsConnected() {
		t.Fatalf("client failed to connect to mock socket")
	}

	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()

	res, err := client.Call(ctx, "wall.test", map[string]any{"hello": "world"})
	if err != nil {
		t.Fatalf("client.Call returned error: %v", err)
	}

	var parsed map[string]any
	if err := json.Unmarshal(res, &parsed); err != nil {
		t.Fatalf("failed to parse result: %v", err)
	}

	if parsed["methodEcho"] != "wall.test" || parsed["ok"] != true {
		t.Errorf("unexpected call result: %+v", parsed)
	}
}

func TestClientEventDispatch(t *testing.T) {
	tmpDir := t.TempDir()
	sockPath := filepath.Join(tmpDir, "mock_event_wall.sock")

	listener, err := net.Listen("unix", sockPath)
	if err != nil {
		t.Fatalf("failed to listen on mock socket: %v", err)
	}
	defer func() { _ = listener.Close() }()

	eventReceived := make(chan Event, 1)

	client := NewClient(sockPath, func(ev Event) {
		eventReceived <- ev
	}, nil)

	go func() {
		conn, err := listener.Accept()
		if err != nil {
			return
		}
		defer func() { _ = conn.Close() }()

		// Give client time to read and send an event
		time.Sleep(100 * time.Millisecond)
		eventPayload := []byte(`{"event":"skwd.wall.applied","data":{"key":"test","output":"DP-3"}}` + "\n")
		_, _ = conn.Write(eventPayload)
	}()

	client.Start()
	defer func() { _ = client.Close() }()

	select {
	case ev := <-eventReceived:
		if ev.Event != "skwd.wall.applied" {
			t.Errorf("expected event skwd.wall.applied, got %q", ev.Event)
		}
		var data map[string]any
		_ = json.Unmarshal(ev.Data, &data)
		if data["output"] != "DP-3" {
			t.Errorf("expected output DP-3, got %+v", data)
		}
	case <-time.After(3 * time.Second):
		t.Fatalf("timed out waiting for event dispatch")
	}
}

// recordedCall is one wall.* request observed by the mock walld server.
type recordedCall struct {
	Method string
	Params map[string]any
}

// startMockWalld serves a fake wall.sock that answers every request with an
// empty success result and records wall.* methods for assertions. The returned
// stop function drops the listener AND the accepted connections, simulating a
// walld crash; call it again on the same path to simulate a restart.
func startMockWalld(t *testing.T, sockPath string) (chan recordedCall, func()) {
	t.Helper()
	listener, err := net.Listen("unix", sockPath)
	if err != nil {
		t.Fatalf("failed to listen on mock socket: %v", err)
	}

	recorded := make(chan recordedCall, 16)
	var mu sync.Mutex
	conns := make([]net.Conn, 0, 4)
	stopped := false
	go func() {
		for {
			conn, err := listener.Accept()
			if err != nil {
				return
			}
			mu.Lock()
			if stopped {
				mu.Unlock()
				_ = conn.Close()
				continue
			}
			conns = append(conns, conn)
			mu.Unlock()
			go func(c net.Conn) {
				defer func() { _ = c.Close() }()
				reader := bufio.NewReader(c)
				for {
					line, err := reader.ReadBytes('\n')
					if err != nil {
						return
					}
					var req Request
					if err := json.Unmarshal(line, &req); err != nil {
						continue
					}
					resp := Response{ID: req.ID, Result: json.RawMessage(`{"ok":true}`)}
					data, _ := json.Marshal(resp)
					_, _ = c.Write(append(data, '\n'))
					if strings.HasPrefix(req.Method, "wall.") && req.Method != "wall.list" {
						params, _ := req.Params.(map[string]any)
						recorded <- recordedCall{Method: req.Method, Params: params}
					}
				}
			}(conn)
		}
	}()

	// stop simulates a walld crash: drop the listener, the socket file, and
	// every accepted connection so the client's read loop hits EOF.
	stop := func() {
		mu.Lock()
		stopped = true
		for _, c := range conns {
			_ = c.Close()
		}
		mu.Unlock()
		_ = listener.Close()
		_ = os.Remove(sockPath)
	}
	t.Cleanup(stop)
	return recorded, stop
}

// awaitCall reads the next recorded wall.* call, failing on timeout.
func awaitCall(t *testing.T, recorded chan recordedCall) recordedCall {
	t.Helper()
	select {
	case call := <-recorded:
		return call
	case <-time.After(3 * time.Second):
		t.Fatalf("timed out waiting for a wall.* call")
		return recordedCall{}
	}
}

func TestClientReconnectAfterServerDrop(t *testing.T) {
	tmpDir := t.TempDir()
	sockPath := filepath.Join(tmpDir, "mock_reconnect_wall.sock")

	_, stopWalldMock := startMockWalld(t, sockPath)

	stateChanges := make(chan bool, 4)
	client := NewClient(sockPath, nil, func(connected bool) {
		stateChanges <- connected
	})
	client.Start()
	defer func() { _ = client.Close() }()

	waitForState(t, stateChanges, true, "initial connect")

	stopWalldMock()
	awaitState(t, stateChanges, false, 5*time.Second, "disconnect after server drop")

	// Restart walld on the same path; the reconnect loop must recover.
	startMockWalld(t, sockPath)
	waitForState(t, stateChanges, true, "reconnect after walld restart")

	// The reconnected client must be usable: a Call round-trips.
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	if _, err := client.Call(ctx, "wall.outputs", map[string]any{}); err != nil {
		t.Fatalf("Call after reconnect failed: %v", err)
	}
}

// waitForState fails unless the next state change is the wanted one.
func waitForState(t *testing.T, ch chan bool, want bool, label string) {
	t.Helper()
	select {
	case got := <-ch:
		if got != want {
			t.Fatalf("%s: state = %v; want %v", label, got, want)
		}
	case <-time.After(5 * time.Second):
		t.Fatalf("%s: timed out waiting for state %v", label, want)
	}
}

// awaitState tolerates other transitions in between while polling for want.
func awaitState(t *testing.T, ch chan bool, want bool, timeout time.Duration, label string) {
	t.Helper()
	deadline := time.After(timeout)
	for {
		select {
		case got := <-ch:
			if got == want {
				return
			}
		case <-deadline:
			t.Fatalf("%s: timed out waiting for state %v", label, want)
		}
	}
}

func TestClientMalformedLineAndRPCError(t *testing.T) {
	tmpDir := t.TempDir()
	sockPath := filepath.Join(tmpDir, "mock_garbage_wall.sock")

	listener, err := net.Listen("unix", sockPath)
	if err != nil {
		t.Fatalf("failed to listen on mock socket: %v", err)
	}
	defer func() { _ = listener.Close() }()

	// Server: one garbage line first, then an RPC error response for the call.
	go func() {
		conn, err := listener.Accept()
		if err != nil {
			return
		}
		defer func() { _ = conn.Close() }()

		reader := bufio.NewReader(conn)
		for {
			line, err := reader.ReadBytes('\n')
			if err != nil {
				return
			}
			var req Request
			if json.Unmarshal(line, &req) != nil {
				continue
			}
			_, _ = conn.Write([]byte("@@@ not json @@@\n"))
			resp := Response{ID: req.ID, Error: &RPCError{Code: 42, Message: "boom"}}
			data, _ := json.Marshal(resp)
			_, _ = conn.Write(append(data, '\n'))
		}
	}()

	client := NewClient(sockPath, nil, nil)
	client.Start()
	defer func() { _ = client.Close() }()

	for i := 0; i < 20; i++ {
		if client.IsConnected() {
			break
		}
		time.Sleep(50 * time.Millisecond)
	}
	if !client.IsConnected() {
		t.Fatalf("client failed to connect to mock socket")
	}

	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	_, err = client.Call(ctx, "wall.apply", map[string]any{})
	if err == nil {
		t.Fatal("expected RPC error, got nil")
	}
	var rpcErr *RPCError
	if !errors.As(err, &rpcErr) {
		t.Fatalf("expected *RPCError, got %T: %v", err, err)
	}
	if rpcErr.Code != 42 || rpcErr.Message != "boom" {
		t.Errorf("unexpected RPC error: %+v", rpcErr)
	}

	// The malformed line must not have killed the connection: a second call
	// still round-trips (garbage precedes every response here).
	_, err = client.Call(ctx, "wall.outputs", map[string]any{})
	var secondErr *RPCError
	if !errors.As(err, &secondErr) {
		t.Fatalf("connection did not survive malformed line: %v", err)
	}
}

func TestClientEventBufferReuse(t *testing.T) {
	tmpDir := t.TempDir()
	sockPath := filepath.Join(tmpDir, "mock_reuse_wall.sock")

	listener, err := net.Listen("unix", sockPath)
	if err != nil {
		t.Fatalf("failed to listen on mock socket: %v", err)
	}
	defer func() { _ = listener.Close() }()

	events := make(chan Event, 2)
	client := NewClient(sockPath, func(ev Event) {
		events <- ev
	}, nil)

	go func() {
		conn, err := listener.Accept()
		if err != nil {
			return
		}
		defer func() { _ = conn.Close() }()

		time.Sleep(100 * time.Millisecond)
		// Two events in ONE write: the read loop's buffer is reused between
		// lines, so the second event's payload must arrive intact.
		first := []byte("{\"event\":\"skwd.wall.applied\",\"data\":{\"path\":\"/a.mp4\"}}\n")
		second := []byte("{\"event\":\"skwd.wall.applied\",\"data\":{\"path\":\"/much/longer/path/that/would/corrupt-if-reused-wrong/b.mp4\"}}\n")
		_, _ = conn.Write(append(first, second...))
	}()

	client.Start()
	defer func() { _ = client.Close() }()

	got := make([]Event, 0, 2)
	deadline := time.After(3 * time.Second)
	for len(got) < 2 {
		select {
		case ev := <-events:
			got = append(got, ev)
		case <-deadline:
			t.Fatalf("timed out waiting for both events (got %d)", len(got))
		}
	}

	var secondData map[string]any
	if err := json.Unmarshal(got[1].Data, &secondData); err != nil {
		t.Fatalf("second event payload corrupted (buffer reuse?): %v", err)
	}
	if secondData["path"] != "/much/longer/path/that/would/corrupt-if-reused-wrong/b.mp4" {
		t.Errorf("second event path = %v", secondData["path"])
	}
}

func TestClientNudgeBeatsReconnectBackoff(t *testing.T) {
	sockPath := filepath.Join(t.TempDir(), "nudge_wall.sock")

	client := NewClient(sockPath, nil, nil)
	client.Start()
	defer func() { _ = client.Close() }()

	// Let the first poll fail against the missing socket.
	time.Sleep(200 * time.Millisecond)

	_, stop := startMockWalld(t, sockPath)
	defer stop()
	client.Nudge()

	// Without the nudge the next poll would land up to 2s after the socket
	// appeared; the nudge must pull the connect inside a fraction of that.
	deadline := time.Now().Add(1200 * time.Millisecond)
	for !client.IsConnected() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if !client.IsConnected() {
		t.Fatal("nudge did not trigger a connection within 1.2s")
	}
}

func TestServiceHandlers(t *testing.T) {
	// Isolate from the live session before New(): the constructor resolves the
	// real walld socket, EnsureSkwdConfig writes the real user config, and the
	// boot goroutine would spawn a real walld if one were on PATH. A stripped
	// PATH hides the skwd-walld binary so nothing spawns.
	tmpDir := t.TempDir()
	t.Setenv("XDG_CONFIG_HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("HOME", tmpDir)
	t.Setenv("PATH", tmpDir)

	daemonSockPath := filepath.Join(tmpDir, "matus_daemon_test.sock")
	srv := server.New(daemonSockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("failed to start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := New(srv)
	defer svc.Close()

	// Connect client to daemon socket
	clientConn, err := net.Dial("unix", daemonSockPath)
	if err != nil {
		t.Fatalf("failed to connect to daemon socket: %v", err)
	}
	defer func() { _ = clientConn.Close() }()

	reader := bufio.NewReader(clientConn)

	// Send skwd_status action
	reqPayload := []byte(`{"action":"skwd_status"}` + "\n")
	if _, err := clientConn.Write(reqPayload); err != nil {
		t.Fatalf("failed to send skwd_status: %v", err)
	}

	replyLine, err := reader.ReadBytes('\n')
	if err != nil {
		t.Fatalf("failed to read reply: %v", err)
	}

	var msg server.OutgoingMessage
	if err := json.Unmarshal(replyLine, &msg); err != nil {
		t.Fatalf("failed to unmarshal reply message: %v", err)
	}

	if msg.Type != "skwd_status" {
		t.Errorf("expected reply type skwd_status, got %q", msg.Type)
	}

	dataMap, ok := msg.Data.(map[string]any)
	if !ok {
		t.Fatalf("expected data map in reply, got %T", msg.Data)
	}

	if _, hasAvailable := dataMap["available"]; !hasAvailable {
		t.Errorf("expected 'available' key in skwd_status data")
	}
	if outputs, hasOutputs := dataMap["outputs"]; !hasOutputs || outputs == nil {
		t.Errorf("expected outputs to default to an array (not null/absent), got %v", outputs)
	}

	// Send skwd_stop action
	stopPayload := []byte(`{"action":"skwd_stop"}` + "\n")
	if _, err := clientConn.Write(stopPayload); err != nil {
		t.Fatalf("failed to send skwd_stop: %v", err)
	}

	var stopMsg server.OutgoingMessage
	for {
		stopReplyLine, err := reader.ReadBytes('\n')
		if err != nil {
			t.Fatalf("failed to read stop reply: %v", err)
		}
		if err := json.Unmarshal(stopReplyLine, &stopMsg); err != nil {
			continue
		}
		if stopMsg.Type == "skwd_stop_reply" {
			break
		}
	}

	if stopMsg.Type != "skwd_stop_reply" {
		t.Errorf("expected reply type skwd_stop_reply, got %q", stopMsg.Type)
	}

	// Send skwd_we_list action
	weListPayload := []byte(`{"action":"skwd_we_list"}` + "\n")
	if _, err := clientConn.Write(weListPayload); err != nil {
		t.Fatalf("failed to send skwd_we_list: %v", err)
	}

	var weMsg server.OutgoingMessage
	for {
		weReplyLine, err := reader.ReadBytes('\n')
		if err != nil {
			t.Fatalf("failed to read we list reply: %v", err)
		}
		if err := json.Unmarshal(weReplyLine, &weMsg); err != nil {
			continue
		}
		if weMsg.Type == "skwd_we_list_reply" {
			break
		}
	}

	if weMsg.Type != "skwd_we_list_reply" {
		t.Errorf("expected reply type skwd_we_list_reply, got %q", weMsg.Type)
	}
}

func TestHandleApplySpawnsUnloadedWalld(t *testing.T) {
	// Regression: an explicit apply must clear the respawn suppression and
	// spawn walld on demand.
	tmpDir := t.TempDir()
	t.Setenv("XDG_CONFIG_HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("HOME", tmpDir)

	binDir := t.TempDir()
	fake := filepath.Join(binDir, "skwd-walld")
	script := fmt.Sprintf("#!/bin/sh\nSKWD_TEST_FAKE_WALLD=1 exec %q\n", os.Args[0])
	if err := os.WriteFile(fake, []byte(script), 0755); err != nil {
		t.Fatalf("failed to write fake walld: %v", err)
	}
	t.Setenv("PATH", binDir)
	daemonSockPath := filepath.Join(tmpDir, "matus_daemon_test.sock")
	srv := server.New(daemonSockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("failed to start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := New(srv)
	defer svc.Close()

	// Arm the unload the way a static apply / Game Mode would.
	svc.supervisor.StopTemporarily()

	clientConn, err := net.Dial("unix", daemonSockPath)
	if err != nil {
		t.Fatalf("failed to connect to daemon socket: %v", err)
	}
	defer func() { _ = clientConn.Close() }()
	reader := bufio.NewReader(clientConn)

	if _, err := clientConn.Write([]byte(`{"action":"skwd_apply","path":"/home/u/wall.mp4","output":"*"}` + "\n")); err != nil {
		t.Fatalf("failed to send skwd_apply: %v", err)
	}

	var reply server.OutgoingMessage
	deadline := time.After(15 * time.Second)
	for {
		lineCh := make(chan struct{})
		go func() {
			defer close(lineCh)
			line, err := reader.ReadBytes('\n')
			if err != nil {
				return
			}
			_ = json.Unmarshal(line, &reply)
		}()
		select {
		case <-lineCh:
		case <-deadline:
			t.Fatalf("timed out waiting for skwd_apply_reply (connected=%v running=%v)", svc.client.IsConnected(), svc.supervisor.IsRunning())
		}
		if reply.Type == "skwd_apply_reply" {
			break
		}
	}

	dataMap, ok := reply.Data.(map[string]any)
	if !ok {
		t.Fatalf("expected data map in reply, got %T", reply.Data)
	}
	if dataMap["ok"] != true {
		t.Fatalf("apply did not succeed after on-demand spawn: %v", dataMap["error"])
	}
	if !svc.client.IsConnected() {
		t.Error("client not connected after on-demand spawn")
	}
	if !svc.supervisor.IsRunning() {
		t.Error("supervisor not running after on-demand spawn")
	}
}

func TestHandleApplyMissingPathReply(t *testing.T) {
	// Same isolation contract as TestServiceHandlers.
	tmpDir := t.TempDir()
	t.Setenv("XDG_CONFIG_HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("HOME", tmpDir)
	t.Setenv("PATH", tmpDir)

	daemonSockPath := filepath.Join(tmpDir, "matus_daemon_test.sock")
	srv := server.New(daemonSockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("failed to start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := New(srv)
	defer svc.Close()

	clientConn, err := net.Dial("unix", daemonSockPath)
	if err != nil {
		t.Fatalf("failed to connect to daemon socket: %v", err)
	}
	defer func() { _ = clientConn.Close() }()

	reader := bufio.NewReader(clientConn)

	if _, err := clientConn.Write([]byte(`{"action":"skwd_apply"}` + "\n")); err != nil {
		t.Fatalf("failed to send skwd_apply: %v", err)
	}

	var reply server.OutgoingMessage
	deadline := time.After(3 * time.Second)
	for {
		lineCh := make(chan struct{})
		go func() {
			defer close(lineCh)
			line, err := reader.ReadBytes('\n')
			if err != nil {
				return
			}
			_ = json.Unmarshal(line, &reply)
		}()
		select {
		case <-lineCh:
		case <-deadline:
			t.Fatalf("timed out waiting for skwd_apply_reply")
		}
		if reply.Type == "skwd_apply_reply" {
			break
		}
	}

	dataMap, ok := reply.Data.(map[string]any)
	if !ok {
		t.Fatalf("expected data map in reply, got %T", reply.Data)
	}
	if dataMap["ok"] != false {
		t.Errorf("ok = %v; want false", dataMap["ok"])
	}
	if dataMap["error"] != "path is required" {
		t.Errorf("error = %v; want %q", dataMap["error"], "path is required")
	}
}

// handleStop must forward wall.set_paused{paused:true} to a connected walld
// and never unload it: repeated stops keep walld warm with no suppression
// armed — the pause-only contract the launcher-preview handoff relies on.
func TestHandleStopForwardsPauseAndStaysWarm(t *testing.T) {
	recorded, svc := newReconcileHarness(t, `{"wallpaper":{"path":"file:///home/u/wall.mp4","enabled":true,"parallaxEnabled":false}}`)

	// Drain the connect-triggered reconcile apply.
	awaitCall(t, recorded)

	client, serverConn := net.Pipe()
	defer func() { _ = client.Close() }()
	defer func() { _ = serverConn.Close() }()
	// Drain the reply writes so Reply never blocks on the unbuffered pipe.
	go func() {
		buf := make([]byte, 4096)
		for {
			if _, err := serverConn.Read(buf); err != nil {
				return
			}
		}
	}()

	for i := 0; i < 2; i++ {
		if err := svc.handleStop(client, nil); err != nil {
			t.Fatalf("handleStop %d returned error: %v", i, err)
		}
		call := awaitCall(t, recorded)
		if call.Method != "wall.set_paused" {
			t.Fatalf("stop %d sent %q; want wall.set_paused", i, call.Method)
		}
		if call.Params["paused"] != true {
			t.Errorf("stop %d paused = %v; want true", i, call.Params["paused"])
		}
	}

	if svc.supervisor.userStopped.Load() {
		t.Error("handleStop armed the unload suppression; it must stay pause-only")
	}
	if !svc.client.IsConnected() {
		t.Error("walld disconnected after handleStop; it must stay warm")
	}
}

// A Call still in flight when walld drops must fail fast with
// ErrNotConnected (failInFlight) instead of hanging until its ctx deadline —
// handleApply callers otherwise wait out the full 5s on a dead socket.
func TestClientCallFailsWhenServerDropsMidFlight(t *testing.T) {
	tmpDir := t.TempDir()
	sockPath := filepath.Join(tmpDir, "mock_midflight_wall.sock")

	// Server accepts and never replies: the call stays in flight.
	listener, err := net.Listen("unix", sockPath)
	if err != nil {
		t.Fatalf("failed to listen on mock socket: %v", err)
	}
	drop := make(chan struct{})
	go func() {
		conn, err := listener.Accept()
		if err != nil {
			return
		}
		<-drop
		_ = conn.Close()
	}()

	client := NewClient(sockPath, nil, nil)
	client.Start()
	defer func() { _ = client.Close() }()

	for i := 0; i < 20; i++ {
		if client.IsConnected() {
			break
		}
		time.Sleep(50 * time.Millisecond)
	}
	if !client.IsConnected() {
		t.Fatalf("client failed to connect to mock socket")
	}

	callDone := make(chan error, 1)
	go func() {
		// Long ctx: only the socket drop can wake this call in time.
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		_, err := client.Call(ctx, "wall.apply", map[string]any{})
		callDone <- err
	}()

	// Let the request get written, then crash walld: drop the socket file and
	// the connection so the read loop hits EOF and failInFlight fires.
	time.Sleep(200 * time.Millisecond)
	_ = os.Remove(sockPath)
	close(drop)
	_ = listener.Close()

	select {
	case err := <-callDone:
		if !errors.Is(err, ErrNotConnected) {
			t.Fatalf("mid-flight Call error = %v; want ErrNotConnected", err)
		}
	case <-time.After(2 * time.Second):
		t.Fatal("mid-flight Call hung after server drop; failInFlight never fired")
	}
}

func waitForReply(t *testing.T, reader *bufio.Reader, replyType string) server.OutgoingMessage {
	t.Helper()
	var reply server.OutgoingMessage
	deadline := time.After(10 * time.Second)
	for {
		lineCh := make(chan struct{})
		go func() {
			defer close(lineCh)
			line, err := reader.ReadBytes('\n')
			if err != nil {
				return
			}
			_ = json.Unmarshal(line, &reply)
		}()
		select {
		case <-lineCh:
		case <-deadline:
			t.Fatalf("timed out waiting for %s", replyType)
		}
		if reply.Type == replyType {
			return reply
		}
	}
}

// seedWESceneItem builds a fake WE workshop item and points the matushell
// config at it, so currentWEScene() resolves to a scene.
func seedWESceneItem(t *testing.T) {
	t.Helper()
	library := t.TempDir()
	workshop := filepath.Join(library, "steamapps", "workshop", "content", "431960", "12345")
	if err := os.MkdirAll(workshop, 0700); err != nil {
		t.Fatalf("failed to create workshop dir: %v", err)
	}
	if err := os.WriteFile(filepath.Join(workshop, "project.json"), []byte(`{"title":"Demo","type":"scene"}`), 0600); err != nil {
		t.Fatalf("failed to write project.json: %v", err)
	}
	t.Setenv("STEAM_WORKSHOP_DIR", library)
	seedMatushellConfig(t, `{"wallpaper":{"path":"we:12345","enabled":true,"parallaxEnabled":false}}`)
}

func TestHandleBatteryRestartsWalld(t *testing.T) {
	tmpDir := t.TempDir()
	t.Setenv("XDG_CONFIG_HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("HOME", tmpDir)

	// Fake walld serving wall.sock from this test binary
	binDir := t.TempDir()
	fake := filepath.Join(binDir, "skwd-walld")
	script := fmt.Sprintf("#!/bin/sh\nSKWD_TEST_FAKE_WALLD=1 exec %q\n", os.Args[0])
	if err := os.WriteFile(fake, []byte(script), 0755); err != nil {
		t.Fatalf("failed to write fake walld: %v", err)
	}
	t.Setenv("PATH", binDir)

	// Spawn with reported AC, applied wallpaper is a WE scene
	seedWESceneItem(t)

	daemonSockPath := filepath.Join(tmpDir, "matus_daemon_test.sock")
	srv := server.New(daemonSockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("failed to start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := New(srv)
	defer svc.Close()

	if err := svc.supervisor.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning: %v", err)
	}
	if !svc.waitConnected(walldBootTimeout) {
		t.Fatal("fake walld never connected")
	}

	// Flip to battery: env is now stale, skwd_battery must restart walld.
	clientConn, err := net.Dial("unix", daemonSockPath)
	if err != nil {
		t.Fatalf("failed to connect to daemon socket: %v", err)
	}
	defer func() { _ = clientConn.Close() }()
	reader := bufio.NewReader(clientConn)

	if _, err := clientConn.Write([]byte(`{"action":"skwd_battery","on_battery":true,"paused":false}` + "\n")); err != nil {
		t.Fatalf("failed to send skwd_battery: %v", err)
	}

	reply := waitForReply(t, reader, "skwd_battery_reply")
	dataMap, ok := reply.Data.(map[string]any)
	if !ok || dataMap["ok"] != true {
		t.Fatalf("skwd_battery_reply not ok: %v", reply.Data)
	}
	if dataMap["restart"] != true {
		t.Fatalf("expected a restart, got %v", dataMap)
	}

	deadline := time.Now().Add(3 * time.Second)
	for !svc.supervisor.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if !svc.supervisor.IsRunning() {
		t.Fatal("walld not running after battery restart")
	}
	svc.supervisor.mu.Lock()
	restartedClamp := svc.supervisor.spawnedClamp
	svc.supervisor.mu.Unlock()
	if !restartedClamp {
		t.Fatal("restarted walld does not carry battery scene env")
	}

	// A paused sync must not trigger another restart (restartedBattery matches,
	// but assert the reply path: paused replies early without restart).
	if _, err := clientConn.Write([]byte(`{"action":"skwd_battery","on_battery":true,"paused":true}` + "\n")); err != nil {
		t.Fatalf("failed to send paused skwd_battery: %v", err)
	}
	reply = waitForReply(t, reader, "skwd_battery_reply")
	dataMap, ok = reply.Data.(map[string]any)
	if !ok || dataMap["ok"] != true {
		t.Fatalf("paused skwd_battery_reply not ok: %v", reply.Data)
	}
	if _, restarted := dataMap["restart"]; restarted {
		t.Fatalf("paused sync must not restart walld: %v", dataMap)
	}
}

func TestHandleBatteryRefreshForcesRestart(t *testing.T) {
	tmpDir := t.TempDir()
	t.Setenv("XDG_CONFIG_HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("HOME", tmpDir)

	binDir := t.TempDir()
	fake := filepath.Join(binDir, "skwd-walld")
	script := fmt.Sprintf("#!/bin/sh\nSKWD_TEST_FAKE_WALLD=1 exec %q\n", os.Args[0])
	if err := os.WriteFile(fake, []byte(script), 0755); err != nil {
		t.Fatalf("failed to write fake walld: %v", err)
	}
	t.Setenv("PATH", binDir)

	seedWESceneItem(t)

	daemonSockPath := filepath.Join(tmpDir, "matus_daemon_test.sock")
	srv := server.New(daemonSockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("failed to start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := New(srv)
	defer svc.Close()

	if err := svc.supervisor.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning: %v", err)
	}
	if !svc.waitConnected(walldBootTimeout) {
		t.Fatal("fake walld never connected")
	}

	svc.supervisor.mu.Lock()
	firstPid := svc.supervisor.cmd.Process.Pid
	svc.supervisor.mu.Unlock()

	// No power flip and paused, but refresh must restart: a settings toggle
	// applies immediately instead of waiting for the next shell launch.
	clientConn, err := net.Dial("unix", daemonSockPath)
	if err != nil {
		t.Fatalf("failed to connect to daemon socket: %v", err)
	}
	defer func() { _ = clientConn.Close() }()
	reader := bufio.NewReader(clientConn)

	if _, err := clientConn.Write([]byte(`{"action":"skwd_battery","on_battery":false,"paused":true,"refresh":true}` + "\n")); err != nil {
		t.Fatalf("failed to send skwd_battery refresh: %v", err)
	}

	reply := waitForReply(t, reader, "skwd_battery_reply")
	dataMap, ok := reply.Data.(map[string]any)
	if !ok || dataMap["ok"] != true || dataMap["restart"] != true {
		t.Fatalf("refresh did not force a restart: %v", reply.Data)
	}

	deadline := time.Now().Add(3 * time.Second)
	for !svc.supervisor.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if !svc.supervisor.IsRunning() {
		t.Fatal("walld not running after refresh restart")
	}
	svc.supervisor.mu.Lock()
	newPid := svc.supervisor.cmd.Process.Pid
	svc.supervisor.mu.Unlock()
	if newPid == firstPid {
		t.Fatal("refresh did not respawn walld")
	}

	// Without refresh, a paused sync with unchanged state must not restart.
	if _, err := clientConn.Write([]byte(`{"action":"skwd_battery","on_battery":false,"paused":true}` + "\n")); err != nil {
		t.Fatalf("failed to send plain skwd_battery: %v", err)
	}
	reply = waitForReply(t, reader, "skwd_battery_reply")
	dataMap, ok = reply.Data.(map[string]any)
	if !ok || dataMap["ok"] != true {
		t.Fatalf("plain skwd_battery_reply not ok: %v", reply.Data)
	}
	if _, restarted := dataMap["restart"]; restarted {
		t.Fatalf("unchanged paused sync must not restart: %v", dataMap)
	}
}

// A non-scene wallpaper (video here) must early-return from the battery swap
// even when refresh and a power flip both ask for a restart — the scene env
// keys do not apply to it, so walld keeps running untouched.
func TestHandleBatterySkipsNonSceneWallpaper(t *testing.T) {
	tmpDir := t.TempDir()
	t.Setenv("XDG_CONFIG_HOME", tmpDir)
	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("HOME", tmpDir)

	binDir := t.TempDir()
	fake := filepath.Join(binDir, "skwd-walld")
	script := fmt.Sprintf("#!/bin/sh\nSKWD_TEST_FAKE_WALLD=1 exec %q\n", os.Args[0])
	if err := os.WriteFile(fake, []byte(script), 0755); err != nil {
		t.Fatalf("failed to write fake walld: %v", err)
	}
	t.Setenv("PATH", binDir)

	// Persisted wallpaper is a video, not a WE scene
	seedMatushellConfig(t, `{"wallpaper":{"path":"file:///home/u/wall.mp4","enabled":true,"parallaxEnabled":false}}`)

	daemonSockPath := filepath.Join(tmpDir, "matus_daemon_test.sock")
	srv := server.New(daemonSockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("failed to start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := New(srv)
	defer svc.Close()

	if err := svc.supervisor.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning: %v", err)
	}
	if !svc.waitConnected(walldBootTimeout) {
		t.Fatal("fake walld never connected")
	}

	svc.supervisor.mu.Lock()
	firstPid := svc.supervisor.cmd.Process.Pid
	svc.supervisor.mu.Unlock()

	// Refresh + AC→battery flip both ask for a swap, but the scene gate wins
	clientConn, err := net.Dial("unix", daemonSockPath)
	if err != nil {
		t.Fatalf("failed to connect to daemon socket: %v", err)
	}
	defer func() { _ = clientConn.Close() }()
	reader := bufio.NewReader(clientConn)

	if _, err := clientConn.Write([]byte(`{"action":"skwd_battery","on_battery":true,"paused":false,"refresh":true}` + "\n")); err != nil {
		t.Fatalf("failed to send skwd_battery: %v", err)
	}

	reply := waitForReply(t, reader, "skwd_battery_reply")
	dataMap, ok := reply.Data.(map[string]any)
	if !ok || dataMap["ok"] != true {
		t.Fatalf("skwd_battery_reply not ok: %v", reply.Data)
	}
	if _, restarted := dataMap["restart"]; restarted {
		t.Fatalf("non-scene wallpaper must not restart walld: %v", dataMap)
	}

	deadline := time.Now().Add(3 * time.Second)
	for !svc.supervisor.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if !svc.supervisor.IsRunning() {
		t.Fatal("walld not running after non-scene battery sync")
	}
	svc.supervisor.mu.Lock()
	newPid := svc.supervisor.cmd.Process.Pid
	svc.supervisor.mu.Unlock()
	if newPid != firstPid {
		t.Fatal("walld was respawned for a non-scene wallpaper")
	}
}

func TestParallaxIndexOnlySessionKeepsWalldAliveAndIdlesOut(t *testing.T) {
	recorded, svc := newReconcileHarness(t, `{"wallpaper":{"path":"file:///home/u/wall.png","enabled":true,"parallaxEnabled":true}}`)
	svc.indexIdleWait = 200 * time.Millisecond

	// Drain initial Reconcile unload pause (happens before we start index session).
	// Wait briefly so initial connect-triggered Reconcile settles.
	time.Sleep(100 * time.Millisecond)
	svc.supervisor.Resume()

	// Drain any queued calls from the initial connect reconcile.
	for len(recorded) > 0 {
		<-recorded
	}

	svc.startOrResetIndexSession()
	svc.Reconcile()

	if svc.supervisor.userStopped.Load() {
		t.Fatal("Reconcile unloaded walld while index-only session was active")
	}
	select {
	case call := <-recorded:
		if call.Method == "wall.apply" {
			t.Fatalf("Reconcile called wall.apply during index-only session: %+v", call)
		}
	case <-time.After(50 * time.Millisecond):
	}

	// Wait for the idle timer to fire and unload walld.
	deadline := time.Now().Add(2 * time.Second)
	for !svc.supervisor.userStopped.Load() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if !svc.supervisor.userStopped.Load() {
		t.Fatal("index-only idle timer did not unload walld in parallax mode")
	}
	if svc.isIndexSessionActive() {
		t.Fatal("index session still active after idle timeout")
	}
}

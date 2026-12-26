package server

import (
	"bufio"
	"encoding/json"
	"errors"
	"net"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"matus/internal/about"
)

func startTestServer(t *testing.T) (*Server, string) {
	t.Helper()
	sockPath := filepath.Join(t.TempDir(), "matus.sock")
	srv := New(sockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("failed to start server: %v", err)
	}
	t.Cleanup(func() {
		_ = srv.Close()
	})
	return srv, sockPath
}

func TestServerClientCorrelation(t *testing.T) {
	srv, sockPath := startTestServer(t)

	type echoReq struct {
		Message string `json:"message"`
	}
	HandleJSON(srv, "echo", func(client net.Conn, req echoReq) error {
		// Emit unsolicited broadcasts before replying to ensure Client.Call
		// skips them and only returns the id-correlated reply.
		srv.Broadcast("metrics", map[string]any{"cpu": 42})
		srv.Broadcast("cava", []float64{0.1, 0.2})
		return srv.Reply(client, "echo_reply", map[string]any{
			"echo": req.Message,
		})
	})

	srv.RegisterHandler("async_op", func(client net.Conn, raw []byte) error {
		reqID := RequestID(raw)
		srv.Go(func() {
			time.Sleep(10 * time.Millisecond)
			_ = srv.ReplyWithID(client, reqID, "async_op_reply", map[string]any{"ok": true})
		})
		return nil
	})

	tests := []struct {
		name         string
		action       string
		params       map[string]any
		wantType     string
		wantContains string
	}{
		{
			name:         "sync handler skips broadcasts and correlates id",
			action:       "echo",
			params:       map[string]any{"message": "hello"},
			wantType:     "echo_reply",
			wantContains: `"echo":"hello"`,
		},
		{
			name:         "second correlated call on same client",
			action:       "echo",
			params:       map[string]any{"message": "world"},
			wantType:     "echo_reply",
			wantContains: `"echo":"world"`,
		},
		{
			name:         "async goroutine reply preserves request id",
			action:       "async_op",
			params:       nil,
			wantType:     "async_op_reply",
			wantContains: `"ok":true`,
		},
	}

	client, err := Dial(sockPath)
	if err != nil {
		t.Fatalf("Dial failed: %v", err)
	}
	defer func() { _ = client.Close() }()

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			raw, err := client.Call(tc.action, tc.params, 2*time.Second)
			if err != nil {
				t.Fatalf("Call(%q) failed: %v", tc.action, err)
			}
			var msg OutgoingMessage
			if err := json.Unmarshal(raw, &msg); err != nil {
				t.Fatalf("unmarshal reply failed: %v (raw: %s)", err, string(raw))
			}
			if msg.Type != tc.wantType {
				t.Errorf("got type %q, want %q", msg.Type, tc.wantType)
			}
			if msg.ID == "" {
				t.Errorf("expected non-empty correlation id in reply: %s", string(raw))
			}
			if !strings.Contains(string(raw), tc.wantContains) {
				t.Errorf("reply %s does not contain %s", string(raw), tc.wantContains)
			}
		})
	}

	// Verify one-shot top-level Call helper.
	raw, err := Call(sockPath, "echo", map[string]any{"message": "oneshot"}, 2*time.Second)
	if err != nil {
		t.Fatalf("top-level Call failed: %v", err)
	}
	if !strings.Contains(string(raw), `"echo":"oneshot"`) {
		t.Errorf("unexpected one-shot reply: %s", string(raw))
	}
}

func TestServerConcurrentAsyncCorrelation(t *testing.T) {
	srv, sockPath := startTestServer(t)

	firstStarted := make(chan struct{})
	releaseFirst := make(chan struct{})

	srv.RegisterHandler("async_slow", func(client net.Conn, raw []byte) error {
		reqID := RequestID(raw)
		srv.Go(func() {
			close(firstStarted)
			<-releaseFirst
			_ = srv.ReplyWithID(client, reqID, "async_slow_reply", map[string]any{"order": "first"})
		})
		return nil
	})

	srv.RegisterHandler("async_fast", func(client net.Conn, raw []byte) error {
		reqID := RequestID(raw)
		srv.Go(func() {
			_ = srv.ReplyWithID(client, reqID, "async_fast_reply", map[string]any{"order": "second"})
		})
		return nil
	})

	conn, err := net.Dial("unix", sockPath)
	if err != nil {
		t.Fatalf("dial failed: %v", err)
	}
	defer func() { _ = conn.Close() }()
	_ = conn.SetDeadline(time.Now().Add(2 * time.Second))

	if _, err := conn.Write([]byte(`{"action":"async_slow","req_id":"r1"}` + "\n")); err != nil {
		t.Fatalf("write r1 failed: %v", err)
	}
	<-firstStarted

	// Second request arrives and updates lastReqID before r1 replies.
	if _, err := conn.Write([]byte(`{"action":"async_fast","req_id":"r2"}` + "\n")); err != nil {
		t.Fatalf("write r2 failed: %v", err)
	}

	reader := bufio.NewReader(conn)
	replies := make(map[string]string, 2)

	readReply := func() {
		t.Helper()
		line, err := reader.ReadBytes('\n')
		if err != nil {
			t.Fatalf("read reply failed: %v", err)
		}
		var msg OutgoingMessage
		if err := json.Unmarshal(line, &msg); err != nil {
			t.Fatalf("unmarshal reply failed: %v (raw: %s)", err, string(line))
		}
		replies[msg.ID] = msg.Type
	}

	readReply()
	close(releaseFirst)
	readReply()

	if replies["r1"] != "async_slow_reply" {
		t.Errorf("r1 got %q, want %q (all: %+v)", replies["r1"], "async_slow_reply", replies)
	}
	if replies["r2"] != "async_fast_reply" {
		t.Errorf("r2 got %q, want %q (all: %+v)", replies["r2"], "async_fast_reply", replies)
	}
}

func TestServerBackwardCompatNoID(t *testing.T) {
	srv, sockPath := startTestServer(t)

	srv.RegisterHandler("ping", func(client net.Conn, _ []byte) error {
		return srv.Reply(client, "pong", map[string]any{"ok": true})
	})

	conn, err := net.Dial("unix", sockPath)
	if err != nil {
		t.Fatalf("dial failed: %v", err)
	}
	defer func() { _ = conn.Close() }()

	_ = conn.SetDeadline(time.Now().Add(2 * time.Second))
	if _, err := conn.Write([]byte(`{"action":"ping"}` + "\n")); err != nil {
		t.Fatalf("write failed: %v", err)
	}

	line, err := bufio.NewReader(conn).ReadString('\n')
	if err != nil {
		t.Fatalf("read failed: %v", err)
	}
	if strings.Contains(line, `"req_id"`) {
		t.Errorf("expected omitted req_id for legacy request, got: %s", line)
	}
	if !strings.Contains(line, `"type":"pong"`) {
		t.Errorf("expected pong reply, got: %s", line)
	}
}

func TestServerClientTimeout(t *testing.T) {
	srv, sockPath := startTestServer(t)

	srv.RegisterHandler("hang", func(_ net.Conn, _ []byte) error {
		return nil
	})

	_, err := Call(sockPath, "hang", nil, 80*time.Millisecond)
	if err == nil {
		t.Fatal("expected timeout error, got nil")
	}
	var netErr net.Error
	if !errors.As(err, &netErr) || !netErr.Timeout() {
		t.Errorf("expected net.Error timeout, got: %v", err)
	}
}

func TestHandleJSON(t *testing.T) {
	srv, sockPath := startTestServer(t)

	type sampleReq struct {
		Count int    `json:"count"`
		Label string `json:"label"`
	}

	HandleJSON(srv, "sample", func(client net.Conn, req sampleReq) error {
		return srv.Reply(client, "sample_reply", map[string]any{
			"count": req.Count,
			"label": req.Label,
		})
	})

	tests := []struct {
		name      string
		params    map[string]any
		wantCount float64
		wantLabel string
	}{
		{
			name:      "populated fields",
			params:    map[string]any{"count": 7, "label": "ok"},
			wantCount: 7,
			wantLabel: "ok",
		},
		{
			name:      "zero-value defaults",
			params:    nil,
			wantCount: 0,
			wantLabel: "",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			raw, err := Call(sockPath, "sample", tc.params, 2*time.Second)
			if err != nil {
				t.Fatalf("Call failed: %v", err)
			}
			var msg struct {
				Type string         `json:"type"`
				Data map[string]any `json:"data"`
			}
			if err := json.Unmarshal(raw, &msg); err != nil {
				t.Fatalf("unmarshal failed: %v", err)
			}
			if msg.Data["count"] != tc.wantCount || msg.Data["label"] != tc.wantLabel {
				t.Errorf("got data %+v, want count=%v label=%q", msg.Data, tc.wantCount, tc.wantLabel)
			}
		})
	}
}

func TestServerReplyWithID(t *testing.T) {
	srv, sockPath := startTestServer(t)

	srv.RegisterHandler("explicit", func(client net.Conn, _ []byte) error {
		return srv.ReplyWithID(client, "explicit-42", "explicit_reply", map[string]any{"ok": true})
	})

	conn, err := net.Dial("unix", sockPath)
	if err != nil {
		t.Fatalf("dial failed: %v", err)
	}
	defer func() { _ = conn.Close() }()

	_ = conn.SetDeadline(time.Now().Add(2 * time.Second))
	if _, err := conn.Write([]byte(`{"action":"explicit","req_id":"req-1"}` + "\n")); err != nil {
		t.Fatalf("write failed: %v", err)
	}

	line, err := bufio.NewReader(conn).ReadBytes('\n')
	if err != nil {
		t.Fatalf("read failed: %v", err)
	}

	var msg OutgoingMessage
	if err := json.Unmarshal(line, &msg); err != nil {
		t.Fatalf("unmarshal failed: %v (raw: %s)", err, string(line))
	}
	if msg.ID != "explicit-42" || msg.Type != "explicit_reply" {
		t.Errorf("got id=%q type=%q, want id=%q type=%q", msg.ID, msg.Type, "explicit-42", "explicit_reply")
	}
}

func TestServerDomainNumericIDDoesNotCollide(t *testing.T) {
	srv, sockPath := startTestServer(t)

	srv.RegisterHandler("clip_decode", func(client net.Conn, raw []byte) error {
		var req struct {
			ID int `json:"id"`
		}
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		return srv.Reply(client, "clip_decoded", map[string]any{"id": req.ID})
	})

	raw, err := Call(sockPath, "clip_decode", map[string]any{"id": 4532}, 2*time.Second)
	if err != nil {
		t.Fatalf("Call with numeric domain id failed: %v", err)
	}
	if !strings.Contains(string(raw), `"id":4532`) {
		t.Errorf("expected domain id 4532 in reply, got: %s", string(raw))
	}
}

func TestServerLifecycleAndBroadcast(t *testing.T) {
	srv, sockPath := startTestServer(t)

	conn, err := net.Dial("unix", sockPath)
	if err != nil {
		t.Fatalf("Failed to connect client: %v", err)
	}
	defer func() { _ = conn.Close() }()

	time.Sleep(50 * time.Millisecond)

	srv.Broadcast("test_event", map[string]string{"status": "ok"})

	_ = conn.SetDeadline(time.Now().Add(2 * time.Second))
	line, err := bufio.NewReader(conn).ReadBytes('\n')
	if err != nil {
		t.Fatalf("Failed to read broadcast message: %v", err)
	}

	var msg OutgoingMessage
	if err := json.Unmarshal(line, &msg); err != nil {
		t.Fatalf("Failed to unmarshal broadcast message: %v (raw: %s)", err, string(line))
	}
	if msg.Type != "test_event" {
		t.Errorf("Expected msg.Type 'test_event', got '%s'", msg.Type)
	}
}

func TestServerActionHandler(t *testing.T) {
	srv, sockPath := startTestServer(t)

	actionReceived := make(chan string, 1)
	srv.RegisterHandler("ping", func(_ net.Conn, raw []byte) error {
		var req struct {
			Action  string `json:"action"`
			Payload string `json:"payload"`
		}
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		actionReceived <- req.Payload
		return nil
	})

	conn, err := net.Dial("unix", sockPath)
	if err != nil {
		t.Fatalf("Failed to connect client: %v", err)
	}
	defer func() { _ = conn.Close() }()

	reqBytes := []byte(`{"action":"ping","payload":"pong"}` + "\n")
	if _, err := conn.Write(reqBytes); err != nil {
		t.Fatalf("Failed to send action request: %v", err)
	}

	select {
	case res := <-actionReceived:
		if res != "pong" {
			t.Errorf("Expected 'pong', got '%s'", res)
		}
	case <-time.After(1 * time.Second):
		t.Fatal("Timed out waiting for action handler to execute")
	}
}

func TestServerGetAboutInfo(t *testing.T) {
	srv, sockPath := startTestServer(t)
	srv.SetAboutConfig(about.Config{
		Version:       "9.9.9",
		Commit:        "abc1234567890",
		InstallMethod: "source",
	})

	raw, err := Call(sockPath, "get_about_info", map[string]any{"checkRemote": false}, 5*time.Second)
	if err != nil {
		t.Fatalf("Call(get_about_info) failed: %v", err)
	}

	var msg struct {
		Type string     `json:"type"`
		ID   string     `json:"req_id"`
		Data about.Info `json:"data"`
	}
	if err := json.Unmarshal(raw, &msg); err != nil {
		t.Fatalf("unmarshal failed: %v (raw: %s)", err, string(raw))
	}
	if msg.Type != "about_info" {
		t.Errorf("got type %q, want %q", msg.Type, "about_info")
	}
	if msg.ID == "" {
		t.Errorf("expected non-empty correlation id")
	}
	if msg.Data.CheckedRemote {
		t.Errorf("expected checkedRemote=false")
	}
	if msg.Data.Software.MatusVersion != "9.9.9" {
		t.Errorf("got matusVersion %q, want %q", msg.Data.Software.MatusVersion, "9.9.9")
	}
	if msg.Data.Hardware.GPUs == nil {
		t.Errorf("expected non-nil hardware.gpus")
	}
}

func TestServerGoWaitsForTrackedWork(t *testing.T) {
	sockPath := filepath.Join(t.TempDir(), "matus.sock")
	srv := New(sockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("Failed to start server: %v", err)
	}

	done := make(chan struct{})
	srv.Go(func() {
		time.Sleep(100 * time.Millisecond)
		close(done)
	})

	if err := srv.Close(); err != nil {
		t.Fatalf("Close failed: %v", err)
	}
	select {
	case <-done:
	default:
		t.Fatal("Close returned before tracked goroutine finished")
	}
}

func TestServerBroadcastRaw(t *testing.T) {
	srv, sockPath := startTestServer(t)

	conn, err := net.Dial("unix", sockPath)
	if err != nil {
		t.Fatalf("Failed to connect client: %v", err)
	}
	defer func() { _ = conn.Close() }()

	time.Sleep(50 * time.Millisecond)

	raw := []byte(`{"type":"cava","data":[0.1000,0.2000]}` + "\n")
	srv.BroadcastRaw(raw)

	_ = conn.SetDeadline(time.Now().Add(2 * time.Second))
	line, err := bufio.NewReader(conn).ReadBytes('\n')
	if err != nil {
		t.Fatalf("Failed to read raw broadcast: %v", err)
	}
	if string(line) != string(raw) {
		t.Errorf("Expected %q, got %q", string(raw), string(line))
	}
}

func BenchmarkBroadcastRawNoClients(b *testing.B) {
	srv := New("")
	payload := []byte(`{"type":"cava","data":[0.1,0.2]}` + "\n")
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		srv.BroadcastRaw(payload)
	}
}

func BenchmarkBroadcastNoClients(b *testing.B) {
	srv := New("")
	data := map[string]string{"status": "ok"}
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		srv.Broadcast("test_event", data)
	}
}

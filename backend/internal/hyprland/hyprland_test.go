package hyprland

import (
	"bufio"
	"encoding/json"
	"io"
	"net"
	"os"
	"path/filepath"
	"sync"
	"testing"
	"time"

	"matus/internal/server"
)

func startMockHyprSocket(t *testing.T, handler func(cmd string) string) (string, func()) {
	t.Helper()

	tmpDir := t.TempDir()
	sig := "test_sig_123"
	sockDir := filepath.Join(tmpDir, "hypr", sig)
	if err := os.MkdirAll(sockDir, 0755); err != nil {
		t.Fatalf("mkdir mock hypr dir: %v", err)
	}
	sockPath := filepath.Join(sockDir, ".socket.sock")

	ln, err := net.Listen("unix", sockPath)
	if err != nil {
		t.Fatalf("listen mock hypr socket: %v", err)
	}

	t.Setenv("XDG_RUNTIME_DIR", tmpDir)
	t.Setenv("HYPRLAND_INSTANCE_SIGNATURE", sig)

	var wg sync.WaitGroup
	wg.Add(1)
	go func() {
		defer wg.Done()
		for {
			conn, err := ln.Accept()
			if err != nil {
				return
			}
			wg.Add(1)
			go func(c net.Conn) {
				defer wg.Done()
				defer c.Close()
				buf := make([]byte, 4096)
				n, err := c.Read(buf)
				if err != nil && err != io.EOF {
					return
				}
				resp := handler(string(buf[:n]))
				_, _ = c.Write([]byte(resp))
			}(conn)
		}
	}()

	cleanup := func() {
		_ = ln.Close()
		wg.Wait()
	}
	return sockPath, cleanup
}

func TestQuery(t *testing.T) {
	tests := []struct {
		name     string
		cmd      string
		response string
	}{
		{
			name:     "eval script",
			cmd:      "eval hl.config({ animations = { enabled = false } })",
			response: "ok",
		},
		{
			name:     "reload",
			cmd:      "reload",
			response: "ok",
		},
		{
			name:     "j/monitors",
			cmd:      "j/monitors",
			response: `[{"name":"DP-1","x":0,"y":0,"width":1920,"height":1080,"scale":1,"focused":true}]`,
		},
		{
			name:     "j/getoption",
			cmd:      "j/getoption decoration:rounding",
			response: `{"option":"decoration:rounding","int":12,"set":true}`,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			var gotCmd string
			var mu sync.Mutex
			_, cleanup := startMockHyprSocket(t, func(cmd string) string {
				mu.Lock()
				gotCmd = cmd
				mu.Unlock()
				return tc.response
			})
			defer cleanup()

			got, err := Query(tc.cmd)
			if err != nil {
				t.Fatalf("Query(%q) error = %v", tc.cmd, err)
			}
			if string(got) != tc.response {
				t.Fatalf("Query(%q) = %q, want %q", tc.cmd, string(got), tc.response)
			}
			mu.Lock()
			if gotCmd != tc.cmd {
				t.Fatalf("mock received %q, want %q", gotCmd, tc.cmd)
			}
			mu.Unlock()
		})
	}
}

func TestQueryMissingSignature(t *testing.T) {
	t.Setenv("HYPRLAND_INSTANCE_SIGNATURE", "")
	_, err := Query("reload")
	if err == nil {
		t.Fatal("expected error when HYPRLAND_INSTANCE_SIGNATURE is unset")
	}
}

func TestActiveWindowClass(t *testing.T) {
	tests := []struct {
		name     string
		response string
		want     string
	}{
		{name: "valid window", response: `{"class":"kitty","title":"shell"}`, want: "kitty"},
		{name: "empty object", response: `{}`, want: ""},
		{name: "invalid json", response: `not-json`, want: ""},
		{name: "empty response", response: ``, want: ""},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			_, cleanup := startMockHyprSocket(t, func(cmd string) string {
				if cmd != "j/activewindow" {
					t.Errorf("got cmd %q, want %q", cmd, "j/activewindow")
				}
				return tc.response
			})
			defer cleanup()

			if got := ActiveWindowClass(); got != tc.want {
				t.Fatalf("ActiveWindowClass() = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestServiceHandlers(t *testing.T) {
	var mu sync.Mutex
	received := make([]string, 0, 3)
	gotCmdCh := make(chan string, 4)

	_, cleanupHypr := startMockHyprSocket(t, func(cmd string) string {
		mu.Lock()
		received = append(received, cmd)
		mu.Unlock()
		gotCmdCh <- cmd
		if cmd == "j/getoption decoration:rounding" {
			return `{"option":"decoration:rounding","int":14,"set":true}`
		}
		return "ok"
	})
	defer cleanupHypr()

	srvSock := filepath.Join(t.TempDir(), "matus.sock")
	srv := server.New(srvSock)
	if err := srv.Start(); err != nil {
		t.Fatalf("start server: %v", err)
	}
	defer func() { _ = srv.Close() }()

	svc := New(srv)
	defer svc.Close()

	conn, err := net.DialTimeout("unix", srvSock, 2*time.Second)
	if err != nil {
		t.Fatalf("dial server: %v", err)
	}
	defer conn.Close()

	// 1. hypr_eval
	if _, err := conn.Write([]byte(`{"action":"hypr_eval","script":"hl.config({})"}` + "\n")); err != nil {
		t.Fatalf("write hypr_eval: %v", err)
	}
	select {
	case cmd := <-gotCmdCh:
		if cmd != "eval hl.config({})" {
			t.Fatalf("hypr_eval sent %q, want %q", cmd, "eval hl.config({})")
		}
	case <-time.After(2 * time.Second):
		t.Fatal("timeout waiting for hypr_eval")
	}

	// 2. hypr_reload
	if _, err := conn.Write([]byte(`{"action":"hypr_reload"}` + "\n")); err != nil {
		t.Fatalf("write hypr_reload: %v", err)
	}
	select {
	case cmd := <-gotCmdCh:
		if cmd != "reload" {
			t.Fatalf("hypr_reload sent %q, want %q", cmd, "reload")
		}
	case <-time.After(2 * time.Second):
		t.Fatal("timeout waiting for hypr_reload")
	}

	// 3. hypr_getoption
	if _, err := conn.Write([]byte(`{"action":"hypr_getoption","option":"decoration:rounding"}` + "\n")); err != nil {
		t.Fatalf("write hypr_getoption: %v", err)
	}
	select {
	case cmd := <-gotCmdCh:
		if cmd != "j/getoption decoration:rounding" {
			t.Fatalf("hypr_getoption sent %q, want %q", cmd, "j/getoption decoration:rounding")
		}
	case <-time.After(2 * time.Second):
		t.Fatal("timeout waiting for hypr_getoption")
	}

	_ = conn.SetReadDeadline(time.Now().Add(2 * time.Second))
	scanner := bufio.NewScanner(conn)
	if !scanner.Scan() {
		t.Fatalf("expected reply line, err=%v", scanner.Err())
	}

	var msg struct {
		Type string `json:"type"`
		Data struct {
			Option string         `json:"option"`
			Value  map[string]any `json:"value"`
		} `json:"data"`
	}
	if err := json.Unmarshal(scanner.Bytes(), &msg); err != nil {
		t.Fatalf("unmarshal reply: %v", err)
	}
	if msg.Type != "hypr_option" {
		t.Fatalf("reply type = %q, want %q", msg.Type, "hypr_option")
	}
	if msg.Data.Option != "decoration:rounding" {
		t.Fatalf("reply option = %q, want %q", msg.Data.Option, "decoration:rounding")
	}
	if gotInt, ok := msg.Data.Value["int"].(float64); !ok || int(gotInt) != 14 {
		t.Fatalf("reply value.int = %v, want 14", msg.Data.Value["int"])
	}
}

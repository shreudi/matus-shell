package about

import (
	"encoding/json"
	"path/filepath"
	"testing"
	"time"

	"matus/internal/server"
)

func TestServiceGetAboutInfo(t *testing.T) {
	sockPath := filepath.Join(t.TempDir(), "matus.sock")
	srv := server.New(sockPath)
	New(srv, Config{
		Version:       "9.9.9",
		Commit:        "abc1234567890",
		InstallMethod: "source",
	})
	if err := srv.Start(); err != nil {
		t.Fatalf("failed to start server: %v", err)
	}
	t.Cleanup(func() {
		_ = srv.Close()
	})

	raw, err := server.Call(sockPath, "get_about_info", map[string]any{"checkRemote": false}, 5*time.Second)
	if err != nil {
		t.Fatalf("Call(get_about_info) failed: %v", err)
	}

	var msg struct {
		Type string `json:"type"`
		ID   string `json:"req_id"`
		Data Info   `json:"data"`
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

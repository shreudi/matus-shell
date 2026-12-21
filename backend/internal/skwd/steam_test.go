package skwd

import (
	"context"
	"os"
	"path/filepath"
	"testing"
)

func TestParseSearchOutput(t *testing.T) {
	ok := []byte(`{"results":[{"id":"1250971693","title":"Neon City","preview_url":"https://example.com/p.jpg","file_size":48211002,"subscriptions":812345,"tags":"Scene, Anime","subscribed":false,"installed":false}]}`)
	items, err := parseSearchOutput(ok)
	if err != nil {
		t.Fatalf("parseSearchOutput failed: %v", err)
	}
	if len(items) != 1 {
		t.Fatalf("expected 1 item, got %d", len(items))
	}
	item := items[0]
	if item.ID != "1250971693" || item.Title != "Neon City" || item.FileSize != 48211002 || item.Subscriptions != 812345 {
		t.Errorf("unexpected item: %+v", item)
	}
	if item.Tags != "Scene, Anime" {
		t.Errorf("unexpected tags: %q", item.Tags)
	}
}

func TestParseSearchOutputError(t *testing.T) {
	data := []byte(`{"error":"Steam is not running, or the account does not own Wallpaper Engine (init failed)"}`)
	_, err := parseSearchOutput(data)
	if err == nil {
		t.Fatalf("expected error for error payload")
	}
	if got := err.Error(); got != "Steam is not running, or the account does not own Wallpaper Engine" {
		t.Errorf("unexpected error text: %q", got)
	}
}

func TestCleanSteamError(t *testing.T) {
	tests := []struct {
		input string
		want  string
	}{
		{
			input: "Steam is not running, or the account does not own Wallpaper Engine (We cannot connect to Steam, steam probably isn't running)",
			want:  "Steam is not running, or the account does not own Wallpaper Engine",
		},
		{
			input: "Steam is not running, or the account does not own Wallpaper Engine (init failed)",
			want:  "Steam is not running, or the account does not own Wallpaper Engine",
		},
		{
			input: "Steam is not running, or the account does not own Wallpaper Engine",
			want:  "Steam is not running, or the account does not own Wallpaper Engine",
		},
		{
			input: "Some other unhandled error",
			want:  "Some other unhandled error",
		},
		{
			input: "",
			want:  "",
		},
	}
	for _, tt := range tests {
		if got := cleanSteamError(tt.input); got != tt.want {
			t.Errorf("cleanSteamError(%q) = %q, want %q", tt.input, got, tt.want)
		}
	}
}

func TestParseSearchOutputEmpty(t *testing.T) {
	if _, err := parseSearchOutput([]byte("")); err == nil {
		t.Fatal("expected error for empty output")
	}
}

func TestParseInventoryOutput(t *testing.T) {
	data := []byte(`{"account":"76561198000000000","subscribed":["111","222"],"installed":{"111":"/steam/431960/111"}}`)
	inv, err := parseInventoryOutput(data)
	if err != nil {
		t.Fatalf("parseInventoryOutput failed: %v", err)
	}
	if inv.Account != "76561198000000000" {
		t.Errorf("unexpected account: %q", inv.Account)
	}
	if len(inv.Subscribed) != 2 || inv.Subscribed[0] != "111" {
		t.Errorf("unexpected subscribed: %v", inv.Subscribed)
	}
	if folder, ok := inv.Installed["111"]; !ok || folder != "/steam/431960/111" {
		t.Errorf("unexpected installed: %v", inv.Installed)
	}
}

func TestParseInventoryOutputDefaults(t *testing.T) {
	inv, err := parseInventoryOutput([]byte(`{"account":"42"}`))
	if err != nil {
		t.Fatalf("parseInventoryOutput failed: %v", err)
	}
	if inv.Subscribed == nil || len(inv.Subscribed) != 0 {
		t.Errorf("expected empty non-nil subscribed slice, got %v", inv.Subscribed)
	}
	if inv.Installed == nil || len(inv.Installed) != 0 {
		t.Errorf("expected empty non-nil installed map, got %v", inv.Installed)
	}
}

func TestParseProgressLine(t *testing.T) {
	tests := []struct {
		line       string
		wantErr    bool
		wantStat   string
		wantProg   float64
		wantFolder string
	}{
		{`{"id":"111","status":"downloading","progress":0.42,"message":"Downloading","folder":""}`, false, "downloading", 0.42, ""},
		{`{"id":"111","status":"done","progress":1.0,"message":"","folder":"/steam/431960/111"}`, false, "done", 1.0, "/steam/431960/111"},
		{`{"id":"111","status":"unsubscribed","progress":1.0,"message":"","folder":""}`, false, "unsubscribed", 1.0, ""},
		{`{"id":"111","status":"error","progress":0.0,"message":"timed out","folder":""}`, false, "error", 0.0, ""},
		{`garbage`, true, "", 0, ""},
		{`{"status":"downloading"}`, true, "", 0, ""},
		{``, true, "", 0, ""},
	}
	for _, tt := range tests {
		prog, err := parseProgressLine([]byte(tt.line))
		if tt.wantErr {
			if err == nil {
				t.Errorf("parseProgressLine(%q) expected error", tt.line)
			}
			continue
		}
		if err != nil {
			t.Errorf("parseProgressLine(%q) failed: %v", tt.line, err)
			continue
		}
		if prog.Status != tt.wantStat || prog.Progress != tt.wantProg || prog.Folder != tt.wantFolder {
			t.Errorf("parseProgressLine(%q) = %+v, want status=%q prog=%v folder=%q", tt.line, prog, tt.wantStat, tt.wantProg, tt.wantFolder)
		}
	}
}

func TestLastJSONObject(t *testing.T) {
	data := []byte("{\"id\":\"1\",\"status\":\"downloading\"}\n{\"results\":[]}\n")
	got := lastJSONObject(data)
	if string(got) != `{"results":[]}` {
		t.Errorf("lastJSONObject = %q", string(got))
	}
	if lastJSONObject([]byte("no json here\n")) != nil {
		t.Error("expected nil for non-JSON output")
	}
}

// TestSteamSubscribeWithFakeHelper runs the full subscribe flow against a
// fake skwd-steam shell script to verify progress streaming and folder
// extraction end-to-end.
func TestSteamSubscribeWithFakeHelper(t *testing.T) {
	tmpDir := t.TempDir()
	fake := filepath.Join(tmpDir, "skwd-steam")
	script := "#!/bin/sh\ncat <<'EOF'\n{\"id\":\"111\",\"status\":\"downloading\",\"progress\":0.1,\"message\":\"Subscribing...\",\"folder\":\"\"}\n{\"id\":\"111\",\"status\":\"downloading\",\"progress\":0.5,\"message\":\"50%\",\"folder\":\"\"}\n{\"id\":\"111\",\"status\":\"done\",\"progress\":1.0,\"message\":\"\",\"folder\":\"/steam/431960/111\"}\nEOF\n"
	if err := os.WriteFile(fake, []byte(script), 0755); err != nil {
		t.Fatalf("failed to write fake helper: %v", err)
	}
	t.Setenv("SKWD_STEAM_BIN", fake)

	var statuses []string
	folder, err := steamSubscribe(context.Background(), "111", func(p SteamProgress) {
		statuses = append(statuses, p.Status)
	})
	if err != nil {
		t.Fatalf("steamSubscribe failed: %v", err)
	}
	if folder != "/steam/431960/111" {
		t.Errorf("unexpected folder: %q", folder)
	}
	if len(statuses) != 3 || statuses[0] != "downloading" || statuses[2] != "done" {
		t.Errorf("unexpected status stream: %v", statuses)
	}
}

func TestSteamUnavailableWithoutHelper(t *testing.T) {
	t.Setenv("SKWD_STEAM_BIN", "/nonexistent/skwd-steam")
	if SteamHelperAvailable() {
		t.Fatal("expected helper to be unavailable")
	}
	if _, err := steamSearch("test", 3, 7, 1, nil, nil); err == nil {
		t.Fatal("expected search to fail without helper")
	} else if err.Error() != errMissingSteamworks {
		t.Errorf("got %q, want %q", err.Error(), errMissingSteamworks)
	}
	if err := steamUnsubscribe("111"); err == nil {
		t.Fatal("expected unsubscribe to fail without helper")
	} else if err.Error() != errMissingSteamworks {
		t.Errorf("got %q, want %q", err.Error(), errMissingSteamworks)
	}
}

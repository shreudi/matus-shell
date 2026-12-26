package about

import (
	"encoding/json"
	"errors"
	"path/filepath"
	"reflect"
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

func TestFindTerminal(t *testing.T) {
	tests := []struct {
		name      string
		envTerm   string
		available map[string]string
		want      string
		wantErr   bool
	}{
		{
			name:    "prefers TERMINAL env var",
			envTerm: "foot",
			available: map[string]string{
				"kitty": "/usr/bin/kitty",
				"foot":  "/usr/bin/foot",
			},
			want: "/usr/bin/foot",
		},
		{
			name:    "falls back when TERMINAL is missing",
			envTerm: "nonexistent-term",
			available: map[string]string{
				"alacritty": "/usr/bin/alacritty",
			},
			want: "/usr/bin/alacritty",
		},
		{
			name:      "errors when no terminal exists",
			envTerm:   "",
			available: map[string]string{},
			wantErr:   true,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got, err := findTerminal(tc.envTerm, func(name string) (string, error) {
				if p, ok := tc.available[name]; ok {
					return p, nil
				}
				return "", errors.New("not found")
			})
			if tc.wantErr {
				if err == nil {
					t.Fatalf("expected error, got %q", got)
				}
				return
			}
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if got != tc.want {
				t.Errorf("got %q, want %q", got, tc.want)
			}
		})
	}
}

func TestResolveMatusBinary(t *testing.T) {
	tests := []struct {
		name       string
		exe        string
		exeErr     error
		lookPath   string
		lookErr    error
		want       string
		wantErrMsg bool
	}{
		{
			name: "uses current executable",
			exe:  "/usr/bin/matus",
			want: "/usr/bin/matus",
		},
		{
			name:     "falls back to PATH when executable was replaced",
			exe:      "/usr/bin/matus (deleted)",
			lookPath: "/usr/bin/matus",
			want:     "/usr/bin/matus",
		},
		{
			name:       "errors when neither resolves",
			exeErr:     errors.New("no exe"),
			lookErr:    errors.New("not in PATH"),
			wantErrMsg: true,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got, err := resolveMatusBinary(
				func() (string, error) { return tc.exe, tc.exeErr },
				func(string) (string, error) { return tc.lookPath, tc.lookErr },
			)
			if tc.wantErrMsg {
				if err == nil {
					t.Fatalf("expected error, got %q", got)
				}
				return
			}
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if got != tc.want {
				t.Errorf("got %q, want %q", got, tc.want)
			}
		})
	}
}

func TestBuildTerminalArgs(t *testing.T) {
	tests := []struct {
		name      string
		termPath  string
		userShell string
		want      []string
	}{
		{
			name:      "foot with fish matches dedicated app-id and title",
			termPath:  "/usr/bin/foot",
			userShell: "/usr/bin/fish",
			want:      []string{"-a", "matus-update", "-T", "Matus Update", "/usr/bin/fish", "-C", `"$MATUS_BIN" update`},
		},
		{
			name:      "kitty with fish uses --class and --title",
			termPath:  "/usr/bin/kitty",
			userShell: "/usr/bin/fish",
			want:      []string{"--class", "matus-update", "--title", "Matus Update", "/usr/bin/fish", "-C", `"$MATUS_BIN" update`},
		},
		{
			name:      "alacritty with bash execs interactive shell",
			termPath:  "/usr/bin/alacritty",
			userShell: "/bin/bash",
			want:      []string{"--class", "matus-update", "--title", "Matus Update", "-e", "sh", "-c", `"$MATUS_BIN" update; exec "$1" -i`, "_", "/bin/bash"},
		},
		{
			name:      "ghostty uses reverse-dns class and -e",
			termPath:  "/usr/bin/ghostty",
			userShell: "/usr/bin/fish",
			want:      []string{"--class=dev.matus.update", "--title=Matus Update", "-e", "/usr/bin/fish", "-C", `"$MATUS_BIN" update`},
		},
		{
			name:      "wezterm uses start --class --",
			termPath:  "/usr/bin/wezterm",
			userShell: "/usr/bin/fish",
			want:      []string{"start", "--class", "matus-update", "--", "/usr/bin/fish", "-C", `"$MATUS_BIN" update`},
		},
		{
			name:      "gnome-terminal uses --title and --",
			termPath:  "/usr/bin/gnome-terminal",
			userShell: "",
			want:      []string{"--title=Matus Update", "--", "sh", "-c", `"$MATUS_BIN" update; status=$?; printf '\nFinished (exit %d). Press Enter to close... ' "$status"; read -r _`},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := buildTerminalArgs(tc.termPath, tc.userShell)
			if !reflect.DeepEqual(got, tc.want) {
				t.Errorf("got %q\nwant %q", got, tc.want)
			}
		})
	}
}

package common

import (
	"context"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

func TestHashPath(t *testing.T) {
	cases := []struct {
		input string
		want  string
	}{
		{"/home/marv/Pictures/Wallpapers/blue-animesitgirl.png", "10caeg9"},
		{"file:///home/marv/Pictures/Wallpapers/blue-animesitgirl.png", "1rcqd29"},
		// Non-ASCII: must match JS charCodeAt (UTF-16 code unit) semantics.
		{"café.png", "osc2z"},
		{"🖼 wallpaper.png", "1yjiluh"},
		{"日本語背景.jpg", "tpehmm"},
	}

	for _, tc := range cases {
		if got := HashPath(tc.input); got != tc.want {
			t.Errorf("HashPath(%q) = %q, want %q", tc.input, got, tc.want)
		}
	}
}

func writeFakeScript(t *testing.T, script string) string {
	t.Helper()
	path := filepath.Join(t.TempDir(), "fake.sh")
	if err := os.WriteFile(path, []byte(script), 0755); err != nil {
		t.Fatalf("write fake script: %v", err)
	}
	return path
}

func TestCombinedOutputCappedPassesSmallOutput(t *testing.T) {
	path := writeFakeScript(t, "#!/bin/sh\necho out\necho oops >&2\nexit 3\n")
	out, err := CombinedOutputCapped(exec.CommandContext(context.Background(), path), 1<<20)
	if err == nil || strings.Contains(err.Error(), "exceeds") {
		t.Fatalf("expected exit-status error, got %v", err)
	}
	if s := string(out); !strings.Contains(s, "out") || !strings.Contains(s, "oops") {
		t.Fatalf("combined output = %q; want stdout+stderr", s)
	}
}

func TestCombinedOutputCappedBoundsFlood(t *testing.T) {
	const maxBytes = 1 << 20
	path := writeFakeScript(t, "#!/bin/sh\nhead -c 700000 /dev/zero\nhead -c 700000 /dev/zero >&2\n")
	out, err := CombinedOutputCapped(exec.CommandContext(context.Background(), path), maxBytes)
	if err == nil || !strings.Contains(err.Error(), "exceeds") {
		t.Fatalf("expected over-cap error, got %v", err)
	}
	if len(out) > maxBytes {
		t.Fatalf("retained %d bytes; cap %d", len(out), maxBytes)
	}
}

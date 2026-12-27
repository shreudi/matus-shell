package supervisor

import (
	"os"
	"path/filepath"
	"sort"
	"strings"
	"testing"
)

func TestChildEnvWithLoggingRule(t *testing.T) {
	const rule = "qt.qpa.wayland.textinput.warning=false"

	tests := []struct {
		name string
		env  []string
		want string
	}{
		{
			name: "no existing rules appends entry",
			env:  []string{"PATH=/usr/bin", "HOME=/home/marv"},
			want: "QT_LOGGING_RULES=" + rule,
		},
		{
			name: "existing rules are merged not clobbered",
			env:  []string{"PATH=/usr/bin", "QT_LOGGING_RULES=qt.foo.warning=false"},
			want: "QT_LOGGING_RULES=qt.foo.warning=false;" + rule,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			env := childEnvWithLoggingRule(append([]string(nil), tt.env...), rule)

			var got string
			for _, entry := range env {
				if strings.HasPrefix(entry, "QT_LOGGING_RULES=") {
					if got != "" {
						t.Fatalf("multiple QT_LOGGING_RULES entries in env: %v", env)
					}
					got = entry
				}
			}
			if got != tt.want {
				t.Fatalf("got %q, want %q", got, tt.want)
			}

			// Non-rule entries must survive untouched (the rule entry is
			// intentionally rewritten in place when merging)
			sort.Strings(tt.env)
			for _, base := range tt.env {
				if strings.HasPrefix(base, "QT_LOGGING_RULES=") {
					continue
				}
				found := false
				for _, entry := range env {
					if entry == base {
						found = true
						break
					}
				}
				if !found {
					t.Fatalf("base entry %q lost", base)
				}
			}
		})
	}
}

func TestChildEnvWithout(t *testing.T) {
	in := []string{"PATH=/usr/bin", "MATUS_DETACHED=1", "HOME=/home/marv"}
	got := childEnvWithout(in, "MATUS_DETACHED")
	if len(got) != 2 || got[0] != "PATH=/usr/bin" || got[1] != "HOME=/home/marv" {
		t.Fatalf("childEnvWithout() = %v; want [PATH=/usr/bin HOME=/home/marv]", got)
	}
}

func TestChildEnvWithQMLImportPath(t *testing.T) {
	existingDir := t.TempDir()
	missingDir := filepath.Join(t.TempDir(), "does-not-exist")
	notADir := filepath.Join(t.TempDir(), "plain-file")
	if err := os.WriteFile(notADir, []byte("x"), 0644); err != nil {
		t.Fatal(err)
	}

	tests := []struct {
		name string
		env  []string
		dir  string
		want string
	}{
		{
			name: "missing dir leaves env untouched",
			env:  []string{"PATH=/usr/bin"},
			dir:  missingDir,
			want: "",
		},
		{
			name: "regular file leaves env untouched",
			env:  []string{"PATH=/usr/bin"},
			dir:  notADir,
			want: "",
		},
		{
			name: "existing dir appends when unset",
			env:  []string{"PATH=/usr/bin"},
			dir:  existingDir,
			want: "QML_IMPORT_PATH=" + existingDir,
		},
		{
			name: "existing dir prepends to existing value",
			env:  []string{"PATH=/usr/bin", "QML_IMPORT_PATH=/usr/lib/qt6/qml"},
			dir:  existingDir,
			want: "QML_IMPORT_PATH=" + existingDir + ":/usr/lib/qt6/qml",
		},
		{
			name: "existing dir not duplicated when already present",
			env:  []string{"PATH=/usr/bin", "QML_IMPORT_PATH=/opt/qml:" + existingDir + ":/usr/lib/qt6/qml"},
			dir:  existingDir,
			want: "QML_IMPORT_PATH=/opt/qml:" + existingDir + ":/usr/lib/qt6/qml",
		},
		{
			name: "empty existing QML_IMPORT_PATH is replaced cleanly",
			env:  []string{"PATH=/usr/bin", "QML_IMPORT_PATH="},
			dir:  existingDir,
			want: "QML_IMPORT_PATH=" + existingDir,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			env := childEnvWithQMLImportPath(append([]string(nil), tt.env...), tt.dir)
			var got string
			for _, entry := range env {
				if strings.HasPrefix(entry, "QML_IMPORT_PATH=") {
					if got != "" {
						t.Fatalf("multiple QML_IMPORT_PATH entries in env: %v", env)
					}
					got = entry
				}
			}
			if got != tt.want {
				t.Fatalf("got %q, want %q", got, tt.want)
			}
		})
	}
}

func TestSetEnvVar(t *testing.T) {
	env := []string{"PATH=/usr/bin", "XCURSOR_THEME=Adwaita"}
	env = setEnvVar(env, "XCURSOR_THEME", "Bibata")
	env = setEnvVar(env, "XCURSOR_SIZE", "32")

	got := make(map[string]string)
	for _, entry := range env {
		k, v, ok := strings.Cut(entry, "=")
		if ok {
			got[k] = v
		}
	}
	if got["XCURSOR_THEME"] != "Bibata" {
		t.Fatalf("XCURSOR_THEME = %q, want Bibata", got["XCURSOR_THEME"])
	}
	if got["XCURSOR_SIZE"] != "32" {
		t.Fatalf("XCURSOR_SIZE = %q, want 32", got["XCURSOR_SIZE"])
	}
	if len(env) != 3 {
		t.Fatalf("expected 3 env entries (no duplicate), got %v", env)
	}
}

func TestChildEnvWithCursorOverrides(t *testing.T) {
	dir := t.TempDir()
	overridePath := filepath.Join(dir, "shell-override.lua")
	content := `local M = {
    monitors = {},
    input = {},
    cursor = {
        theme = "BibataModern",
        size = 28,
    },
}
return M
`
	if err := os.WriteFile(overridePath, []byte(content), 0o644); err != nil {
		t.Fatal(err)
	}

	base := []string{"XCURSOR_THEME=Adwaita", "HYPRCURSOR_SIZE=24"}
	got := childEnvWithCursorOverrides(append([]string(nil), base...), overridePath)
	kv := make(map[string]string)
	for _, e := range got {
		k, v, _ := strings.Cut(e, "=")
		kv[k] = v
	}
	for k, want := range map[string]string{
		"XCURSOR_THEME":    "BibataModern",
		"HYPRCURSOR_THEME": "BibataModern",
		"XCURSOR_SIZE":     "28",
		"HYPRCURSOR_SIZE":  "28",
	} {
		if kv[k] != want {
			t.Fatalf("%s = %q, want %q", k, kv[k], want)
		}
	}

	// Missing override file leaves env untouched.
	untouched := childEnvWithCursorOverrides(append([]string(nil), base...), filepath.Join(dir, "missing.lua"))
	if strings.Join(untouched, "\n") != strings.Join(base, "\n") {
		t.Fatalf("expected missing file to leave env untouched, got %v", untouched)
	}
}

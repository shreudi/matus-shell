package configmigrate

import (
	"os"
	"path/filepath"
	"testing"
)

func TestMigrateDir(t *testing.T) {
	tests := []struct {
		name           string
		setup          func(t *testing.T, oldDir, newDir string)
		wantNewCreated bool
		wantOldRemoved bool
		wantFiles      map[string]string
		wantSymlinks   map[string]string
	}{
		{
			name:           "no-op when legacy dir does not exist",
			setup:          func(t *testing.T, _, _ string) {},
			wantNewCreated: false,
			wantOldRemoved: true,
		},
		{
			name: "renames legacy dir when new dir does not exist",
			setup: func(t *testing.T, oldDir, _ string) {
				if err := os.MkdirAll(filepath.Join(oldDir, "themes"), 0755); err != nil {
					t.Fatal(err)
				}
				if err := os.WriteFile(filepath.Join(oldDir, "config.json"), []byte(`{"schemaVersion":1}`), 0644); err != nil {
					t.Fatal(err)
				}
				if err := os.WriteFile(filepath.Join(oldDir, "themes", "custom.json"), []byte(`{}`), 0644); err != nil {
					t.Fatal(err)
				}
				if err := os.Symlink("/tmp/wallpaper.png", filepath.Join(oldDir, "current")); err != nil {
					t.Fatal(err)
				}
			},
			wantNewCreated: true,
			wantOldRemoved: true,
			wantFiles: map[string]string{
				"config.json":        `{"schemaVersion":1}`,
				"themes/custom.json": `{}`,
			},
			wantSymlinks: map[string]string{
				"current": "/tmp/wallpaper.png",
			},
		},
		{
			name: "merges into existing new dir without clobbering and deletes legacy dir",
			setup: func(t *testing.T, oldDir, newDir string) {
				if err := os.MkdirAll(filepath.Join(oldDir, "hypr"), 0755); err != nil {
					t.Fatal(err)
				}
				if err := os.MkdirAll(filepath.Join(newDir, "hypr"), 0755); err != nil {
					t.Fatal(err)
				}
				if err := os.WriteFile(filepath.Join(oldDir, "config.json"), []byte(`old`), 0644); err != nil {
					t.Fatal(err)
				}
				if err := os.WriteFile(filepath.Join(newDir, "config.json"), []byte(`new`), 0644); err != nil {
					t.Fatal(err)
				}
				if err := os.WriteFile(filepath.Join(oldDir, "hypr", "shell-override.lua"), []byte(`override`), 0644); err != nil {
					t.Fatal(err)
				}
				if err := os.WriteFile(filepath.Join(oldDir, "only-old.txt"), []byte(`keep`), 0644); err != nil {
					t.Fatal(err)
				}
			},
			wantNewCreated: true,
			wantOldRemoved: true,
			wantFiles: map[string]string{
				"config.json":             "new",
				"hypr/shell-override.lua": "override",
				"only-old.txt":            "keep",
			},
		},
		{
			name: "skips merge when legacy dir is a symlink and new dir exists",
			setup: func(t *testing.T, oldDir, newDir string) {
				target := filepath.Join(filepath.Dir(oldDir), "external-target")
				if err := os.MkdirAll(target, 0755); err != nil {
					t.Fatal(err)
				}
				if err := os.WriteFile(filepath.Join(target, "keep.txt"), []byte(`stay`), 0644); err != nil {
					t.Fatal(err)
				}
				if err := os.Symlink(target, oldDir); err != nil {
					t.Fatal(err)
				}
				if err := os.MkdirAll(newDir, 0755); err != nil {
					t.Fatal(err)
				}
			},
			wantNewCreated: true,
			wantOldRemoved: false,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			tmp := t.TempDir()
			oldDir := filepath.Join(tmp, "matushell")
			newDir := filepath.Join(tmp, "matus")

			tc.setup(t, oldDir, newDir)

			if err := MigrateDir(oldDir, newDir); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}

			_, newErr := os.Stat(newDir)
			if tc.wantNewCreated && newErr != nil {
				t.Fatalf("expected newDir to exist, got err=%v", newErr)
			}
			if !tc.wantNewCreated && !os.IsNotExist(newErr) {
				t.Fatalf("expected newDir not to be created, got err=%v", newErr)
			}

			if tc.wantOldRemoved {
				if _, err := os.Lstat(oldDir); !os.IsNotExist(err) {
					t.Fatalf("expected legacy dir to be removed, got err=%v", err)
				}
			} else {
				if _, err := os.Lstat(oldDir); err != nil {
					t.Fatalf("expected legacy symlink to remain, got err=%v", err)
				}
				if got, err := os.ReadFile(filepath.Join(tmp, "external-target", "keep.txt")); err != nil || string(got) != "stay" {
					t.Fatalf("expected symlink target file to stay untouched, got=%q err=%v", string(got), err)
				}
				if _, err := os.Lstat(filepath.Join(newDir, "keep.txt")); !os.IsNotExist(err) {
					t.Fatalf("expected symlink target file not to be moved into newDir, got err=%v", err)
				}
			}

			for rel, want := range tc.wantFiles {
				got, err := os.ReadFile(filepath.Join(newDir, rel))
				if err != nil || string(got) != want {
					t.Fatalf("%s mismatch: got=%q want=%q err=%v", rel, string(got), want, err)
				}
			}

			for rel, want := range tc.wantSymlinks {
				got, err := os.Readlink(filepath.Join(newDir, rel))
				if err != nil || got != want {
					t.Fatalf("symlink %s mismatch: got=%q want=%q err=%v", rel, got, want, err)
				}
			}
		})
	}
}

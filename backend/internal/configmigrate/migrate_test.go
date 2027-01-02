package configmigrate

import (
	"os"
	"path/filepath"
	"testing"
)

func TestMigrateDir(t *testing.T) {
	t.Run("no-op when legacy dir does not exist", func(t *testing.T) {
		tmp := t.TempDir()
		oldDir := filepath.Join(tmp, "matushell")
		newDir := filepath.Join(tmp, "matus")

		if err := MigrateDir(oldDir, newDir); err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if _, err := os.Stat(newDir); !os.IsNotExist(err) {
			t.Fatalf("expected newDir not to be created, got err=%v", err)
		}
	})

	t.Run("renames legacy dir when new dir does not exist", func(t *testing.T) {
		tmp := t.TempDir()
		oldDir := filepath.Join(tmp, "matushell")
		newDir := filepath.Join(tmp, "matus")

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

		if err := MigrateDir(oldDir, newDir); err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if _, err := os.Lstat(oldDir); !os.IsNotExist(err) {
			t.Fatalf("expected legacy dir to be removed, got err=%v", err)
		}
		got, err := os.ReadFile(filepath.Join(newDir, "config.json"))
		if err != nil || string(got) != `{"schemaVersion":1}` {
			t.Fatalf("config.json mismatch: got=%q err=%v", string(got), err)
		}
		if _, err := os.Stat(filepath.Join(newDir, "themes", "custom.json")); err != nil {
			t.Fatalf("expected themes/custom.json to be migrated: %v", err)
		}
		target, err := os.Readlink(filepath.Join(newDir, "current"))
		if err != nil || target != "/tmp/wallpaper.png" {
			t.Fatalf("expected symlink preserved, got=%q err=%v", target, err)
		}
	})

	t.Run("merges into existing new dir without clobbering and deletes legacy dir", func(t *testing.T) {
		tmp := t.TempDir()
		oldDir := filepath.Join(tmp, "matushell")
		newDir := filepath.Join(tmp, "matus")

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

		if err := MigrateDir(oldDir, newDir); err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if _, err := os.Lstat(oldDir); !os.IsNotExist(err) {
			t.Fatalf("expected legacy dir to be removed, got err=%v", err)
		}
		gotCfg, err := os.ReadFile(filepath.Join(newDir, "config.json"))
		if err != nil || string(gotCfg) != "new" {
			t.Fatalf("expected new config.json preserved, got=%q err=%v", string(gotCfg), err)
		}
		gotOverride, err := os.ReadFile(filepath.Join(newDir, "hypr", "shell-override.lua"))
		if err != nil || string(gotOverride) != "override" {
			t.Fatalf("expected hypr/shell-override.lua merged, got=%q err=%v", string(gotOverride), err)
		}
		gotOld, err := os.ReadFile(filepath.Join(newDir, "only-old.txt"))
		if err != nil || string(gotOld) != "keep" {
			t.Fatalf("expected only-old.txt merged, got=%q err=%v", string(gotOld), err)
		}
	})
}

package dots

import (
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strings"
	"testing"
	"time"

	tea "github.com/charmbracelet/bubbletea"
)

func TestLoadManifest(t *testing.T) {
	tests := []struct {
		name      string
		content   string
		wantRepo  string
		wantIDs   []string
		wantMutex string
		wantErr   bool
	}{
		{
			name: "valid manifest with explicit repo and mutex group",
			content: `
version = 1
repo = "https://github.com/shreudi/matus-dots.git"

[[components]]
id = "fish"
name = "Fish"
category = "Shell"
mutex_group = "term_shell"
source = "fish"
target = "~/.config/fish"
default = true
preserve_files = ["fish_variables"]
`,
			wantRepo:  "https://github.com/shreudi/matus-dots.git",
			wantIDs:   []string{"fish"},
			wantMutex: "term_shell",
		},
		{
			name: "missing repo falls back to DefaultRepoURL",
			content: `
version = 1

[[components]]
id = "hypr"
name = "Hyprland"
source = "hypr"
target = "~/.config/hypr"
`,
			wantRepo: DefaultRepoURL,
			wantIDs:  []string{"hypr"},
		},
		{
			name:    "invalid toml returns error",
			content: `version = [invalid`,
			wantErr: true,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			dir := t.TempDir()
			if err := os.WriteFile(filepath.Join(dir, ManifestFileName), []byte(tc.content), 0644); err != nil {
				t.Fatal(err)
			}

			m, err := LoadManifest(dir)
			if (err != nil) != tc.wantErr {
				t.Fatalf("LoadManifest() err = %v, wantErr = %v", err, tc.wantErr)
			}
			if tc.wantErr {
				return
			}
			if m.Repo != tc.wantRepo {
				t.Errorf("Repo = %q, want %q", m.Repo, tc.wantRepo)
			}
			var gotIDs []string
			for _, c := range m.Components {
				gotIDs = append(gotIDs, c.ID)
			}
			if !slices.Equal(gotIDs, tc.wantIDs) {
				t.Errorf("component IDs = %v, want %v", gotIDs, tc.wantIDs)
			}
			if len(m.Components) > 0 && m.Components[0].MutexGroup != tc.wantMutex {
				t.Errorf("MutexGroup = %q, want %q", m.Components[0].MutexGroup, tc.wantMutex)
			}
		})
	}
}

func TestExpandHome(t *testing.T) {
	home, err := os.UserHomeDir()
	if err != nil {
		t.Fatalf("UserHomeDir failed: %v", err)
	}

	tests := []struct {
		name string
		in   string
		want string
	}{
		{name: "tilde only", in: "~", want: home},
		{name: "tilde slash subpath", in: "~/.config/fish", want: filepath.Join(home, ".config/fish")},
		{name: "absolute path unchanged", in: "/etc/xdg/matus", want: "/etc/xdg/matus"},
		{name: "relative path unchanged", in: "dots/fish", want: "dots/fish"},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := ExpandHome(tc.in); got != tc.want {
				t.Errorf("ExpandHome(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestStateLoadSave(t *testing.T) {
	tests := []struct {
		name      string
		save      *State
		wantRev   string
		wantIDs   []string
		wantStamp bool
	}{
		{
			name:    "absent state file returns empty state",
			save:    nil,
			wantRev: "",
			wantIDs: nil,
		},
		{
			name: "saved state round-trips with timestamp",
			save: &State{
				LastRev:      "abc1234",
				InstalledIDs: []string{"hypr", "fish"},
			},
			wantRev:   "abc1234",
			wantIDs:   []string{"hypr", "fish"},
			wantStamp: true,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			t.Setenv("XDG_DATA_HOME", t.TempDir())
			if tc.save != nil {
				if err := SaveState(*tc.save); err != nil {
					t.Fatalf("SaveState() error: %v", err)
				}
			}
			got := LoadState()
			if got.LastRev != tc.wantRev {
				t.Errorf("LastRev = %q, want %q", got.LastRev, tc.wantRev)
			}
			if !slices.Equal(got.InstalledIDs, tc.wantIDs) {
				t.Errorf("InstalledIDs = %v, want %v", got.InstalledIDs, tc.wantIDs)
			}
			if tc.wantStamp && got.UpdatedAt == "" {
				t.Errorf("expected UpdatedAt to be populated")
			}
		})
	}
}

func TestResolveDotsDir(t *testing.T) {
	writeManifest := func(t *testing.T, dir string) {
		t.Helper()
		if err := os.MkdirAll(dir, 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(dir, ManifestFileName), []byte("version = 1\n"), 0644); err != nil {
			t.Fatal(err)
		}
	}

	tests := []struct {
		name       string
		setup      func(t *testing.T) (override string, wantDir string)
		wantSource string
		wantErr    bool
	}{
		{
			name: "explicit override with manifest",
			setup: func(t *testing.T) (string, string) {
				dir := t.TempDir()
				writeManifest(t, dir)
				return dir, dir
			},
			wantSource: "custom",
		},
		{
			name: "explicit override without manifest errors",
			setup: func(t *testing.T) (string, string) {
				return t.TempDir(), ""
			},
			wantErr: true,
		},
		{
			name: "user cache directory when offline",
			setup: func(t *testing.T) (string, string) {
				xdg := t.TempDir()
				t.Setenv("XDG_DATA_HOME", xdg)
				userDots := filepath.Join(xdg, "matus", "dots")
				writeManifest(t, userDots)
				return "", userDots
			},
			wantSource: "user-cache",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			override, wantDir := tc.setup(t)
			gotDir, gotSource, err := ResolveDotsDir(override, false)
			if (err != nil) != tc.wantErr {
				t.Fatalf("ResolveDotsDir() err = %v, wantErr = %v", err, tc.wantErr)
			}
			if tc.wantErr {
				return
			}
			if gotDir != wantDir || gotSource != tc.wantSource {
				t.Errorf("ResolveDotsDir() = (%q, %q), want (%q, %q)", gotDir, gotSource, wantDir, tc.wantSource)
			}
		})
	}
}

func TestChangedComponentsSince(t *testing.T) {
	if _, err := exec.LookPath("git"); err != nil {
		t.Skip("git not available")
	}

	repo := t.TempDir()
	runGit := func(args ...string) string {
		t.Helper()
		cmd := exec.Command("git", append([]string{"-C", repo}, args...)...)
		cmd.Env = append(os.Environ(),
			"GIT_AUTHOR_NAME=test",
			"GIT_AUTHOR_EMAIL=test@example.com",
			"GIT_COMMITTER_NAME=test",
			"GIT_COMMITTER_EMAIL=test@example.com",
		)
		out, err := cmd.CombinedOutput()
		if err != nil {
			t.Fatalf("git %v failed: %v\n%s", args, err, string(out))
		}
		return string(out)
	}

	runGit("init")
	if err := os.MkdirAll(filepath.Join(repo, "fish"), 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(repo, "fish", "config.fish"), []byte("v1"), 0644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(repo, "extra.conf"), []byte("v1"), 0644); err != nil {
		t.Fatal(err)
	}
	runGit("add", ".")
	runGit("commit", "-m", "init")
	rev1 := GitHeadRev(repo)

	if err := os.WriteFile(filepath.Join(repo, "fish", "config.fish"), []byte("v2"), 0644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(repo, "extra.conf"), []byte("v2"), 0644); err != nil {
		t.Fatal(err)
	}
	runGit("add", ".")
	runGit("commit", "-m", "update")

	manifest := &Manifest{
		Components: []Component{
			{ID: "fish", Source: "fish"},
			{ID: "hypr", Source: "hypr", ExtraCopies: []ExtraCopy{{Source: "extra.conf", Target: "~/.config/extra.conf"}}},
			{ID: "kitty", Source: "kitty"},
		},
	}

	tests := []struct {
		name    string
		prevRev string
		m       *Manifest
		wantIDs []string
	}{
		{
			name:    "empty prevRev returns empty",
			prevRev: "",
			m:       manifest,
			wantIDs: nil,
		},
		{
			name:    "detects direct source and extra_copies changes",
			prevRev: rev1,
			m:       manifest,
			wantIDs: []string{"fish", "hypr"},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := ChangedComponentsSince(repo, tc.prevRev, tc.m)
			if len(got) != len(tc.wantIDs) {
				t.Fatalf("ChangedComponentsSince() = %v, want %v", got, tc.wantIDs)
			}
			for _, id := range tc.wantIDs {
				if !got[id] {
					t.Errorf("expected component %q to be marked changed", id)
				}
			}
		})
	}
}

func TestApplyComponent(t *testing.T) {
	t.Run("copy backup preserve and only_if_missing", func(t *testing.T) {
		dotsDir := t.TempDir()
		homeDir := t.TempDir()
		backupDir := t.TempDir()

		fishSrc := filepath.Join(dotsDir, "fish")
		if err := os.MkdirAll(fishSrc, 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(fishSrc, "config.fish"), []byte("new-fish"), 0644); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(dotsDir, "override.conf"), []byte("default-override"), 0644); err != nil {
			t.Fatal(err)
		}

		fishDst := filepath.Join(homeDir, "fish")
		if err := os.MkdirAll(fishDst, 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(fishDst, "config.fish"), []byte("old-fish"), 0644); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(fishDst, "fish_variables"), []byte("user-vars"), 0644); err != nil {
			t.Fatal(err)
		}
		if err := os.MkdirAll(filepath.Join(fishDst, "conf.d"), 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(fishDst, "conf.d", "user.fish"), []byte("set -gx FOO bar"), 0644); err != nil {
			t.Fatal(err)
		}

		overrideDst := filepath.Join(homeDir, "override.conf")
		if err := os.WriteFile(overrideDst, []byte("user-override"), 0644); err != nil {
			t.Fatal(err)
		}

		comp := Component{
			ID:            "fish",
			Source:        "fish",
			Target:        fishDst,
			PreserveFiles: []string{"fish_variables", "conf.d"},
			ExtraCopies: []ExtraCopy{
				{Source: "override.conf", Target: overrideDst, OnlyIfMissing: true},
			},
		}

		dryRes := ApplyComponent(dotsDir, comp, ApplyOptions{DryRun: true, BackupRoot: backupDir})
		if dryRes.Err != nil {
			t.Fatalf("dry run failed: %v", dryRes.Err)
		}
		gotOld, _ := os.ReadFile(filepath.Join(fishDst, "config.fish"))
		if string(gotOld) != "old-fish" {
			t.Fatalf("dry run modified target file: %q", string(gotOld))
		}

		res := ApplyComponent(dotsDir, comp, ApplyOptions{DryRun: false, BackupRoot: backupDir})
		if res.Err != nil {
			t.Fatalf("apply failed: %v", res.Err)
		}
		if len(res.BackedUp) != 1 {
			t.Fatalf("expected 1 backup, got %v", res.BackedUp)
		}
		if len(res.Skipped) != 1 {
			t.Fatalf("expected 1 skipped only_if_missing, got %v", res.Skipped)
		}

		if got, _ := os.ReadFile(filepath.Join(fishDst, "config.fish")); string(got) != "new-fish" {
			t.Errorf("config.fish = %q, want new-fish", string(got))
		}
		if got, _ := os.ReadFile(filepath.Join(fishDst, "fish_variables")); string(got) != "user-vars" {
			t.Errorf("fish_variables = %q, want user-vars", string(got))
		}
		if got, _ := os.ReadFile(filepath.Join(fishDst, "conf.d", "user.fish")); string(got) != "set -gx FOO bar" {
			t.Errorf("conf.d/user.fish = %q, want set -gx FOO bar", string(got))
		}
		if got, _ := os.ReadFile(overrideDst); string(got) != "user-override" {
			t.Errorf("override.conf = %q, want user-override", string(got))
		}
	})

	t.Run("distinct backup paths for shared basenames and dangling symlinks", func(t *testing.T) {
		dotsDir := t.TempDir()
		homeDir := t.TempDir()
		backupDir := t.TempDir()

		if err := os.WriteFile(filepath.Join(dotsDir, "a.conf"), []byte("new-a"), 0644); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(dotsDir, "b.conf"), []byte("new-b"), 0644); err != nil {
			t.Fatal(err)
		}

		dstA := filepath.Join(homeDir, "appA", "config.toml")
		dstB := filepath.Join(homeDir, "appB", "config.toml")
		if err := os.MkdirAll(filepath.Dir(dstA), 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.MkdirAll(filepath.Dir(dstB), 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(dstA, []byte("old-a"), 0644); err != nil {
			t.Fatal(err)
		}
		// Dangling symlink at dstB should be backed up as a symlink without failing.
		if err := os.Symlink("/nonexistent/target", dstB); err != nil {
			t.Fatal(err)
		}

		comp := Component{
			ID:     "multi",
			Source: "a.conf",
			Target: dstA,
			ExtraCopies: []ExtraCopy{
				{Source: "b.conf", Target: dstB},
			},
		}

		res := ApplyComponent(dotsDir, comp, ApplyOptions{DryRun: false, BackupRoot: backupDir})
		if res.Err != nil {
			t.Fatalf("apply failed: %v", res.Err)
		}
		if len(res.BackedUp) != 2 {
			t.Fatalf("expected 2 backups, got %v", res.BackedUp)
		}
		if res.BackedUp[0] == res.BackedUp[1] {
			t.Fatalf("backup paths collided: %q", res.BackedUp[0])
		}
		if got, _ := os.ReadFile(res.BackedUp[0]); string(got) != "old-a" {
			t.Errorf("backup A = %q, want old-a", string(got))
		}
		if linkTarget, err := os.Readlink(res.BackedUp[1]); err != nil || linkTarget != "/nonexistent/target" {
			t.Errorf("backup B symlink = (%q, %v), want (/nonexistent/target, nil)", linkTarget, err)
		}
	})
}

func TestBackupPathFor(t *testing.T) {
	home := t.TempDir()
	t.Setenv("HOME", home)
	backupRoot := filepath.Join(home, ".config", "matushell", "backups", "config.bak-test")

	tests := []struct {
		name string
		dst  string
		want string
	}{
		{
			name: "strips .config prefix",
			dst:  filepath.Join(home, ".config", "hypr"),
			want: filepath.Join(backupRoot, "hypr"),
		},
		{
			name: "preserves nested path under .config",
			dst:  filepath.Join(home, ".config", "matushell", "hypr"),
			want: filepath.Join(backupRoot, "matushell", "hypr"),
		},
		{
			name: "keeps relative home path outside .config",
			dst:  filepath.Join(home, ".zshrc"),
			want: filepath.Join(backupRoot, ".zshrc"),
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := backupPathFor(backupRoot, tc.dst); got != tc.want {
				t.Errorf("backupPathFor(%q) = %q, want %q", tc.dst, got, tc.want)
			}
		})
	}
}

func TestMutexGroupToggle(t *testing.T) {
	tests := []struct {
		name         string
		initial      map[string]bool
		cursor       int
		wantSelected map[string]bool
	}{
		{
			name:         "selecting second item deselects first in same mutex group",
			initial:      map[string]bool{"alpha": true, "beta": false},
			cursor:       1,
			wantSelected: map[string]bool{"alpha": false, "beta": true},
		},
		{
			name:         "deselecting active item leaves group unselected",
			initial:      map[string]bool{"alpha": true, "beta": false},
			cursor:       0,
			wantSelected: map[string]bool{"alpha": false, "beta": false},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			m := setupModel{
				components: []Component{
					{ID: "alpha", MutexGroup: "group_a"},
					{ID: "beta", MutexGroup: "group_a"},
				},
				selected: tc.initial,
				cursor:   tc.cursor,
			}
			m.toggleCurrent()
			for id, want := range tc.wantSelected {
				if m.selected[id] != want {
					t.Errorf("selected[%q] = %v, want %v", id, m.selected[id], want)
				}
			}
		})
	}
}

func TestSplitDeferredHyprReload(t *testing.T) {
	tests := []struct {
		name         string
		in           string
		wantRem      string
		wantDeferred bool
	}{
		{
			name:         "standalone hyprctl reload is deferred",
			in:           "hyprctl reload",
			wantRem:      "",
			wantDeferred: true,
		},
		{
			name:         "absolute path hyprctl reload is deferred",
			in:           "/usr/bin/hyprctl reload",
			wantRem:      "",
			wantDeferred: true,
		},
		{
			name:         "chained with && keeps other command",
			in:           "fc-cache -f && hyprctl reload",
			wantRem:      "fc-cache -f",
			wantDeferred: true,
		},
		{
			name:         "chained with semicolon keeps other command",
			in:           "echo ok; hyprctl reload; echo done",
			wantRem:      "echo ok; echo done",
			wantDeferred: true,
		},
		{
			name:         "trailing hyprctl reload after semicolon keeps sibling command",
			in:           "fc-cache -f; hyprctl reload",
			wantRem:      "fc-cache -f",
			wantDeferred: true,
		},
		{
			name:         "mixed semicolon and && keeps sibling commands",
			in:           "echo a; hyprctl reload && echo b",
			wantRem:      "echo a && echo b",
			wantDeferred: true,
		},
		{
			name:         "unrelated command untouched",
			in:           "fc-cache -f",
			wantRem:      "fc-cache -f",
			wantDeferred: false,
		},
		{
			name:         "other hyprctl subcommand untouched",
			in:           "hyprctl version",
			wantRem:      "hyprctl version",
			wantDeferred: false,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			gotRem, gotDef := splitDeferredHyprReload(tc.in)
			if gotRem != tc.wantRem || gotDef != tc.wantDeferred {
				t.Errorf("splitDeferredHyprReload(%q) = (%q, %v), want (%q, %v)",
					tc.in, gotRem, gotDef, tc.wantRem, tc.wantDeferred)
			}
		})
	}
}

func TestApplyComponentDefersHyprReload(t *testing.T) {
	dotsDir := t.TempDir()
	dstDir := t.TempDir()
	backupDir := t.TempDir()

	if err := os.WriteFile(filepath.Join(dotsDir, "hypr.lua"), []byte("-- ok"), 0644); err != nil {
		t.Fatal(err)
	}
	marker := filepath.Join(t.TempDir(), "post-cmd-ran")

	fakeBin := t.TempDir()
	fakeHypr := filepath.Join(fakeBin, "hyprctl")
	script := "#!/bin/sh\ntouch " + marker + "\n"
	if err := os.WriteFile(fakeHypr, []byte(script), 0755); err != nil {
		t.Fatal(err)
	}
	t.Setenv("PATH", fakeBin+":"+os.Getenv("PATH"))

	comp := Component{
		ID:      "custom",
		Name:    "Custom",
		Source:  "hypr.lua",
		Target:  filepath.Join(dstDir, "hypr.lua"),
		PostCmd: "hyprctl reload",
	}

	res := ApplyComponent(dotsDir, comp, ApplyOptions{BackupRoot: backupDir})
	if res.Err != nil {
		t.Fatalf("ApplyComponent() err = %v", res.Err)
	}
	if !res.NeedsHyprReload {
		t.Errorf("expected NeedsHyprReload = true")
	}
	if _, err := os.Stat(marker); err == nil {
		t.Errorf("expected hyprctl reload NOT to be executed during ApplyComponent")
	}
}

func TestANSIColorPaletteBounds(t *testing.T) {
	for _, c := range []uint{
		uint(ansiRed), uint(ansiGreen), uint(ansiYellow), uint(ansiBlue),
		uint(ansiMagenta), uint(ansiCyan), uint(ansiWhite), uint(ansiBrightBlack),
		uint(ansiBrightCyan), uint(ansiBrightWhite),
	} {
		if c > 15 {
			t.Errorf("color code %d exceeds standard ANSI 16 palette (0..15)", c)
		}
	}
}

func TestTUIViewsRenderCleanly(t *testing.T) {
	t.Run("progress bar clamping", func(t *testing.T) {
		if got := renderProgressBar(10, -0.5); strings.Contains(got, "━") {
			t.Errorf("expected empty bar for negative fraction, got %q", got)
		}
		if got := renderProgressBar(10, 1.5); strings.Contains(got, "─") {
			t.Errorf("expected full bar for fraction > 1, got %q", got)
		}
	})

	t.Run("sync view contains logo and title", func(t *testing.T) {
		v := (syncModel{width: 76}).View()
		if !strings.Contains(v, "MATUSHELL") || !strings.Contains(v, "▄████▄") {
			t.Errorf("syncModel.View() missing expected banner/logo:\n%s", v)
		}
	})

	t.Run("setup view select and confirm stages", func(t *testing.T) {
		m := setupModel{
			title: "Matushell Setup",
			components: []Component{
				{ID: "hypr", Name: "Hyprland", Category: "WM", Description: "Window manager", Target: "~/.config/hypr"},
			},
			selected: map[string]bool{"hypr": true},
			changed:  map[string]bool{"hypr": true},
			width:    76,
		}
		v1 := m.View()
		if !strings.Contains(v1, "Hyprland") || !strings.Contains(v1, "1/1 selected") || !strings.Contains(v1, "changed") {
			t.Errorf("setup select view missing expected elements:\n%s", v1)
		}
		m.stage = stageConfirm
		v2 := m.View()
		if !strings.Contains(v2, "Review & Conflict Preview") || !strings.Contains(v2, "reload once") {
			t.Errorf("setup confirm view missing expected elements:\n%s", v2)
		}
	})

	t.Run("apply view shows progress percentage", func(t *testing.T) {
		m := applyModel{
			chosen:  []Component{{ID: "fish", Name: "Fish"}},
			summary: ApplySummary{Results: []ApplyResult{{ComponentID: "fish", Copied: []string{"~/.config/fish"}}}},
			index:   1,
			done:    true,
			width:   76,
		}
		v := m.View()
		if !strings.Contains(v, "100%") || !strings.Contains(v, "1/1") {
			t.Errorf("apply view missing progress readout:\n%s", v)
		}
	})

	t.Run("update view shows logo and steps", func(t *testing.T) {
		m := updateModel{
			width: 76,
			items: []updateItem{
				{label: "Update system", detail: "via paru", enabled: true, checked: true},
				{label: "Update matus-dots (optional)", detail: "git pull", enabled: true, checked: true},
			},
		}
		v := m.View()
		if !strings.Contains(v, "MATUSHELL UPDATE") || !strings.Contains(v, "2/2 steps selected") {
			t.Errorf("update view missing expected elements:\n%s", v)
		}
	})

	t.Run("update view handles empty items without NaN", func(t *testing.T) {
		v := (updateModel{width: 76}).View()
		if strings.Contains(v, "NaN") {
			t.Errorf("updateModel.View() contained NaN:\n%s", v)
		}
	})

	t.Run("doctor scan and report views render cleanly", func(t *testing.T) {
		scanView := (doctorScanModel{version: "1.0.0", width: 76}).View()
		if !strings.Contains(scanView, "MATUSHELL DOCTOR") || !strings.Contains(scanView, "▄████▄") {
			t.Errorf("doctorScanModel.View() missing expected banner/logo:\n%s", scanView)
		}
		reportView := RenderDoctorReportTUI(DoctorReportData{
			Version: "1.0.0",
			Distro:  "Arch Linux",
			Passed:  2,
			Failed:  1,
			Checks: []DoctorCheckItem{
				{Section: "Core", Name: "quickshell", Status: "ok", Detail: "v0.2"},
				{Section: "Core", Name: "hyprland", Status: "ok"},
				{Section: "Fonts", Name: "material", Status: "fail", Hint: "install ttf-material-symbols-variable"},
			},
			InstallCommands: []string{"paru -S ttf-material-symbols-variable"},
		})
		if strings.Contains(reportView, "▄████▄") || strings.Contains(reportView, "MATUSHELL DOCTOR") {
			t.Errorf("RenderDoctorReportTUI() should not repeat the logo banner:\n%s", reportView)
		}
		for _, want := range []string{"67%", "CORE", "FONTS", "Install missing packages", "paru -S", "Summary", "2 ok", "0 warn", "1 fail"} {
			if !strings.Contains(reportView, want) {
				t.Errorf("RenderDoctorReportTUI() missing %q:\n%s", want, reportView)
			}
		}
	})
}

func TestMoveTapeToBackup(t *testing.T) {
	t.Run("missing tape returns empty path", func(t *testing.T) {
		tmp := t.TempDir()
		backupDst := filepath.Join(tmp, "backups", "config.bak-test", "tapes-matushell")
		backupPath, err := moveTapeToBackup(filepath.Join(tmp, "missing"), backupDst)
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if backupPath != "" {
			t.Errorf("backupPath = %q, want empty", backupPath)
		}
	})

	t.Run("existing tape is moved into config.bak-<ts>/tapes-matushell", func(t *testing.T) {
		tmp := t.TempDir()
		tapeDir := filepath.Join(tmp, "matushell")
		if err := os.MkdirAll(tapeDir, 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(tapeDir, "tape.toml"), []byte("name = \"matushell\"\n"), 0644); err != nil {
			t.Fatal(err)
		}
		backupDst := filepath.Join(tmp, "backups", "config.bak-test", "tapes-matushell")
		backupPath, err := moveTapeToBackup(tapeDir, backupDst)
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if _, err := os.Lstat(tapeDir); !os.IsNotExist(err) {
			t.Errorf("expected original tape dir %q to be moved away, got err=%v", tapeDir, err)
		}
		if backupPath != backupDst {
			t.Fatalf("backupPath = %q, want %q", backupPath, backupDst)
		}
		got, err := os.ReadFile(filepath.Join(backupPath, "tape.toml"))
		if err != nil {
			t.Fatalf("read backed up file: %v", err)
		}
		if string(got) != "name = \"matushell\"\n" {
			t.Errorf("backed up tape.toml = %q, want original contents", string(got))
		}
	})

	t.Run("moves both matus and legacy matushell into the same timestamp folder", func(t *testing.T) {
		tmp := t.TempDir()
		tapesRoot := filepath.Join(tmp, ".tapes")
		backupRoot := filepath.Join(tmp, "backups", "config.bak-test")
		for _, name := range []string{"matus", "matushell"} {
			dir := filepath.Join(tapesRoot, name)
			if err := os.MkdirAll(dir, 0755); err != nil {
				t.Fatal(err)
			}
			if err := os.WriteFile(filepath.Join(dir, "tape.toml"), []byte("name = \""+name+"\"\n"), 0644); err != nil {
				t.Fatal(err)
			}
		}

		moved, err := moveTapesToBackup(tapesRoot, backupRoot)
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if len(moved) != 2 {
			t.Fatalf("len(moved) = %d, want 2", len(moved))
		}
		for _, name := range []string{"matus", "matushell"} {
			if _, err := os.Lstat(filepath.Join(tapesRoot, name)); !os.IsNotExist(err) {
				t.Errorf("expected %s to be moved away, got err=%v", name, err)
			}
			got, err := os.ReadFile(filepath.Join(backupRoot, "tapes-"+name, "tape.toml"))
			if err != nil {
				t.Fatalf("read backup for %s: %v", name, err)
			}
			if string(got) != "name = \""+name+"\"\n" {
				t.Errorf("backup %s tape.toml = %q", name, string(got))
			}
		}
	})

	t.Run("rollbackMovedTapes restores backups to original paths", func(t *testing.T) {
		tmp := t.TempDir()
		orig := filepath.Join(tmp, "tapes", "matus")
		bak := filepath.Join(tmp, "backups", "tapes-matus")
		if err := os.MkdirAll(filepath.Dir(orig), 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.MkdirAll(bak, 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(bak, "tape.toml"), []byte("restored"), 0644); err != nil {
			t.Fatal(err)
		}

		remaining := rollbackMovedTapes([]tapeBackup{{origPath: orig, backupPath: bak}})
		if len(remaining) != 0 {
			t.Fatalf("remaining = %v, want empty", remaining)
		}
		got, err := os.ReadFile(filepath.Join(orig, "tape.toml"))
		if err != nil {
			t.Fatalf("read restored file: %v", err)
		}
		if string(got) != "restored" {
			t.Errorf("restored tape.toml = %q, want restored", string(got))
		}
	})
}

func TestGitRemoteHeadRev(t *testing.T) {
	if _, err := exec.LookPath("git"); err != nil {
		t.Skip("git not available")
	}

	tmp := t.TempDir()
	remote := filepath.Join(tmp, "remote.git")
	work := filepath.Join(tmp, "work")

	runGit := func(dir string, args ...string) {
		t.Helper()
		cmd := exec.Command("git", append([]string{"-C", dir}, args...)...)
		cmd.Env = append(os.Environ(),
			"GIT_AUTHOR_NAME=test",
			"GIT_AUTHOR_EMAIL=test@example.com",
			"GIT_COMMITTER_NAME=test",
			"GIT_COMMITTER_EMAIL=test@example.com",
		)
		if out, err := cmd.CombinedOutput(); err != nil {
			t.Fatalf("git %v failed: %v\n%s", args, err, string(out))
		}
	}

	if err := os.MkdirAll(remote, 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(work, 0755); err != nil {
		t.Fatal(err)
	}
	runGit(remote, "init", "--bare")
	runGit(work, "init")
	if err := os.WriteFile(filepath.Join(work, "README.md"), []byte("hello"), 0644); err != nil {
		t.Fatal(err)
	}
	runGit(work, "add", ".")
	runGit(work, "commit", "-m", "init")
	wantRev := GitHeadRev(work)
	runGit(work, "remote", "add", "origin", "file://"+remote)
	runGit(work, "push", "-u", "origin", "HEAD")

	if got := GitRemoteHeadRev(work, "", 5*time.Second); got != wantRev {
		t.Errorf("GitRemoteHeadRev(work) = %q, want %q", got, wantRev)
	}
	if got := GitRemoteHeadRev("", "file://"+remote, 5*time.Second); got != wantRev {
		t.Errorf("GitRemoteHeadRev(url) = %q, want %q", got, wantRev)
	}
	if got := GitRemoteHeadRev("", "file://"+filepath.Join(tmp, "missing.git"), 5*time.Second); got != "" {
		t.Errorf("GitRemoteHeadRev(missing) = %q, want empty", got)
	}
}

func TestOptionalDepsWithMap(t *testing.T) {
	installedPkgs := map[string]bool{
		"fish":            true,
		"ripgrep-git":     true,
		"custom-tool-bin": true,
	}

	t.Run("isPkgInstalledWithMap matches exact and -bin/-git variants", func(t *testing.T) {
		cases := []struct {
			name string
			pkg  string
			want bool
		}{
			{name: "exact match", pkg: "fish", want: true},
			{name: "base matches -git", pkg: "ripgrep", want: true},
			{name: "-bin matches -git", pkg: "ripgrep-bin", want: true},
			{name: "base matches -bin", pkg: "custom-tool", want: true},
			{name: "missing pkg", pkg: "matus-definitely-nonexistent-pkg", want: false},
		}
		for _, tc := range cases {
			t.Run(tc.name, func(t *testing.T) {
				if got := isPkgInstalledWithMap(tc.pkg, installedPkgs, true); got != tc.want {
					t.Errorf("isPkgInstalledWithMap(%q) = %v, want %v", tc.pkg, got, tc.want)
				}
			})
		}
	})

	t.Run("checkOptionalDepsWithMap splits installed and missing", func(t *testing.T) {
		inst, miss := checkOptionalDepsWithMap(
			[]string{"fish", "ripgrep", "matus-missing-a", "matus-missing-b"},
			installedPkgs,
			true,
		)
		wantInst := []string{"fish", "ripgrep"}
		wantMiss := []string{"matus-missing-a", "matus-missing-b"}
		if strings.Join(inst, ",") != strings.Join(wantInst, ",") {
			t.Errorf("installed = %v, want %v", inst, wantInst)
		}
		if strings.Join(miss, ",") != strings.Join(wantMiss, ",") {
			t.Errorf("missing = %v, want %v", miss, wantMiss)
		}
	})

	t.Run("manifest and deduplicated missing helpers share component scan", func(t *testing.T) {
		components := []Component{
			{ID: "shell", OptionalDeps: []string{"fish", "matus-missing-b", "matus-missing-a"}},
			{ID: "empty"},
			{ID: "term", OptionalDeps: []string{"matus-missing-a", "ripgrep", "matus-missing-c"}},
		}

		byID := checkManifestOptionalDepsWithMap(components, installedPkgs, true)
		if _, ok := byID["empty"]; ok {
			t.Errorf("expected empty component to be omitted, got %v", byID["empty"])
		}
		if strings.Join(byID["shell"], ",") != "matus-missing-b,matus-missing-a" {
			t.Errorf("shell missing = %v, want [matus-missing-b matus-missing-a]", byID["shell"])
		}
		if strings.Join(byID["term"], ",") != "matus-missing-a,matus-missing-c" {
			t.Errorf("term missing = %v, want [matus-missing-a matus-missing-c]", byID["term"])
		}

		dedup := missingOptionalDepsWithMap(components, installedPkgs, true)
		wantDedup := []string{"matus-missing-b", "matus-missing-a", "matus-missing-c"}
		if strings.Join(dedup, ",") != strings.Join(wantDedup, ",") {
			t.Errorf("dedup missing = %v, want %v", dedup, wantDedup)
		}
	})

	t.Run("no pacman falls back to LookPath", func(t *testing.T) {
		if isPkgInstalledWithMap("matus-definitely-nonexistent-pkg", nil, false) {
			t.Errorf("expected nonexistent binary to return false when hasPacman=false")
		}
	})
}

func TestMergeStateIDs(t *testing.T) {
	tests := []struct {
		name     string
		existing []string
		added    []string
		want     []string
	}{
		{
			name:     "partial run preserves existing IDs",
			existing: []string{"hypr", "fish"},
			added:    []string{"kitty"},
			want:     []string{"hypr", "fish", "kitty"},
		},
		{
			name:     "deduplicates while preserving first-seen order",
			existing: []string{"hypr", "kitty", "hypr"},
			added:    []string{"kitty", "matugen", ""},
			want:     []string{"hypr", "kitty", "matugen"},
		},
		{
			name:     "empty existing returns added",
			existing: nil,
			added:    []string{"hypr", "fish"},
			want:     []string{"hypr", "fish"},
		},
		{
			name:     "both empty returns empty slice",
			existing: nil,
			added:    nil,
			want:     []string{},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := MergeStateIDs(tc.existing, tc.added)
			if !slices.Equal(got, tc.want) {
				t.Errorf("MergeStateIDs(%v, %v) = %v, want %v", tc.existing, tc.added, got, tc.want)
			}
		})
	}
}

func TestMissingDepOwnersFromMap(t *testing.T) {
	components := []Component{
		{ID: "fish", Name: "Fish Shell"},
		{ID: "kitty", Name: ""},
		{ID: "hypr", Name: "Hyprland"},
	}

	tests := []struct {
		name        string
		missingByID map[string][]string
		want        []MissingDepInfo
	}{
		{
			name:        "no missing deps returns nil",
			missingByID: map[string][]string{},
			want:        nil,
		},
		{
			name: "maps shared missing packages to all owning components and falls back to ID",
			missingByID: map[string][]string{
				"fish":  {"starship", "eza"},
				"kitty": {"starship", "kitty"},
			},
			want: []MissingDepInfo{
				{Package: "starship", ComponentIDs: []string{"fish", "kitty"}, ComponentNames: []string{"Fish Shell", "kitty"}},
				{Package: "eza", ComponentIDs: []string{"fish"}, ComponentNames: []string{"Fish Shell"}},
				{Package: "kitty", ComponentIDs: []string{"kitty"}, ComponentNames: []string{"kitty"}},
			},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := MissingDepOwnersFromMap(components, tc.missingByID)
			if len(got) != len(tc.want) {
				t.Fatalf("len(MissingDepOwnersFromMap) = %d, want %d (%+v)", len(got), len(tc.want), got)
			}
			for i := range tc.want {
				if got[i].Package != tc.want[i].Package ||
					!slices.Equal(got[i].ComponentIDs, tc.want[i].ComponentIDs) ||
					!slices.Equal(got[i].ComponentNames, tc.want[i].ComponentNames) {
					t.Errorf("entry %d = %+v, want %+v", i, got[i], tc.want[i])
				}
			}
		})
	}
}

func TestSetupTUIMissingDepsView(t *testing.T) {
	tests := []struct {
		name      string
		hasPacman bool
		aurHelper string
		isNixOS   bool
		wantSub   string
	}{
		{
			name:      "arch with paru notes auto install",
			hasPacman: true,
			aurHelper: "paru",
			wantSub:   "Will auto-install via paru -S --needed",
		},
		{
			name:      "arch without helper notes manual install",
			hasPacman: true,
			aurHelper: "",
			wantSub:   "No AUR helper found",
		},
		{
			name:    "nixos notes nix config option",
			isNixOS: true,
			wantSub: "programs.matus-shell.dots.components = [ ... ];",
		},
		{
			name:    "other non-arch notes distro package manager",
			wantSub: "your distro's package manager",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			m := setupModel{
				title: "Matushell Setup",
				components: []Component{
					{ID: "fish", Name: "Fish Shell", Target: "~/.config/fish"},
				},
				selected:    map[string]bool{"fish": true},
				missingDeps: map[string][]string{"fish": {"starship"}},
				stage:       stageMissingDeps,
				hasPacman:   tc.hasPacman,
				aurHelper:   tc.aurHelper,
				isNixOS:     tc.isNixOS,
				width:       76,
			}
			v := m.View()
			flat := strings.Join(strings.Fields(strings.ReplaceAll(v, "│", " ")), " ")
			for _, want := range []string{"Missing Packages", "starship", "Fish Shell", tc.wantSub} {
				if !strings.Contains(flat, want) {
					t.Errorf("missingDeps view missing %q:\n%s", want, v)
				}
			}
		})
	}
}

func TestSetupTUIMissingDepsTransitions(t *testing.T) {
	t.Run("confirm transitions to missing deps page when packages missing", func(t *testing.T) {
		m := setupModel{
			components:  []Component{{ID: "fish", Name: "Fish Shell"}},
			selected:    map[string]bool{"fish": true},
			missingDeps: map[string][]string{"fish": {"starship"}},
			stage:       stageConfirm,
		}
		nextModel, _ := m.Update(keyEnter())
		next := nextModel.(setupModel)
		if next.stage != stageMissingDeps {
			t.Errorf("stage = %v, want stageMissingDeps", next.stage)
		}
		if next.confirmed {
			t.Errorf("expected confirmed = false on transition to stageMissingDeps")
		}

		// esc returns to component selection
		escModel, _ := next.Update(keyEsc())
		esc := escModel.(setupModel)
		if esc.stage != stageSelect {
			t.Errorf("stage after esc = %v, want stageSelect", esc.stage)
		}

		// enter on missing deps confirms
		confModel, _ := next.Update(keyEnter())
		conf := confModel.(setupModel)
		if !conf.confirmed {
			t.Errorf("expected confirmed = true on enter from stageMissingDeps")
		}
	})

	t.Run("confirm skips missing deps page when none missing", func(t *testing.T) {
		m := setupModel{
			components:  []Component{{ID: "fish", Name: "Fish Shell"}},
			selected:    map[string]bool{"fish": true},
			missingDeps: map[string][]string{},
			stage:       stageConfirm,
		}
		nextModel, _ := m.Update(keyEnter())
		next := nextModel.(setupModel)
		if !next.confirmed {
			t.Errorf("expected confirmed = true when no missing deps")
		}
	})

	t.Run("standalone missing deps stage quits on esc instead of going back", func(t *testing.T) {
		m := setupModel{
			components:      []Component{{ID: "fish", Name: "Fish Shell"}},
			selected:        map[string]bool{"fish": true},
			missingDeps:     map[string][]string{"fish": {"starship"}},
			stage:           stageMissingDeps,
			onlyMissingDeps: true,
			width:           76,
		}
		v := m.View()
		if !strings.Contains(v, "continue") || !strings.Contains(v, "skip") {
			t.Errorf("standalone missingDeps view missing continue/skip hints:\n%s", v)
		}
		escModel, _ := m.Update(keyEsc())
		esc := escModel.(setupModel)
		if !esc.cancelled {
			t.Errorf("expected cancelled = true on esc from standalone missingDeps")
		}
		if esc.stage != stageMissingDeps {
			t.Errorf("stage = %v, want stageMissingDeps", esc.stage)
		}
	})

	t.Run("method picker routes to select or tapes missing deps", func(t *testing.T) {
		m := setupModel{
			title:            "Matushell Setup",
			components:       []Component{{ID: "fish", Name: "Fish Shell"}},
			selected:         map[string]bool{},
			missingDeps:      map[string][]string{"fish": {"starship"}},
			stage:            stageMethod,
			showMethodPicker: true,
			width:            76,
		}
		v := m.View()
		for _, want := range []string{"Install dots", "[recommended]", "Install dots with tapes", "[experimental]"} {
			if !strings.Contains(v, want) {
				t.Errorf("method picker view missing %q:\n%s", want, v)
			}
		}

		// Choosing recommended goes to stageSelect.
		nextModel, _ := m.Update(keyEnter())
		next := nextModel.(setupModel)
		if next.stage != stageSelect || next.useTapes {
			t.Errorf("expected stageSelect with useTapes=false, got stage=%v useTapes=%v", next.stage, next.useTapes)
		}

		// Esc from stageSelect goes back to stageMethod when method picker is active.
		backModel, _ := next.Update(keyEsc())
		back := backModel.(setupModel)
		if back.stage != stageMethod {
			t.Errorf("expected stageMethod after esc from stageSelect, got %v", back.stage)
		}

		// Choosing tapes goes to stageMissingDeps with useTapes=true.
		downModel, _ := back.Update(tea.KeyMsg{Type: tea.KeyDown})
		tapesModel, _ := downModel.(setupModel).Update(keyEnter())
		tapes := tapesModel.(setupModel)
		if tapes.stage != stageMissingDeps || !tapes.useTapes {
			t.Errorf("expected stageMissingDeps with useTapes=true, got stage=%v useTapes=%v", tapes.stage, tapes.useTapes)
		}

		// Esc from tapes stageMissingDeps returns to stageMethod.
		back2Model, _ := tapes.Update(keyEsc())
		back2 := back2Model.(setupModel)
		if back2.stage != stageMethod {
			t.Errorf("expected stageMethod after esc from tapes missingDeps, got %v", back2.stage)
		}
	})
}

func keyEnter() tea.KeyMsg { return tea.KeyMsg{Type: tea.KeyEnter} }
func keyEsc() tea.KeyMsg   { return tea.KeyMsg{Type: tea.KeyEsc} }

func TestProbeNonBinaryOptionalDep(t *testing.T) {
	t.Run("adw-gtk-theme detected via XDG_DATA_DIRS", func(t *testing.T) {
		tmp := t.TempDir()
		if err := os.MkdirAll(filepath.Join(tmp, "themes", "adw-gtk3"), 0o755); err != nil {
			t.Fatal(err)
		}
		t.Setenv("XDG_DATA_DIRS", tmp)
		if !ProbeNonBinaryOptionalDep("adw-gtk-theme") {
			t.Errorf("expected adw-gtk-theme to be detected")
		}
	})

	t.Run("darkly and qtengine detected via QT_PLUGIN_PATH", func(t *testing.T) {
		tmp := t.TempDir()
		if err := os.MkdirAll(filepath.Join(tmp, "styles"), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.MkdirAll(filepath.Join(tmp, "platformthemes"), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(tmp, "styles", "darkly6.so"), nil, 0o644); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(tmp, "platformthemes", "libqt6engine-plugin.so"), nil, 0o644); err != nil {
			t.Fatal(err)
		}
		t.Setenv("QT_PLUGIN_PATH", tmp)

		if !ProbeNonBinaryOptionalDep("darkly-bin") {
			t.Errorf("expected darkly-bin to be detected")
		}
		if !ProbeNonBinaryOptionalDep("qtengine") {
			t.Errorf("expected qtengine to be detected")
		}
	})

	t.Run("python-materialyoucolor detected via wrapped matugen script", func(t *testing.T) {
		tmp := t.TempDir()
		pyDir := filepath.Join(tmp, "pybin")
		binDir := filepath.Join(tmp, "bin")
		if err := os.MkdirAll(pyDir, 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.MkdirAll(binDir, 0o755); err != nil {
			t.Fatal(err)
		}
		// Fake python3 that succeeds on `import materialyoucolor`
		fakePy := filepath.Join(pyDir, "python3")
		if err := os.WriteFile(fakePy, []byte("#!/bin/sh\nexit 0\n"), 0o755); err != nil {
			t.Fatal(err)
		}
		// Fake wrapped matugen script referencing pyDir in PATH
		fakeMatugen := filepath.Join(binDir, "matugen")
		wrapper := "#!/bin/sh\nexport PATH=\"" + pyDir + ":${PATH}\"\nexec /bin/true \"$@\"\n"
		if err := os.WriteFile(fakeMatugen, []byte(wrapper), 0o755); err != nil {
			t.Fatal(err)
		}
		// Only binDir on PATH so global python3 is not found, forcing wrapper probe
		t.Setenv("PATH", binDir)
		if !ProbeNonBinaryOptionalDep("python-materialyoucolor") {
			t.Errorf("expected python-materialyoucolor to be detected via wrapped matugen")
		}
	})

	t.Run("unknown package returns false", func(t *testing.T) {
		if ProbeNonBinaryOptionalDep("nonexistent-pkg-xyz") {
			t.Errorf("expected false for unknown package")
		}
	})
}

func TestFindTapesBin(t *testing.T) {
	t.Run("finds tapes on PATH", func(t *testing.T) {
		tmp := t.TempDir()
		binDir := filepath.Join(tmp, "bin")
		if err := os.MkdirAll(binDir, 0o755); err != nil {
			t.Fatal(err)
		}
		fakeTapes := filepath.Join(binDir, "tapes")
		if err := os.WriteFile(fakeTapes, []byte("#!/bin/sh\n"), 0o755); err != nil {
			t.Fatal(err)
		}
		t.Setenv("HOME", tmp)
		t.Setenv("PATH", binDir)

		got, err := FindTapesBin()
		if err != nil {
			t.Fatalf("FindTapesBin() err = %v", err)
		}
		if got != fakeTapes {
			t.Errorf("FindTapesBin() = %q, want %q", got, fakeTapes)
		}
	})

	t.Run("falls back to ~/.local/bin/tapes when absent from PATH", func(t *testing.T) {
		tmp := t.TempDir()
		localBin := filepath.Join(tmp, ".local", "bin")
		if err := os.MkdirAll(localBin, 0o755); err != nil {
			t.Fatal(err)
		}
		fakeTapes := filepath.Join(localBin, "tapes")
		if err := os.WriteFile(fakeTapes, []byte("#!/bin/sh\n"), 0o755); err != nil {
			t.Fatal(err)
		}
		t.Setenv("HOME", tmp)
		t.Setenv("PATH", filepath.Join(tmp, "empty-bin"))

		got, err := FindTapesBin()
		if err != nil {
			t.Fatalf("FindTapesBin() err = %v", err)
		}
		if got != fakeTapes {
			t.Errorf("FindTapesBin() = %q, want %q", got, fakeTapes)
		}
	})

	t.Run("returns error when not installed", func(t *testing.T) {
		tmp := t.TempDir()
		t.Setenv("HOME", tmp)
		t.Setenv("PATH", filepath.Join(tmp, "empty-bin"))

		if got, err := FindTapesBin(); err == nil {
			t.Errorf("FindTapesBin() = %q, want error", got)
		}
	})
}

func TestInstallTapes(t *testing.T) {
	t.Run("errors when curl is missing", func(t *testing.T) {
		tmp := t.TempDir()
		t.Setenv("HOME", tmp)
		t.Setenv("PATH", filepath.Join(tmp, "empty-bin"))

		if _, err := InstallTapes(); err == nil || !strings.Contains(err.Error(), "curl") {
			t.Errorf("InstallTapes() err = %v, want curl missing error", err)
		}
	})

	t.Run("runs curl piped to bash and finds installed binary", func(t *testing.T) {
		tmp := t.TempDir()
		binDir := filepath.Join(tmp, "bin")
		if err := os.MkdirAll(binDir, 0o755); err != nil {
			t.Fatal(err)
		}
		bashPath, err := exec.LookPath("bash")
		if err != nil {
			t.Skip("bash not available")
		}
		if err := os.Symlink(bashPath, filepath.Join(binDir, "bash")); err != nil {
			t.Fatal(err)
		}
		mkdirPath, err := exec.LookPath("mkdir")
		if err != nil {
			t.Skip("mkdir not available")
		}
		chmodPath, err := exec.LookPath("chmod")
		if err != nil {
			t.Skip("chmod not available")
		}
		fakeCurl := filepath.Join(binDir, "curl")
		script := "#!/bin/sh\nprintf '%s\\n' '" + mkdirPath + " -p \"$HOME/.local/bin\" && printf \"#!/bin/sh\\n\" > \"$HOME/.local/bin/tapes\" && " + chmodPath + " +x \"$HOME/.local/bin/tapes\"'\n"
		if err := os.WriteFile(fakeCurl, []byte(script), 0o755); err != nil {
			t.Fatal(err)
		}
		t.Setenv("HOME", tmp)
		t.Setenv("PATH", binDir)

		got, err := InstallTapes()
		if err != nil {
			t.Fatalf("InstallTapes() err = %v", err)
		}
		want := filepath.Join(tmp, ".local", "bin", "tapes")
		if got != want {
			t.Errorf("InstallTapes() = %q, want %q", got, want)
		}
	})

	t.Run("errors if installer exits 0 without creating binary", func(t *testing.T) {
		tmp := t.TempDir()
		binDir := filepath.Join(tmp, "bin")
		if err := os.MkdirAll(binDir, 0o755); err != nil {
			t.Fatal(err)
		}
		bashPath, err := exec.LookPath("bash")
		if err != nil {
			t.Skip("bash not available")
		}
		if err := os.Symlink(bashPath, filepath.Join(binDir, "bash")); err != nil {
			t.Fatal(err)
		}
		fakeCurl := filepath.Join(binDir, "curl")
		if err := os.WriteFile(fakeCurl, []byte("#!/bin/sh\necho 'true'\n"), 0o755); err != nil {
			t.Fatal(err)
		}
		t.Setenv("HOME", tmp)
		t.Setenv("PATH", binDir)

		if _, err := InstallTapes(); err == nil || !strings.Contains(err.Error(), "not found") {
			t.Errorf("InstallTapes() err = %v, want not found error", err)
		}
	})
}

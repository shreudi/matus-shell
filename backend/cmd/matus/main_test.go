package main

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"

	tea "github.com/charmbracelet/bubbletea"

	"matus/internal/cli/dots"
)

func TestIsHelpFlag(t *testing.T) {
	tests := []struct {
		arg  string
		want bool
	}{
		{"-h", true},
		{"--help", true},
		{"help", true},
		{"status", false},
		{"-v", false},
		{"", false},
	}
	for _, tc := range tests {
		if got := isHelpFlag(tc.arg); got != tc.want {
			t.Errorf("isHelpFlag(%q) = %v; want %v", tc.arg, got, tc.want)
		}
	}
}

func TestResolveWallpaperPath(t *testing.T) {
	// 1. Wallpaper Engine we: prefix remains untouched
	wePath := "we:12345678"
	if got := resolveWallpaperPath(wePath); got != wePath {
		t.Errorf("resolveWallpaperPath(%q) = %q; want %q", wePath, got, wePath)
	}

	// 2. Home dir expansion
	home, err := os.UserHomeDir()
	if err == nil {
		tildePath := "~/Pictures/wall.png"
		want := filepath.Join(home, "Pictures", "wall.png")
		if got := resolveWallpaperPath(tildePath); got != want {
			t.Errorf("resolveWallpaperPath(%q) = %q; want %q", tildePath, got, want)
		}
	}

	// 3. Absolute path remains clean
	absPath := "/tmp/test/wall.png"
	if got := resolveWallpaperPath(absPath); got != absPath {
		t.Errorf("resolveWallpaperPath(%q) = %q; want %q", absPath, got, absPath)
	}
}

func TestKebabToCamel(t *testing.T) {
	tests := []struct {
		in   string
		want string
	}{
		{"toggle", "toggle"},
		{"setMode", "setMode"},
		{"stop-preview", "stopPreview"},
		{"toggle-pause", "togglePause"},
		{"set-mode", "setMode"},
		{"get-scheme-types", "getSchemeTypes"},
		{"set-scheme-type", "setSchemeType"},
		{"", ""},
	}
	for _, tc := range tests {
		if got := kebabToCamel(tc.in); got != tc.want {
			t.Errorf("kebabToCamel(%q) = %q; want %q", tc.in, got, tc.want)
		}
	}
}

func TestClosestCommand(t *testing.T) {
	tests := []struct {
		in   string
		want string
	}{
		{"logz", "logs"},
		{"scre", "screenshot"},
		{"kil", "kill"},
		{"xyzzy", ""},
	}
	for _, tc := range tests {
		if got := closestCommand(tc.in); got != tc.want {
			t.Errorf("closestCommand(%q) = %q; want %q", tc.in, got, tc.want)
		}
	}
}

func TestCommandsTable(t *testing.T) {
	seen := map[string]bool{}
	for _, cmd := range commandList() {
		if seen[cmd.name] {
			t.Errorf("duplicate command %q", cmd.name)
		}
		seen[cmd.name] = true
		if cmd.help == "" || cmd.run == nil {
			t.Errorf("command %q missing help or handler", cmd.name)
		}
	}
	// Removed wrappers and alias soup must stay gone; debug commands stay hidden.
	for _, gone := range []string{"wallpaper", "wp", "theme", "dnd", "gamemode", "keepawake", "cava", "overview", "ipc", "stop", "log"} {
		if findCommand(gone) != nil {
			t.Errorf("command %q should not be registered", gone)
		}
	}
	for _, hidden := range []string{"skwd", "clipnotify"} {
		cmd := findCommand(hidden)
		if cmd == nil || cmd.short != "" {
			t.Errorf("command %q should be registered but hidden from root help", hidden)
		}
	}
}

func TestParseRunFlags(t *testing.T) {
	tests := []struct {
		name              string
		args              []string
		allowForce        bool
		wantErr           bool
		wantVerbose       bool
		wantForce         bool
		wantDetach        bool
		wantSocket        string
		wantExplicitFlags []string
		wantQsArgs        []string
		wantDoubleDash    bool
	}{
		{
			name:              "run flags with pass-through qs args",
			args:              []string{"-v", "-d", "-s", "/tmp/m.sock", "--", "-p", "/tmp/shell.qml"},
			allowForce:        false,
			wantVerbose:       true,
			wantDetach:        true,
			wantSocket:        "/tmp/m.sock",
			wantExplicitFlags: []string{"-v", "-s", "/tmp/m.sock"},
			wantQsArgs:        []string{"-p", "/tmp/shell.qml"},
			wantDoubleDash:    true,
		},
		{
			name:              "restart accepts -f and --socket=",
			args:              []string{"-f", "--socket=/tmp/r.sock", "--no-qs"},
			allowForce:        true,
			wantForce:         true,
			wantSocket:        "/tmp/r.sock",
			wantExplicitFlags: []string{"--socket=/tmp/r.sock", "--no-qs"},
		},
		{
			name:       "run rejects -f",
			args:       []string{"-f"},
			allowForce: false,
			wantErr:    true,
		},
		{
			name:       "missing socket value errors",
			args:       []string{"-s"},
			allowForce: false,
			wantErr:    true,
		},
		{
			name:       "empty --socket= errors",
			args:       []string{"--socket="},
			allowForce: true,
			wantErr:    true,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got, err := parseRunFlags(tc.args, tc.allowForce)
			if tc.wantErr {
				if err == nil {
					t.Fatalf("parseRunFlags(%v, %v) expected error, got nil", tc.args, tc.allowForce)
				}
				return
			}
			if err != nil {
				t.Fatalf("parseRunFlags(%v, %v) unexpected error: %v", tc.args, tc.allowForce, err)
			}
			if got.verbose != tc.wantVerbose || got.force != tc.wantForce || got.detach != tc.wantDetach || got.hasDoubleDash != tc.wantDoubleDash {
				t.Errorf("parseRunFlags flags mismatch: got %+v", got)
			}
			if tc.wantSocket != "" && got.socketPath != tc.wantSocket {
				t.Errorf("socketPath = %q; want %q", got.socketPath, tc.wantSocket)
			}
			if !slices.Equal(got.explicitFlags, tc.wantExplicitFlags) {
				t.Errorf("explicitFlags = %v; want %v", got.explicitFlags, tc.wantExplicitFlags)
			}
			if !slices.Equal(got.qsArgs, tc.wantQsArgs) {
				t.Errorf("qsArgs = %v; want %v", got.qsArgs, tc.wantQsArgs)
			}
		})
	}
}

func TestRestartAndDoctorRegistered(t *testing.T) {
	for _, name := range []string{"restart", "doctor"} {
		cmd := findCommand(name)
		if cmd == nil {
			t.Fatalf("command %q not registered", name)
		}
		if cmd.group != "Daemon" || cmd.short == "" || cmd.help == "" {
			t.Errorf("command %q missing group/short/help: %+v", name, cmd)
		}
	}
}

func TestBuildSystemUpdateArgs(t *testing.T) {
	tests := []struct {
		name string
		pkg  string
		want []string
	}{
		{name: "stable package", pkg: "matus-shell", want: []string{"-Syu", "matus-shell"}},
		{name: "git package", pkg: "matus-shell-git", want: []string{"-Syu", "matus-shell-git"}},
		{name: "no package installed", pkg: "", want: []string{"-Syu"}},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := buildSystemUpdateArgs(tc.pkg)
			if !slices.Equal(got, tc.want) {
				t.Errorf("buildSystemUpdateArgs(%q) = %v, want %v", tc.pkg, got, tc.want)
			}
		})
	}
}

func TestFormatDotsStatusLine(t *testing.T) {
	tests := []struct {
		name   string
		local  string
		remote string
		want   string
	}{
		{name: "offline omits status", local: "3d25a8a1234", remote: "", want: "matus-dots 3d25a8a"},
		{name: "matching commit is up to date", local: "3d25a8a1234", remote: "3d25a8a1234", want: "matus-dots 3d25a8a (up to date)"},
		{name: "different commit is outdated", local: "3d25a8a1234", remote: "9f8e7d65432", want: "matus-dots 3d25a8a (outdated, latest 9f8e7d6)"},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := formatDotsStatusLine(tc.local, tc.remote); got != tc.want {
				t.Errorf("formatDotsStatusLine(%q, %q) = %q, want %q", tc.local, tc.remote, got, tc.want)
			}
		})
	}
}

func TestBuildUpdatePlan(t *testing.T) {
	tests := []struct {
		name          string
		hasPacman     bool
		skipPkg       bool
		daemonRunning bool
		helper        string
		wantDots      string
		want          UpdatePlan
	}{
		{
			name:          "non-Arch auto-skips pkg but still restarts running daemon",
			hasPacman:     false,
			skipPkg:       false,
			daemonRunning: true,
			helper:        "paru",
			wantDots:      "",
			want: UpdatePlan{
				UpgradePackage: false,
				UpdateDots:     true,
				RestartDaemon:  true,
			},
		},
		{
			name:          "non-Arch with explicit --skip-pkg skips daemon restart",
			hasPacman:     false,
			skipPkg:       true,
			daemonRunning: true,
			helper:        "",
			wantDots:      "",
			want: UpdatePlan{
				UpgradePackage: false,
				UpdateDots:     true,
				RestartDaemon:  false,
			},
		},
		{
			name:          "non-Arch with --no-dots disables dots update",
			hasPacman:     false,
			skipPkg:       false,
			daemonRunning: false,
			helper:        "",
			wantDots:      "no",
			want: UpdatePlan{
				UpgradePackage: false,
				UpdateDots:     false,
				RestartDaemon:  false,
			},
		},
		{
			name:          "Arch with --dots upgrades pkg and restarts daemon",
			hasPacman:     true,
			skipPkg:       false,
			daemonRunning: true,
			helper:        "paru",
			wantDots:      "yes",
			want: UpdatePlan{
				UpgradePackage: true,
				UpdateDots:     true,
				RestartDaemon:  true,
			},
		},
		{
			name:          "Arch with --skip-pkg skips pkg and daemon restart",
			hasPacman:     true,
			skipPkg:       true,
			daemonRunning: true,
			helper:        "paru",
			wantDots:      "yes",
			want: UpdatePlan{
				UpgradePackage: false,
				UpdateDots:     true,
				RestartDaemon:  false,
			},
		},
		{
			name:          "Arch without AUR helper skips pkg upgrade",
			hasPacman:     true,
			skipPkg:       false,
			daemonRunning: true,
			helper:        "",
			wantDots:      "yes",
			want: UpdatePlan{
				UpgradePackage: false,
				UpdateDots:     true,
				RestartDaemon:  true,
			},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := buildUpdatePlan(tc.hasPacman, tc.skipPkg, tc.daemonRunning, tc.helper, tc.wantDots)
			if got != tc.want {
				t.Errorf("buildUpdatePlan() = %+v; want %+v", got, tc.want)
			}
		})
	}
}

func TestComponentIDsFromMissingDeps(t *testing.T) {
	missing := []dots.MissingDepInfo{
		{Package: "starship", ComponentIDs: []string{"fish", "kitty"}},
		{Package: "eza", ComponentIDs: []string{"fish"}},
		{Package: "bat", ComponentIDs: []string{"", "zsh"}},
	}
	want := []string{"fish", "kitty", "zsh"}
	if got := componentIDsFromMissingDeps(missing); !slices.Equal(got, want) {
		t.Errorf("componentIDsFromMissingDeps() = %v, want %v", got, want)
	}
}

func TestSetupAndUpdateHelpIncludeNoInstallDeps(t *testing.T) {
	if !strings.Contains(setupHelp, "--no-install-deps") {
		t.Errorf("setupHelp missing --no-install-deps:\n%s", setupHelp)
	}
	if !strings.Contains(updateHelp, "--no-install-deps") {
		t.Errorf("updateHelp missing --no-install-deps:\n%s", updateHelp)
	}
}

func TestFormatShellStatusLine(t *testing.T) {
	tests := []struct {
		name        string
		isNix       bool
		pkgName     string
		pkgVer      string
		buildVer    string
		localCommit string
		remoteRev   string
		want        string
	}{
		// Nix
		{
			name:        "nix up to date",
			isNix:       true,
			buildVer:    "1fc625a",
			localCommit: "1fc625a987654321",
			remoteRev:   "1fc625a987654321",
			want:        "matus-shell nix 1fc625a (up to date)",
		},
		{
			name:        "nix outdated",
			isNix:       true,
			buildVer:    "1fc625a",
			localCommit: "1fc625a987654321",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell nix 1fc625a (outdated, latest 9f8e7d6)",
		},
		{
			name:        "nix offline",
			isNix:       true,
			buildVer:    "1fc625a",
			localCommit: "1fc625a987654321",
			remoteRev:   "",
			want:        "matus-shell nix 1fc625a",
		},
		{
			name:        "nix unstable no commit",
			isNix:       true,
			buildVer:    "unstable",
			localCommit: "",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell nix unstable",
		},
		{
			name:        "nix dirty up to date",
			isNix:       true,
			buildVer:    "1fc625a-dirty",
			localCommit: "1fc625a987654321-dirty",
			remoteRev:   "1fc625a987654321",
			want:        "matus-shell nix 1fc625a-dirty (up to date)",
		},
		{
			name:        "nix dirty outdated",
			isNix:       true,
			buildVer:    "1fc625a-dirty",
			localCommit: "1fc625a987654321-dirty",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell nix 1fc625a-dirty (outdated, latest 9f8e7d6)",
		},
		// Arch
		{
			name:        "arch up to date",
			isNix:       false,
			pkgName:     "matus-shell-git",
			pkgVer:      "r23.1fc625a-1",
			localCommit: "1fc625a987654321",
			remoteRev:   "1fc625a987654321",
			want:        "matus-shell matus-shell-git r23.1fc625a-1 (up to date)",
		},
		{
			name:        "arch outdated",
			isNix:       false,
			pkgName:     "matus-shell-git",
			pkgVer:      "r23.1fc625a-1",
			localCommit: "1fc625a987654321",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell matus-shell-git r23.1fc625a-1 (outdated, latest 9f8e7d6)",
		},
		{
			name:        "arch offline",
			isNix:       false,
			pkgName:     "matus-shell",
			pkgVer:      "1.0.0-1",
			localCommit: "1fc625a987654321",
			remoteRev:   "",
			want:        "matus-shell matus-shell 1.0.0-1",
		},
		{
			name:        "arch no commit",
			isNix:       false,
			pkgName:     "matus-shell",
			pkgVer:      "1.0.0-1",
			localCommit: "",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell matus-shell 1.0.0-1",
		},
		// Local / source
		{
			name:        "source up to date",
			isNix:       false,
			localCommit: "1fc625a987654321",
			remoteRev:   "1fc625a987654321",
			want:        "matus-shell source/local 1fc625a (up to date)",
		},
		{
			name:        "source outdated",
			isNix:       false,
			localCommit: "1fc625a987654321",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell source/local 1fc625a (outdated, latest 9f8e7d6)",
		},
		{
			name:        "source dirty up to date",
			isNix:       false,
			localCommit: "1fc625a987654321-dirty",
			remoteRev:   "1fc625a987654321",
			want:        "matus-shell source/local 1fc625a-dirty (up to date)",
		},
		{
			name:        "source offline",
			isNix:       false,
			localCommit: "1fc625a987654321",
			remoteRev:   "",
			want:        "matus-shell source/local 1fc625a",
		},
		{
			name:        "source no vcs info",
			isNix:       false,
			localCommit: "",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell source/local",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := formatShellStatusLine(tc.isNix, tc.pkgName, tc.pkgVer, tc.buildVer, tc.localCommit, tc.remoteRev)
			if got != tc.want {
				t.Errorf("formatShellStatusLine() = %q; want %q", got, tc.want)
			}
		})
	}
}

func TestNonArchUpdateHint(t *testing.T) {
	nixHint := nonArchUpdateHint(true)
	if !strings.Contains(nixHint, "Nix install detected") || !strings.Contains(nixHint, "nix flake update matus-shell") {
		t.Errorf("nonArchUpdateHint(true) = %q; want Nix-specific hint", nixHint)
	}
	otherHint := nonArchUpdateHint(false)
	if !strings.Contains(otherHint, "Non-Arch system detected") || !strings.Contains(otherHint, "git pull && make build") {
		t.Errorf("nonArchUpdateHint(false) = %q; want non-Arch hint", otherHint)
	}
}

func TestUpdateModelViewAndUpdate(t *testing.T) {
	keyMsg := func(k string) tea.KeyMsg {
		switch k {
		case "up":
			return tea.KeyMsg{Type: tea.KeyUp}
		case "down":
			return tea.KeyMsg{Type: tea.KeyDown}
		case "enter":
			return tea.KeyMsg{Type: tea.KeyEnter}
		case "esc":
			return tea.KeyMsg{Type: tea.KeyEsc}
		case "ctrl+c":
			return tea.KeyMsg{Type: tea.KeyCtrlC}
		default:
			return tea.KeyMsg{Type: tea.KeyRunes, Runes: []rune(k)}
		}
	}

	t.Run("view shows logo and selected count", func(t *testing.T) {
		m := updateModel{
			width: 76,
			items: []updateItem{
				{label: "Update system", detail: "via paru -Syu", enabled: true, checked: true},
				{label: "Update matus-dots (optional)", detail: "git pull", enabled: true, checked: true},
			},
		}
		v := m.View()
		if !strings.Contains(v, "MATUSHELL UPDATE") || !strings.Contains(v, "2/2 steps selected") {
			t.Errorf("updateModel.View() missing expected elements:\n%s", v)
		}
	})

	t.Run("view handles empty items without NaN", func(t *testing.T) {
		v := (updateModel{width: 76}).View()
		if strings.Contains(v, "NaN") {
			t.Errorf("updateModel.View() contained NaN:\n%s", v)
		}
	})

	t.Run("move down and up, toggle enabled and disabled", func(t *testing.T) {
		m := updateModel{
			width: 76,
			items: []updateItem{
				{label: "Update system", enabled: true, checked: true},
				{label: "Update matus-dots", enabled: true, checked: true},
				{label: "Restart daemon", enabled: false, checked: false},
			},
		}
		next, _ := m.Update(keyMsg("down"))
		m = next.(updateModel)
		if m.cursor != 1 {
			t.Fatalf("cursor = %d; want 1", m.cursor)
		}
		next, _ = m.Update(keyMsg(" "))
		m = next.(updateModel)
		if m.items[1].checked {
			t.Fatalf("expected enabled item 1 to toggle off")
		}
		next, _ = m.Update(keyMsg("down"))
		m = next.(updateModel)
		next, _ = m.Update(keyMsg(" "))
		m = next.(updateModel)
		if m.cursor != 2 || m.items[2].checked {
			t.Fatalf("expected disabled item 2 to remain unchecked at cursor 2 (cursor=%d, checked=%v)", m.cursor, m.items[2].checked)
		}
		next, _ = m.Update(keyMsg("up"))
		m = next.(updateModel)
		if m.cursor != 1 {
			t.Fatalf("cursor = %d; want 1 after up", m.cursor)
		}
		next, cmd := m.Update(keyMsg("enter"))
		m = next.(updateModel)
		if !m.confirmed || m.cancelled || cmd == nil {
			t.Fatalf("expected confirmed=true, cancelled=false, quit cmd on enter (got confirmed=%v cancelled=%v cmd=%v)", m.confirmed, m.cancelled, cmd)
		}
	})

	for _, k := range []string{"q", "esc", "ctrl+c"} {
		t.Run("cancel on "+k, func(t *testing.T) {
			m := updateModel{
				width: 76,
				items: []updateItem{{label: "Update system", enabled: true, checked: true}},
			}
			next, cmd := m.Update(keyMsg(k))
			res := next.(updateModel)
			if !res.cancelled || res.confirmed || cmd == nil {
				t.Fatalf("expected cancelled=true, confirmed=false, quit cmd on %q (got cancelled=%v confirmed=%v cmd=%v)", k, res.cancelled, res.confirmed, cmd)
			}
		})
	}
}

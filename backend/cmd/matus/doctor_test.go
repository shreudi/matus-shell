package main

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"

	"matus/internal/dots"
)

func TestParseOSReleaseAndIsArchDistro(t *testing.T) {
	tests := []struct {
		name     string
		content  string
		wantArch bool
		wantName string
	}{
		{
			name:     "Arch Linux",
			content:  "NAME=\"Arch Linux\"\nPRETTY_NAME=\"Arch Linux\"\nID=arch\n",
			wantArch: true,
			wantName: "Arch Linux",
		},
		{
			name:     "CachyOS via ID_LIKE",
			content:  "PRETTY_NAME=\"CachyOS\"\nID=cachyos\nID_LIKE=arch\n",
			wantArch: true,
			wantName: "CachyOS",
		},
		{
			name:     "EndeavourOS",
			content:  "PRETTY_NAME=\"EndeavourOS\"\nID=endeavouros\nID_LIKE=\"arch\"\n",
			wantArch: true,
			wantName: "EndeavourOS",
		},
		{
			name:     "Fedora is not Arch",
			content:  "PRETTY_NAME=\"Fedora Linux 42\"\nID=fedora\n",
			wantArch: false,
			wantName: "Fedora Linux 42",
		},
		{
			name:     "Ubuntu is not Arch",
			content:  "PRETTY_NAME=\"Ubuntu 24.04\"\nID=ubuntu\nID_LIKE=debian\n",
			wantArch: false,
			wantName: "Ubuntu 24.04",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			rel := parseOSRelease(tc.content)
			if rel["PRETTY_NAME"] != tc.wantName {
				t.Errorf("PRETTY_NAME = %q; want %q", rel["PRETTY_NAME"], tc.wantName)
			}
			if got := isArchDistro(rel); got != tc.wantArch {
				t.Errorf("isArchDistro() = %v; want %v", got, tc.wantArch)
			}
		})
	}
}

func TestIsNixOSDistro(t *testing.T) {
	tests := []struct {
		name    string
		content string
		want    bool
	}{
		{
			name:    "NixOS lowercase ID",
			content: "PRETTY_NAME=\"NixOS 25.05 (Warbler)\"\nID=nixos\n",
			want:    true,
		},
		{
			name:    "NixOS uppercase ID",
			content: "ID=NixOS\n",
			want:    true,
		},
		{
			name:    "Arch Linux is not NixOS",
			content: "PRETTY_NAME=\"Arch Linux\"\nID=arch\n",
			want:    false,
		},
		{
			name:    "Fedora is not NixOS",
			content: "PRETTY_NAME=\"Fedora Linux 42\"\nID=fedora\n",
			want:    false,
		},
		{
			name:    "empty os-release is not NixOS",
			content: "",
			want:    false,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			rel := parseOSRelease(tc.content)
			if got := isNixOSDistro(rel); got != tc.want {
				t.Errorf("isNixOSDistro() = %v; want %v", got, tc.want)
			}
		})
	}
}

func TestResolveShellQMLPath(t *testing.T) {
	envDir := t.TempDir()
	envShell := filepath.Join(envDir, "shell.qml")
	if err := os.WriteFile(envShell, []byte("import QtQuick\n"), 0644); err != nil {
		t.Fatal(err)
	}
	envCustom := filepath.Join(envDir, "custom.qml")
	if err := os.WriteFile(envCustom, []byte("import QtQuick\n"), 0644); err != nil {
		t.Fatal(err)
	}

	targetDir := t.TempDir()
	targetShell := filepath.Join(targetDir, "shell.qml")
	if err := os.WriteFile(targetShell, []byte("import QtQuick\n"), 0644); err != nil {
		t.Fatal(err)
	}

	tests := []struct {
		name   string
		envVal string
		target []string
		want   string
	}{
		{
			name:   "MATUS_SHELL_DIR directory takes precedence over target",
			envVal: envDir,
			target: []string{"-p", targetShell},
			want:   envShell,
		},
		{
			name:   "MATUS_SHELL_DIR explicit qml file takes precedence",
			envVal: envCustom,
			target: []string{"-c", "matus"},
			want:   envCustom,
		},
		{
			name:   "falls back to -p target when MATUS_SHELL_DIR unset",
			envVal: "",
			target: []string{"-p", targetShell},
			want:   targetShell,
		},
		{
			name:   "falls back to -p target when MATUS_SHELL_DIR nonexistent",
			envVal: filepath.Join(envDir, "does-not-exist"),
			target: []string{"-p", targetShell},
			want:   targetShell,
		},
		{
			name:   "returns empty for invalid target when MATUS_SHELL_DIR unset",
			envVal: "",
			target: []string{"-p", filepath.Join(targetDir, "missing.qml")},
			want:   "",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			t.Setenv("MATUS_SHELL_DIR", tc.envVal)
			if got := resolveShellQMLPath(tc.target); got != tc.want {
				t.Errorf("resolveShellQMLPath(%v) = %q; want %q", tc.target, got, tc.want)
			}
		})
	}
}

func TestParsePacmanQAndMatchArchPackage(t *testing.T) {
	installed := parsePacmanQ("quickshell-git 0.2.0.r10-1\nhyprland 0.49.0-1\nmatugen-bin 3.0.0-1\n")

	tests := []struct {
		dep     archDep
		wantPkg string
		wantVer string
		wantOK  bool
	}{
		{
			dep:     archDep{pkg: "quickshell", aliases: []string{"quickshell-git"}},
			wantPkg: "quickshell-git",
			wantVer: "0.2.0.r10-1",
			wantOK:  true,
		},
		{
			dep:     archDep{pkg: "hyprland", aliases: []string{"hyprland-git"}},
			wantPkg: "hyprland",
			wantVer: "0.49.0-1",
			wantOK:  true,
		},
		{
			dep:     archDep{pkg: "matugen", aliases: []string{"matugen-bin", "matugen-git"}},
			wantPkg: "matugen-bin",
			wantVer: "3.0.0-1",
			wantOK:  true,
		},
		{
			dep:    archDep{pkg: "cava"},
			wantOK: false,
		},
	}

	for _, tc := range tests {
		pkg, ver, ok := matchArchPackage(installed, tc.dep)
		if ok != tc.wantOK || pkg != tc.wantPkg || ver != tc.wantVer {
			t.Errorf("matchArchPackage(%s) = (%q, %q, %v); want (%q, %q, %v)",
				tc.dep.pkg, pkg, ver, ok, tc.wantPkg, tc.wantVer, tc.wantOK)
		}
	}
}

func TestParseFontFamilies(t *testing.T) {
	raw := "Google Sans Flex\nJetBrainsMono Nerd Font,JetBrainsMono NF\nMaterial Symbols Rounded\n"
	got := parseFontFamilies(raw)

	for _, want := range []string{"google sans flex", "jetbrainsmono nerd font", "jetbrainsmono nf", "material symbols rounded"} {
		if !got[want] {
			t.Errorf("expected font family %q in %v", want, got)
		}
	}
	if got["titan one"] {
		t.Errorf("unexpected font family 'titan one'")
	}
}

func TestFormatInstallHints(t *testing.T) {
	tests := []struct {
		name      string
		pacman    []string
		aur       []string
		aurHelper string
		want      []string
	}{
		{
			name:      "both pacman and aur with paru",
			pacman:    []string{"cava", "slurp"},
			aur:       []string{"skwd-deck-bin"},
			aurHelper: "paru",
			want: []string{
				"sudo pacman -S --needed cava slurp",
				"paru -S --needed skwd-deck-bin",
			},
		},
		{
			name:      "aur without helper uses placeholder",
			aur:       []string{"qt6-m3shapes-git"},
			aurHelper: "",
			want:      []string{"<paru|yay> -S --needed qt6-m3shapes-git"},
		},
		{
			name: "nothing missing",
			want: nil,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := formatInstallHints(tc.pacman, tc.aur, tc.aurHelper)
			if !slices.Equal(got, tc.want) {
				t.Errorf("formatInstallHints() = %v; want %v", got, tc.want)
			}
		})
	}
}

func TestCheckCompiledShaders(t *testing.T) {
	tmp := t.TempDir()
	fragDir := filepath.Join(tmp, "Shaders", "frag")
	qsbDir := filepath.Join(tmp, "Shaders", "qsb")
	if err := os.MkdirAll(fragDir, 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(qsbDir, 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(fragDir, "a.frag"), []byte("void main(){}"), 0644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(fragDir, "b.frag"), []byte("void main(){}"), 0644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(qsbDir, "a.frag.qsb"), []byte("qsb"), 0644); err != nil {
		t.Fatal(err)
	}

	chk := checkCompiledShaders("Shell & Runtime", tmp)
	if chk.Status != statusFail {
		t.Fatalf("expected fail when b.frag.qsb is missing; got %+v", chk)
	}

	if err := os.WriteFile(filepath.Join(qsbDir, "b.frag.qsb"), []byte("qsb"), 0644); err != nil {
		t.Fatal(err)
	}
	chk = checkCompiledShaders("Shell & Runtime", tmp)
	if chk.Status != statusOK {
		t.Fatalf("expected ok when all shaders compiled; got %+v", chk)
	}
}

func TestQMLModuleSearchPathsAndFindQMLModule(t *testing.T) {
	paths := qmlModuleSearchPaths("/opt/qml:/usr/lib/qt6/qml:", "/home/alice", "/custom/qml\n")
	want := []string{
		"/opt/qml",
		"/usr/lib/qt6/qml",
		"/home/alice/.local/lib/qt6/qml",
		"/custom/qml",
		"/usr/lib64/qt6/qml",
	}
	if !slices.Equal(paths, want) {
		t.Fatalf("qmlModuleSearchPaths() = %v; want %v", paths, want)
	}

	tmp := t.TempDir()
	modDir := filepath.Join(tmp, "M3Shapes")
	if err := os.MkdirAll(modDir, 0755); err != nil {
		t.Fatal(err)
	}
	qmldir := filepath.Join(modDir, "qmldir")
	if err := os.WriteFile(qmldir, []byte("module M3Shapes\n"), 0644); err != nil {
		t.Fatal(err)
	}

	got, ok := findQMLModule("M3Shapes", []string{filepath.Join(tmp, "missing"), tmp})
	if !ok || got != qmldir {
		t.Fatalf("findQMLModule() = (%q, %v); want (%q, true)", got, ok, qmldir)
	}

	if _, ok := findQMLModule("M3Shapes", []string{filepath.Join(tmp, "missing")}); ok {
		t.Fatalf("expected findQMLModule to return false when module is missing")
	}
}

func TestCheckArchDepNonArchAndM3Shapes(t *testing.T) {
	tmpWithMod := t.TempDir()
	qmldir := filepath.Join(tmpWithMod, "M3Shapes", "qmldir")
	if err := os.MkdirAll(filepath.Dir(qmldir), 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(qmldir, []byte("module M3Shapes\n"), 0644); err != nil {
		t.Fatal(err)
	}
	tmpEmpty := t.TempDir()

	m3Dep := archDep{pkg: "qt6-m3shapes-git", aliases: []string{"qt6-m3shapes"}, aur: true, required: true, purpose: "Material 3 Expressive shapes"}
	libDep := archDep{pkg: "qt6-base", required: true, purpose: "Qt6 core libraries"}

	tests := []struct {
		name        string
		dep         archDep
		installed   map[string]string
		hasPacman   bool
		isNixOS     bool
		qmlPaths    []string
		wantStatus  checkStatus
		wantMissing bool
		wantSkipped bool
		wantHintSub string
	}{
		{
			name:        "non-Arch library package without bin is skipped",
			dep:         libDep,
			hasPacman:   false,
			wantSkipped: true,
		},
		{
			name:        "Arch library package without pacman record fails",
			dep:         libDep,
			installed:   map[string]string{},
			hasPacman:   true,
			wantStatus:  statusFail,
			wantMissing: true,
		},
		{
			name:        "non-Arch M3Shapes found in QML path passes",
			dep:         m3Dep,
			hasPacman:   false,
			qmlPaths:    []string{tmpWithMod},
			wantStatus:  statusOK,
			wantMissing: false,
		},
		{
			name:        "non-Arch M3Shapes missing fails with make install-m3shapes hint",
			dep:         m3Dep,
			hasPacman:   false,
			qmlPaths:    []string{tmpEmpty},
			wantStatus:  statusFail,
			wantMissing: true,
			wantHintSub: "make install-m3shapes",
		},
		{
			name:        "Arch M3Shapes missing in pacman falls back to manual QML path",
			dep:         m3Dep,
			installed:   map[string]string{},
			hasPacman:   true,
			qmlPaths:    []string{tmpWithMod},
			wantStatus:  statusOK,
			wantMissing: false,
		},
		{
			name:        "Arch M3Shapes installed in pacman passes",
			dep:         m3Dep,
			installed:   map[string]string{"qt6-m3shapes-git": "0.1.0-1"},
			hasPacman:   true,
			qmlPaths:    []string{tmpEmpty},
			wantStatus:  statusOK,
			wantMissing: false,
		},
		{
			name: "NixOS missing host service dep emits nixHint",
			dep: archDep{
				pkg:     "gnome-keyring",
				bin:     "definitely-not-a-real-binary-matus-test",
				purpose: "secrets/keyring service",
				nixHint: "Enable services.gnome.gnome-keyring.enable = true; in your NixOS config",
			},
			hasPacman:   false,
			isNixOS:     true,
			wantStatus:  statusWarn,
			wantMissing: true,
			wantHintSub: "services.gnome.gnome-keyring.enable = true;",
		},
		{
			name: "non-NixOS missing dep does not emit nixHint",
			dep: archDep{
				pkg:     "gnome-keyring",
				bin:     "definitely-not-a-real-binary-matus-test",
				purpose: "secrets/keyring service",
				nixHint: "Enable services.gnome.gnome-keyring.enable = true; in your NixOS config",
			},
			hasPacman:   false,
			isNixOS:     false,
			wantStatus:  statusWarn,
			wantMissing: true,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			res := checkArchDep("Core Packages", tc.dep, tc.installed, tc.hasPacman, tc.isNixOS, tc.qmlPaths)
			if res.skipped != tc.wantSkipped {
				t.Fatalf("skipped = %v; want %v (chk=%+v)", res.skipped, tc.wantSkipped, res.check)
			}
			if res.skipped {
				return
			}
			if res.missing != tc.wantMissing {
				t.Fatalf("missing = %v; want %v (chk=%+v)", res.missing, tc.wantMissing, res.check)
			}
			if res.check.Status != tc.wantStatus {
				t.Fatalf("status = %q; want %q (chk=%+v)", res.check.Status, tc.wantStatus, res.check)
			}
			if tc.wantHintSub != "" && !strings.Contains(res.check.Hint, tc.wantHintSub) {
				t.Fatalf("hint = %q; want substring %q", res.check.Hint, tc.wantHintSub)
			}
			if tc.wantHintSub == "" && !tc.isNixOS && tc.dep.nixHint != "" && res.check.Hint != "" {
				t.Fatalf("unexpected hint %q on non-NixOS", res.check.Hint)
			}
		})
	}
}

func TestFormatDoctorDistroLabel(t *testing.T) {
	tests := []struct {
		name   string
		report doctorReport
		want   string
	}{
		{
			name:   "Arch with pacman",
			report: doctorReport{Distro: "Arch Linux", IsArch: true, HasPacman: true},
			want:   "Arch Linux",
		},
		{
			name:   "Arch without pacman falls back to distro name",
			report: doctorReport{Distro: "Arch-like Custom", IsArch: true, HasPacman: false},
			want:   "Arch-like Custom",
		},
		{
			name:   "Arch without pacman or distro falls back to non-Arch",
			report: doctorReport{IsArch: true, HasPacman: false},
			want:   "non-Arch",
		},
		{
			name:   "non-Arch with distro name",
			report: doctorReport{Distro: "Fedora Linux 42", IsArch: false, HasPacman: false},
			want:   "Fedora Linux 42",
		},
		{
			name:   "non-Arch without distro name",
			report: doctorReport{IsArch: false, HasPacman: false},
			want:   "non-Arch",
		},
		{
			name:   "NixOS without distro name falls back to NixOS",
			report: doctorReport{IsNixOS: true, HasPacman: false},
			want:   "NixOS",
		},
		{
			name:   "NixOS with distro name",
			report: doctorReport{Distro: "NixOS 25.05 (Warbler)", IsNixOS: true, HasPacman: false},
			want:   "NixOS 25.05 (Warbler)",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := formatDoctorDistroLabel(tc.report); got != tc.want {
				t.Fatalf("formatDoctorDistroLabel() = %q; want %q", got, tc.want)
			}
		})
	}
}

func TestLookPathArchDepBin(t *testing.T) {
	writeExec := func(dir, name string) string {
		t.Helper()
		p := filepath.Join(dir, name)
		if err := os.WriteFile(p, []byte("#!/bin/sh\n"), 0755); err != nil {
			t.Fatal(err)
		}
		return p
	}

	dep := archDep{pkg: "skwd-paper-bin", bin: "skwd-paper", binAliases: []string{"skwd-paper-v2"}}

	tests := []struct {
		name    string
		present []string
		wantBin string
		wantOK  bool
	}{
		{name: "primary binary present", present: []string{"skwd-paper"}, wantBin: "skwd-paper", wantOK: true},
		{name: "alias binary present", present: []string{"skwd-paper-v2"}, wantBin: "skwd-paper-v2", wantOK: true},
		{name: "both present prefers primary", present: []string{"skwd-paper-v2", "skwd-paper"}, wantBin: "skwd-paper", wantOK: true},
		{name: "neither present", present: nil, wantOK: false},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			dir := t.TempDir()
			for _, name := range tc.present {
				writeExec(dir, name)
			}
			t.Setenv("PATH", dir)

			gotPath, gotOK := lookPathArchDepBin(dep)
			if gotOK != tc.wantOK {
				t.Fatalf("lookPathArchDepBin() ok = %v; want %v (path=%q)", gotOK, tc.wantOK, gotPath)
			}
			if tc.wantOK && filepath.Base(gotPath) != tc.wantBin {
				t.Errorf("lookPathArchDepBin() base = %q; want %q", filepath.Base(gotPath), tc.wantBin)
			}
		})
	}
}

func TestCheckDotfileDepsWithMap(t *testing.T) {
	manifest := &dots.Manifest{
		Components: []dots.Component{
			{ID: "fish", Name: "Fish", OptionalDeps: []string{"fish", "starship-missing-test"}},
			{ID: "kitty", Name: "Kitty", OptionalDeps: []string{"starship-missing-test", "kitty-missing-test"}},
			{ID: "empty", Name: "Empty"},
		},
	}
	installedPkgs := map[string]string{
		"fish": "4.0.0-1",
	}

	checks, missingPkgs, missingCompIDs := checkDotfileDepsWithMap(
		"Dotfiles",
		[]string{"fish", "kitty", "empty", "unknown"},
		manifest,
		installedPkgs,
		true,
	)

	if len(checks) != 3 {
		t.Fatalf("len(checks) = %d, want 3 (%+v)", len(checks), checks)
	}
	if checks[0].Section != "Dotfiles" || checks[0].Status != statusOK || !strings.Contains(checks[0].Detail, "needed by Fish") {
		t.Errorf("check[0] = %+v, want Dotfiles OK mentioning Fish", checks[0])
	}
	if checks[1].Section != "Dotfiles" || checks[1].Status != statusWarn || !strings.Contains(checks[1].Detail, "needed by Fish, Kitty") {
		t.Errorf("check[1] = %+v, want Dotfiles WARN mentioning Fish, Kitty", checks[1])
	}
	if checks[2].Section != "Dotfiles" || checks[2].Status != statusWarn || !strings.Contains(checks[2].Detail, "needed by Kitty") {
		t.Errorf("check[2] = %+v, want Dotfiles WARN mentioning Kitty", checks[2])
	}

	wantMissingPkgs := []string{"starship-missing-test", "kitty-missing-test"}
	if !slices.Equal(missingPkgs, wantMissingPkgs) {
		t.Errorf("missingPkgs = %v, want %v", missingPkgs, wantMissingPkgs)
	}
	wantMissingCompIDs := []string{"fish", "kitty"}
	if !slices.Equal(missingCompIDs, wantMissingCompIDs) {
		t.Errorf("missingCompIDs = %v, want %v", missingCompIDs, wantMissingCompIDs)
	}
}

func TestFormatNixOSComponentsSnippet(t *testing.T) {
	tests := []struct {
		name string
		ids  []string
		want string
	}{
		{name: "empty returns empty", ids: nil, want: ""},
		{name: "single component", ids: []string{"kitty"}, want: `programs.matus-shell.dots.components = [ "kitty" ];`},
		{name: "multiple components", ids: []string{"fish", "kitty"}, want: `programs.matus-shell.dots.components = [ "fish" "kitty" ];`},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := formatNixOSComponentsSnippet(tc.ids); got != tc.want {
				t.Errorf("formatNixOSComponentsSnippet(%v) = %q, want %q", tc.ids, got, tc.want)
			}
		})
	}
}

func TestCheckNixOSDconf(t *testing.T) {
	tests := []struct {
		name    string
		present bool
		wantNil bool
	}{
		{name: "dconf present returns nil", present: true, wantNil: true},
		{name: "dconf missing returns warning", present: false, wantNil: false},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			lookPath := func(bin string) (string, error) {
				if tc.present && bin == "dconf" {
					return "/run/current-system/sw/bin/dconf", nil
				}
				return "", os.ErrNotExist
			}
			got := checkNixOSDconf("System & Environment", lookPath)
			if tc.wantNil && got != nil {
				t.Fatalf("checkNixOSDconf() = %+v; want nil", got)
			}
			if !tc.wantNil && (got == nil || got.Name != "dconf" || got.Status != statusWarn) {
				t.Fatalf("checkNixOSDconf() = %+v; want dconf warn", got)
			}
		})
	}
}

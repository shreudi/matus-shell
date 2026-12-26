package hostenv

import (
	"errors"
	"os"
	"path/filepath"
	"slices"
	"testing"
)

func TestDetectWith(t *testing.T) {
	tests := []struct {
		name          string
		osRelease     string
		osReleaseErr  error
		bins          map[string]string
		pacmanOut     string
		pacmanErr     error
		wantDistro    string
		wantArch      bool
		wantNixOS     bool
		wantHasPacman bool
		wantAUR       string
		wantPkgs      map[string]string
		wantPacmanQ   int
		wantOSReads   int
	}{
		{
			name:          "Arch Linux with pacman and paru",
			osRelease:     "PRETTY_NAME=\"Arch Linux\"\nID=arch\n",
			bins:          map[string]string{"pacman": "/usr/bin/pacman", "paru": "/usr/bin/paru", "yay": "/usr/bin/yay"},
			pacmanOut:     "matus-shell-git r10.abc-1\nhyprland 0.49.0-1\n",
			wantDistro:    "Arch Linux",
			wantArch:      true,
			wantHasPacman: true,
			wantAUR:       "paru",
			wantPkgs:      map[string]string{"matus-shell-git": "r10.abc-1", "hyprland": "0.49.0-1"},
			wantPacmanQ:   1,
			wantOSReads:   1,
		},
		{
			name:          "Arch Linux with yay fallback",
			osRelease:     "ID=arch\n",
			bins:          map[string]string{"pacman": "/usr/bin/pacman", "yay": "/usr/bin/yay"},
			pacmanOut:     "quickshell-git 0.2.0-1\n",
			wantDistro:    "arch",
			wantArch:      true,
			wantHasPacman: true,
			wantAUR:       "yay",
			wantPkgs:      map[string]string{"quickshell-git": "0.2.0-1"},
			wantPacmanQ:   1,
			wantOSReads:   1,
		},
		{
			name:          "Arch Linux when pacman -Q fails keeps empty non-nil map",
			osRelease:     "PRETTY_NAME=\"Arch Linux\"\nID=arch\n",
			bins:          map[string]string{"pacman": "/usr/bin/pacman"},
			pacmanErr:     errors.New("pacman db locked"),
			wantDistro:    "Arch Linux",
			wantArch:      true,
			wantHasPacman: true,
			wantPkgs:      map[string]string{},
			wantPacmanQ:   1,
			wantOSReads:   1,
		},
		{
			name:        "NixOS without pacman",
			osRelease:   "PRETTY_NAME=\"NixOS 25.05 (Warbler)\"\nID=nixos\n",
			bins:        map[string]string{"paru": "/run/current-system/sw/bin/paru"},
			wantDistro:  "NixOS 25.05 (Warbler)",
			wantNixOS:   true,
			wantPkgs:    map[string]string{},
			wantPacmanQ: 0,
			wantOSReads: 1,
		},
		{
			name:        "generic Linux without pacman",
			osRelease:   "PRETTY_NAME=\"Fedora Linux 42\"\nID=fedora\n",
			bins:        map[string]string{},
			wantDistro:  "Fedora Linux 42",
			wantPkgs:    map[string]string{},
			wantPacmanQ: 0,
			wantOSReads: 1,
		},
		{
			name:         "missing os-release returns empty snapshot",
			osReleaseErr: os.ErrNotExist,
			bins:         map[string]string{},
			wantPkgs:     map[string]string{},
			wantPacmanQ:  0,
			wantOSReads:  1,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			osReads := 0
			pacmanQCalls := 0
			p := Probe{
				ReadFile: func(path string) ([]byte, error) {
					if path == "/etc/os-release" {
						osReads++
						if tc.osReleaseErr != nil {
							return nil, tc.osReleaseErr
						}
						return []byte(tc.osRelease), nil
					}
					return nil, os.ErrNotExist
				},
				LookPath: func(bin string) (string, error) {
					if path, ok := tc.bins[bin]; ok {
						return path, nil
					}
					return "", os.ErrNotExist
				},
				RunCmd: func(name string, args ...string) ([]byte, error) {
					if name == "pacman" && len(args) == 1 && args[0] == "-Q" {
						pacmanQCalls++
						if tc.pacmanErr != nil {
							return nil, tc.pacmanErr
						}
						return []byte(tc.pacmanOut), nil
					}
					return nil, errors.New("unexpected command")
				},
			}

			got := DetectWith(p)
			if got.Distro != tc.wantDistro {
				t.Errorf("Distro = %q; want %q", got.Distro, tc.wantDistro)
			}
			if got.IsArch != tc.wantArch {
				t.Errorf("IsArch = %v; want %v", got.IsArch, tc.wantArch)
			}
			if got.IsNixOS != tc.wantNixOS {
				t.Errorf("IsNixOS = %v; want %v", got.IsNixOS, tc.wantNixOS)
			}
			if got.HasPacman != tc.wantHasPacman {
				t.Errorf("HasPacman = %v; want %v", got.HasPacman, tc.wantHasPacman)
			}
			if got.AURHelper != tc.wantAUR {
				t.Errorf("AURHelper = %q; want %q", got.AURHelper, tc.wantAUR)
			}
			if got.InstalledPkgs == nil {
				t.Fatalf("InstalledPkgs is nil; want non-nil map")
			}
			if len(got.InstalledPkgs) != len(tc.wantPkgs) {
				t.Fatalf("InstalledPkgs = %v; want %v", got.InstalledPkgs, tc.wantPkgs)
			}
			for k, wantV := range tc.wantPkgs {
				if got.InstalledPkgs[k] != wantV {
					t.Errorf("InstalledPkgs[%q] = %q; want %q", k, got.InstalledPkgs[k], wantV)
				}
			}
			if osReads != tc.wantOSReads {
				t.Errorf("os-release read count = %d; want %d", osReads, tc.wantOSReads)
			}
			if pacmanQCalls != tc.wantPacmanQ {
				t.Errorf("pacman -Q call count = %d; want %d", pacmanQCalls, tc.wantPacmanQ)
			}
		})
	}
}

func TestParseOSReleaseAndDistroChecks(t *testing.T) {
	tests := []struct {
		name      string
		content   string
		wantArch  bool
		wantNixOS bool
		wantName  string
	}{
		{
			name:     "Arch Linux",
			content:  "# comment\n\nNAME=\"Arch Linux\"\nPRETTY_NAME=\"Arch Linux\"\nID=arch\ninvalidline\n",
			wantArch: true,
			wantName: "Arch Linux",
		},
		{
			name:     "CachyOS via ID_LIKE",
			content:  "PRETTY_NAME='CachyOS'\nID=cachyos\nID_LIKE=arch\n",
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
			name:      "NixOS lowercase ID",
			content:   "PRETTY_NAME=\"NixOS 25.05 (Warbler)\"\nID=nixos\n",
			wantNixOS: true,
			wantName:  "NixOS 25.05 (Warbler)",
		},
		{
			name:      "NixOS uppercase ID",
			content:   "ID=NixOS\n",
			wantNixOS: true,
		},
		{
			name:     "Fedora is neither Arch nor NixOS",
			content:  "PRETTY_NAME=\"Fedora Linux 42\"\nID=fedora\n",
			wantName: "Fedora Linux 42",
		},
		{
			name:     "Ubuntu is neither Arch nor NixOS",
			content:  "PRETTY_NAME=\"Ubuntu 24.04\"\nID=ubuntu\nID_LIKE=debian\n",
			wantName: "Ubuntu 24.04",
		},
		{
			name:    "empty os-release",
			content: "",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			rel := ParseOSRelease(tc.content)
			if rel["PRETTY_NAME"] != tc.wantName {
				t.Errorf("PRETTY_NAME = %q; want %q", rel["PRETTY_NAME"], tc.wantName)
			}
			if got := IsArchDistro(rel); got != tc.wantArch {
				t.Errorf("IsArchDistro() = %v; want %v", got, tc.wantArch)
			}
			if got := IsNixOSDistro(rel); got != tc.wantNixOS {
				t.Errorf("IsNixOSDistro() = %v; want %v", got, tc.wantNixOS)
			}
		})
	}
}

func TestParsePacmanQAndMatchPackage(t *testing.T) {
	s := &Snapshot{
		InstalledPkgs: ParsePacmanQ("quickshell-git 0.2.0.r10-1\nhyprland 0.49.0-1\nmatugen-bin 3.0.0-1\nmalformedline\n"),
	}

	tests := []struct {
		name    string
		snap    *Snapshot
		pkg     string
		aliases []string
		wantPkg string
		wantVer string
		wantOK  bool
	}{
		{
			name:    "matches alias",
			snap:    s,
			pkg:     "quickshell",
			aliases: []string{"quickshell-git"},
			wantPkg: "quickshell-git",
			wantVer: "0.2.0.r10-1",
			wantOK:  true,
		},
		{
			name:    "matches exact name",
			snap:    s,
			pkg:     "hyprland",
			aliases: []string{"hyprland-git"},
			wantPkg: "hyprland",
			wantVer: "0.49.0-1",
			wantOK:  true,
		},
		{
			name:    "matches second alias",
			snap:    s,
			pkg:     "matugen",
			aliases: []string{"matugen-git", "matugen-bin"},
			wantPkg: "matugen-bin",
			wantVer: "3.0.0-1",
			wantOK:  true,
		},
		{
			name:   "missing package",
			snap:   s,
			pkg:    "cava",
			wantOK: false,
		},
		{
			name:   "nil receiver returns false",
			snap:   nil,
			pkg:    "hyprland",
			wantOK: false,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			pkg, ver, ok := tc.snap.MatchPackage(tc.pkg, tc.aliases...)
			if ok != tc.wantOK || pkg != tc.wantPkg || ver != tc.wantVer {
				t.Errorf("MatchPackage(%q, %v) = (%q, %q, %v); want (%q, %q, %v)",
					tc.pkg, tc.aliases, pkg, ver, ok, tc.wantPkg, tc.wantVer, tc.wantOK)
			}
		})
	}
}

func TestIsNixInstall(t *testing.T) {
	tests := []struct {
		name     string
		method   string
		execPath string
		want     bool
	}{
		{name: "ldflag nix", method: "nix", execPath: "/usr/bin/matus", want: true},
		{name: "ldflag nix with empty path", method: "nix", execPath: "", want: true},
		{name: "nix store path", method: "", execPath: "/nix/store/abc123-matus-shell/bin/matus", want: true},
		{name: "non-nix path", method: "", execPath: "/usr/bin/matus", want: false},
		{name: "empty method and path", method: "", execPath: "", want: false},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := IsNixInstall(tc.method, tc.execPath); got != tc.want {
				t.Errorf("IsNixInstall(%q, %q) = %v; want %v", tc.method, tc.execPath, got, tc.want)
			}
		})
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
			got := FormatInstallHints(tc.pacman, tc.aur, tc.aurHelper)
			if !slices.Equal(got, tc.want) {
				t.Errorf("FormatInstallHints() = %v; want %v", got, tc.want)
			}
		})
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
			if got := FormatNixOSComponentsSnippet(tc.ids); got != tc.want {
				t.Errorf("FormatNixOSComponentsSnippet(%v) = %q; want %q", tc.ids, got, tc.want)
			}
		})
	}
}

func TestProbeOptionalDep(t *testing.T) {
	tmp := t.TempDir()
	themeDir := filepath.Join(tmp, "themes", "adw-gtk3-dark")
	if err := os.MkdirAll(themeDir, 0o755); err != nil {
		t.Fatal(err)
	}

	p := Probe{
		LookPath: func(bin string) (string, error) {
			if bin == "fish" {
				return "/usr/bin/fish", nil
			}
			return "", os.ErrNotExist
		},
		Getenv: func(k string) string {
			if k == "XDG_DATA_DIRS" {
				return tmp
			}
			return ""
		},
		UserHomeDir: func() (string, error) { return "", os.ErrNotExist },
		Stat:        os.Stat,
		ReadDir:     os.ReadDir,
		ReadFile:    os.ReadFile,
		RunCmd:      func(string, ...string) ([]byte, error) { return nil, os.ErrNotExist },
	}

	archSnap := &Snapshot{
		HasPacman: true,
		InstalledPkgs: map[string]string{
			"kitty":       "0.40.0-1",
			"ripgrep-git": "14.1.0-1",
			"tool-bin":    "2.0.0-1",
		},
		probe: p,
	}
	nonArchSnap := &Snapshot{
		HasPacman: false,
		probe:     p,
	}

	tests := []struct {
		name       string
		snap       *Snapshot
		pkg        string
		wantDetail string
		wantOK     bool
	}{
		{name: "exact pacman match", snap: archSnap, pkg: "kitty", wantDetail: "0.40.0-1", wantOK: true},
		{name: "base matches -git variant", snap: archSnap, pkg: "ripgrep", wantDetail: "14.1.0-1 (ripgrep-git)", wantOK: true},
		{name: "-bin matches -git variant", snap: archSnap, pkg: "ripgrep-bin", wantDetail: "14.1.0-1 (ripgrep-git)", wantOK: true},
		{name: "base matches -bin variant", snap: archSnap, pkg: "tool", wantDetail: "2.0.0-1 (tool-bin)", wantOK: true},
		{name: "LookPath fallback", snap: nonArchSnap, pkg: "fish", wantDetail: "/usr/bin/fish", wantOK: true},
		{name: "non-binary fallback", snap: nonArchSnap, pkg: "adw-gtk-theme", wantDetail: "installed", wantOK: true},
		{name: "missing dependency", snap: nonArchSnap, pkg: "nonexistent-dep", wantDetail: "", wantOK: false},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			detail, ok := tc.snap.ProbeOptionalDep(tc.pkg)
			if ok != tc.wantOK || detail != tc.wantDetail {
				t.Errorf("ProbeOptionalDep(%q) = (%q, %v); want (%q, %v)",
					tc.pkg, detail, ok, tc.wantDetail, tc.wantOK)
			}
		})
	}
}

func TestProbeNonBinaryDep(t *testing.T) {
	t.Run("adw-gtk-theme detected via XDG_DATA_DIRS", func(t *testing.T) {
		tmp := t.TempDir()
		if err := os.MkdirAll(filepath.Join(tmp, "themes", "adw-gtk3"), 0o755); err != nil {
			t.Fatal(err)
		}
		s := &Snapshot{probe: Probe{
			Getenv: func(k string) string {
				if k == "XDG_DATA_DIRS" {
					return tmp
				}
				return ""
			},
			UserHomeDir: func() (string, error) { return "", os.ErrNotExist },
			Stat:        os.Stat,
		}}
		if !s.ProbeNonBinaryDep("adw-gtk-theme") {
			t.Errorf("expected adw-gtk-theme to be detected")
		}
	})

	t.Run("adw-gtk-theme detected via ~/.themes", func(t *testing.T) {
		home := t.TempDir()
		if err := os.MkdirAll(filepath.Join(home, ".themes", "adw-gtk3-dark"), 0o755); err != nil {
			t.Fatal(err)
		}
		s := &Snapshot{probe: Probe{
			Getenv:      func(string) string { return "" },
			UserHomeDir: func() (string, error) { return home, nil },
			Stat:        os.Stat,
		}}
		if !s.ProbeNonBinaryDep("adw-gtk-theme-git") {
			t.Errorf("expected adw-gtk-theme-git to be detected via ~/.themes")
		}
	})

	t.Run("darkly and qtengine detected via QT_PLUGIN_PATH", func(t *testing.T) {
		tmp := t.TempDir()
		for _, sub := range []string{"styles", "platformthemes"} {
			if err := os.MkdirAll(filepath.Join(tmp, sub), 0o755); err != nil {
				t.Fatal(err)
			}
		}
		if err := os.WriteFile(filepath.Join(tmp, "styles", "darkly6.so"), nil, 0o644); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(tmp, "platformthemes", "libqt6engine-plugin.so"), nil, 0o644); err != nil {
			t.Fatal(err)
		}
		s := &Snapshot{probe: Probe{
			Getenv: func(k string) string {
				if k == "QT_PLUGIN_PATH" {
					return tmp
				}
				return ""
			},
			UserHomeDir: func() (string, error) { return "", os.ErrNotExist },
			ReadDir:     os.ReadDir,
		}}
		if !s.ProbeNonBinaryDep("darkly-bin") {
			t.Errorf("expected darkly-bin to be detected")
		}
		if !s.ProbeNonBinaryDep("qtengine") {
			t.Errorf("expected qtengine to be detected")
		}
	})

	t.Run("python-materialyoucolor detected via system python3", func(t *testing.T) {
		s := &Snapshot{probe: Probe{
			LookPath: func(bin string) (string, error) {
				if bin == "python3" {
					return "/usr/bin/python3", nil
				}
				return "", os.ErrNotExist
			},
			RunCmd: func(name string, args ...string) ([]byte, error) {
				if name == "/usr/bin/python3" && slices.Equal(args, []string{"-c", "import materialyoucolor"}) {
					return nil, nil
				}
				return nil, errors.New("import failed")
			},
		}}
		if !s.ProbeNonBinaryDep("python-materialyoucolor") {
			t.Errorf("expected python-materialyoucolor to be detected via python3")
		}
	})

	t.Run("python-materialyoucolor detected via NixOS wrapped matugen", func(t *testing.T) {
		tmp := t.TempDir()
		pyDir := filepath.Join(tmp, "pybin")
		if err := os.MkdirAll(pyDir, 0o755); err != nil {
			t.Fatal(err)
		}
		fakePy := filepath.Join(pyDir, "python3")
		if err := os.WriteFile(fakePy, []byte("#!/bin/sh\n"), 0o755); err != nil {
			t.Fatal(err)
		}
		wrapper := "#!/bin/sh\nexport PATH=\"" + pyDir + ":${PATH}\"\nexec /nix/store/real-matugen \"$@\"\n"
		s := &Snapshot{probe: Probe{
			LookPath: func(bin string) (string, error) {
				if bin == "matugen" {
					return "/run/current-system/sw/bin/matugen", nil
				}
				return "", os.ErrNotExist
			},
			ReadFile: func(path string) ([]byte, error) {
				if path == "/run/current-system/sw/bin/matugen" {
					return []byte(wrapper), nil
				}
				return nil, os.ErrNotExist
			},
			Stat: os.Stat,
			RunCmd: func(name string, args ...string) ([]byte, error) {
				if name == fakePy && slices.Equal(args, []string{"-c", "import materialyoucolor"}) {
					return nil, nil
				}
				return nil, errors.New("import failed")
			},
		}}
		if !s.ProbeNonBinaryDep("python-materialyoucolor") {
			t.Errorf("expected python-materialyoucolor to be detected via wrapped matugen")
		}
	})

	t.Run("unknown package and zero/nil snapshots return false safely", func(t *testing.T) {
		var nilSnap *Snapshot
		if nilSnap.ProbeNonBinaryDep("nonexistent-pkg-xyz") {
			t.Errorf("expected false for unknown package on nil snapshot")
		}
		if (&Snapshot{}).ProbeNonBinaryDep("nonexistent-pkg-xyz") {
			t.Errorf("expected false for unknown package on zero snapshot")
		}
	})
}

func TestMatusPackage(t *testing.T) {
	tests := []struct {
		name     string
		snap     *Snapshot
		wantName string
		wantVer  string
	}{
		{
			name:     "prefers stable over git",
			snap:     &Snapshot{InstalledPkgs: map[string]string{"matus-shell": "1.2.3-1", "matus-shell-git": "r10-1"}},
			wantName: "matus-shell",
			wantVer:  "1.2.3-1",
		},
		{
			name:     "falls back to git package",
			snap:     &Snapshot{InstalledPkgs: map[string]string{"matus-shell-git": "r10.abc-1"}},
			wantName: "matus-shell-git",
			wantVer:  "r10.abc-1",
		},
		{
			name: "neither installed",
			snap: &Snapshot{InstalledPkgs: map[string]string{"hyprland": "0.49.0-1"}},
		},
		{
			name: "nil snapshot",
			snap: nil,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			name, ver := tc.snap.MatusPackage()
			if name != tc.wantName || ver != tc.wantVer {
				t.Errorf("MatusPackage() = (%q, %q); want (%q, %q)", name, ver, tc.wantName, tc.wantVer)
			}
		})
	}
}

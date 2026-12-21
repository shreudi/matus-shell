package main

import (
	"os"
	"path/filepath"
	"slices"
	"testing"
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

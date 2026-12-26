package hostenv

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

// Probe holds injectable OS hooks so environment detection can be tested deterministically.
// Any nil field falls back to its standard library implementation.
type Probe struct {
	ReadFile    func(string) ([]byte, error)
	LookPath    func(string) (string, error)
	RunCmd      func(name string, args ...string) ([]byte, error)
	Stat        func(string) (os.FileInfo, error)
	ReadDir     func(string) ([]os.DirEntry, error)
	Getenv      func(string) string
	UserHomeDir func() (string, error)
}

func defaultProbe() Probe {
	return Probe{
		ReadFile: os.ReadFile,
		LookPath: exec.LookPath,
		RunCmd: func(name string, args ...string) ([]byte, error) {
			return exec.Command(name, args...).Output()
		},
		Stat:        os.Stat,
		ReadDir:     os.ReadDir,
		Getenv:      os.Getenv,
		UserHomeDir: os.UserHomeDir,
	}
}

func (p Probe) withDefaults() Probe {
	def := defaultProbe()
	if p.ReadFile == nil {
		p.ReadFile = def.ReadFile
	}
	if p.LookPath == nil {
		p.LookPath = def.LookPath
	}
	if p.RunCmd == nil {
		p.RunCmd = def.RunCmd
	}
	if p.Stat == nil {
		p.Stat = def.Stat
	}
	if p.ReadDir == nil {
		p.ReadDir = def.ReadDir
	}
	if p.Getenv == nil {
		p.Getenv = def.Getenv
	}
	if p.UserHomeDir == nil {
		p.UserHomeDir = def.UserHomeDir
	}
	return p
}

// Snapshot captures detected distro, package manager, and installed pacman packages once.
type Snapshot struct {
	Distro        string
	IsArch        bool
	IsNixOS       bool
	HasPacman     bool
	AURHelper     string
	InstalledPkgs map[string]string
	probe         Probe
}

// Detect inspects the current host environment using standard library OS calls.
func Detect() *Snapshot {
	return DetectWith(Probe{})
}

// DetectWith inspects the host environment using p (defaulting any nil hooks).
func DetectWith(p Probe) *Snapshot {
	p = p.withDefaults()
	s := &Snapshot{
		InstalledPkgs: map[string]string{},
		probe:         p,
	}

	if data, err := p.ReadFile("/etc/os-release"); err == nil {
		osRel := ParseOSRelease(string(data))
		s.Distro = osRel["PRETTY_NAME"]
		if s.Distro == "" {
			s.Distro = osRel["ID"]
		}
		s.IsArch = IsArchDistro(osRel)
		s.IsNixOS = IsNixOSDistro(osRel)
	}

	if _, err := p.LookPath("pacman"); err == nil {
		s.HasPacman = true
		for _, helper := range []string{"paru", "yay"} {
			if _, err := p.LookPath(helper); err == nil {
				s.AURHelper = helper
				break
			}
		}
		if out, err := p.RunCmd("pacman", "-Q"); err == nil {
			s.InstalledPkgs = ParsePacmanQ(string(out))
		}
	}

	return s
}

func (s *Snapshot) getProbe() Probe {
	if s == nil {
		return defaultProbe()
	}
	return s.probe.withDefaults()
}

// ParseOSRelease parses key=value pairs from /etc/os-release content.
func ParseOSRelease(data string) map[string]string {
	out := map[string]string{}
	for _, line := range strings.Split(data, "\n") {
		line = strings.TrimSpace(line)
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		k, v, ok := strings.Cut(line, "=")
		if !ok {
			continue
		}
		out[k] = strings.Trim(v, `"'`)
	}
	return out
}

// IsArchDistro reports whether osRel represents Arch Linux or an Arch derivative.
func IsArchDistro(osRel map[string]string) bool {
	id := strings.ToLower(osRel["ID"])
	if id == "arch" || id == "archarm" || id == "endeavouros" || id == "cachyos" || id == "garuda" || id == "manjaro" {
		return true
	}
	for _, like := range strings.Fields(strings.ToLower(osRel["ID_LIKE"])) {
		if like == "arch" || like == "archlinux" {
			return true
		}
	}
	return false
}

// IsNixOSDistro reports whether osRel represents NixOS.
func IsNixOSDistro(osRel map[string]string) bool {
	return strings.ToLower(osRel["ID"]) == "nixos"
}

// ParsePacmanQ parses `pacman -Q` output ("<name> <version>") into a map.
func ParsePacmanQ(output string) map[string]string {
	pkgs := map[string]string{}
	for _, line := range strings.Split(output, "\n") {
		fields := strings.Fields(line)
		if len(fields) >= 2 {
			pkgs[fields[0]] = fields[1]
		}
	}
	return pkgs
}

// IsNixInstall reports whether the running binary was installed via Nix.
func IsNixInstall(method, execPath string) bool {
	if method == "nix" {
		return true
	}
	if execPath == "" {
		return false
	}
	resolved := execPath
	if eval, err := filepath.EvalSymlinks(execPath); err == nil {
		resolved = eval
	}
	return strings.HasPrefix(resolved, "/nix/store/")
}

// FormatInstallHints builds pacman and AUR install command suggestions.
func FormatInstallHints(missingPacman, missingAUR []string, aurHelper string) []string {
	var cmds []string
	if len(missingPacman) > 0 {
		cmds = append(cmds, "sudo pacman -S --needed "+strings.Join(missingPacman, " "))
	}
	if len(missingAUR) > 0 {
		helper := aurHelper
		if helper == "" {
			helper = "<paru|yay>"
		}
		cmds = append(cmds, helper+" -S --needed "+strings.Join(missingAUR, " "))
	}
	return cmds
}

// FormatNixOSComponentsSnippet formats the NixOS flake module components snippet.
func FormatNixOSComponentsSnippet(componentIDs []string) string {
	if len(componentIDs) == 0 {
		return ""
	}
	quoted := make([]string, len(componentIDs))
	for i, id := range componentIDs {
		quoted[i] = fmt.Sprintf(`"%s"`, id)
	}
	return fmt.Sprintf("programs.matus-shell.dots.components = [ %s ];", strings.Join(quoted, " "))
}

// MatchPackage checks whether pkg or any alias is present in the cached pacman snapshot.
func (s *Snapshot) MatchPackage(pkg string, aliases ...string) (matchedPkg, ver string, ok bool) {
	if s == nil {
		return "", "", false
	}
	if v, found := s.InstalledPkgs[pkg]; found {
		return pkg, v, true
	}
	for _, alias := range aliases {
		if v, found := s.InstalledPkgs[alias]; found {
			return alias, v, true
		}
	}
	return "", "", false
}

// ProbeOptionalDep checks whether an optional dotfile dependency is available via
// pacman (exact or -bin/-git variant), PATH lookup, or non-binary filesystem/runtime probes.
func (s *Snapshot) ProbeOptionalDep(pkg string) (detail string, ok bool) {
	if s != nil && s.HasPacman {
		if v, found := s.InstalledPkgs[pkg]; found {
			return v, true
		}
		base := stripAURVariant(pkg)
		for _, variant := range []string{base, base + "-bin", base + "-git"} {
			if variant != pkg {
				if v, found := s.InstalledPkgs[variant]; found {
					return v + " (" + variant + ")", true
				}
			}
		}
	}
	p := s.getProbe()
	if path, err := p.LookPath(pkg); err == nil {
		return path, true
	}
	if s.ProbeNonBinaryDep(pkg) {
		return "installed", true
	}
	return "", false
}

// ProbeNonBinaryDep detects known non-binary dotfile dependencies (GTK themes,
// Qt6 plugins, Python libraries) on non-Arch distros such as NixOS.
func (s *Snapshot) ProbeNonBinaryDep(pkg string) bool {
	p := s.getProbe()
	switch stripAURVariant(pkg) {
	case "adw-gtk-theme":
		return hasGTKTheme(p, "adw-gtk3") || hasGTKTheme(p, "adw-gtk3-dark")
	case "darkly":
		return hasQt6Plugin(p, "styles", "darkly")
	case "qtengine":
		return hasQt6Plugin(p, "platformthemes", "qt6engine") || hasQt6Plugin(p, "platformthemes", "qtengine")
	case "python-materialyoucolor":
		return hasPythonMaterialYouColor(p)
	default:
		return false
	}
}

// MatusPackage returns the installed Matushell package name and version from the
// cached pacman snapshot, checking matus-shell before matus-shell-git.
func (s *Snapshot) MatusPackage() (name, ver string) {
	if s == nil {
		return "", ""
	}
	for _, candidate := range []string{"matus-shell", "matus-shell-git"} {
		if v, ok := s.InstalledPkgs[candidate]; ok {
			return candidate, v
		}
	}
	return "", ""
}

func stripAURVariant(pkg string) string {
	return strings.TrimSuffix(strings.TrimSuffix(pkg, "-bin"), "-git")
}

func hasGTKTheme(p Probe, name string) bool {
	var dirs []string
	if home, err := p.UserHomeDir(); err == nil && home != "" {
		dirs = append(dirs,
			filepath.Join(home, ".local", "share"),
			filepath.Join(home, ".themes"),
			filepath.Join(home, ".nix-profile", "share"),
		)
	}
	if xdg := p.Getenv("XDG_DATA_DIRS"); xdg != "" {
		dirs = append(dirs, filepath.SplitList(xdg)...)
	}
	if user := p.Getenv("USER"); user != "" {
		dirs = append(dirs, filepath.Join("/etc/profiles/per-user", user, "share"))
	}
	dirs = append(dirs, "/run/current-system/sw/share", "/usr/local/share", "/usr/share")

	for _, dir := range dirs {
		if dir == "" {
			continue
		}
		// ~/.themes/<name> vs <share>/themes/<name>
		candidate := filepath.Join(dir, "themes", name)
		if filepath.Base(dir) == ".themes" {
			candidate = filepath.Join(dir, name)
		}
		if info, err := p.Stat(candidate); err == nil && info.IsDir() {
			return true
		}
	}
	return false
}

func hasQt6Plugin(p Probe, subdir, needle string) bool {
	var dirs []string
	if qtPath := p.Getenv("QT_PLUGIN_PATH"); qtPath != "" {
		dirs = append(dirs, filepath.SplitList(qtPath)...)
	}
	if home, err := p.UserHomeDir(); err == nil && home != "" {
		dirs = append(dirs, filepath.Join(home, ".nix-profile", "lib", "qt-6", "plugins"))
	}
	if user := p.Getenv("USER"); user != "" {
		dirs = append(dirs, filepath.Join("/etc/profiles/per-user", user, "lib", "qt-6", "plugins"))
	}
	dirs = append(dirs,
		"/run/current-system/sw/lib/qt-6/plugins",
		"/usr/lib/qt6/plugins",
		"/usr/lib64/qt6/plugins",
	)

	needleLower := strings.ToLower(needle)
	for _, dir := range dirs {
		if dir == "" {
			continue
		}
		entries, err := p.ReadDir(filepath.Join(dir, subdir))
		if err != nil {
			continue
		}
		for _, e := range entries {
			name := strings.ToLower(e.Name())
			if strings.Contains(name, needleLower) && strings.HasSuffix(name, ".so") {
				return true
			}
		}
	}
	return false
}

func hasPythonMaterialYouColor(p Probe) bool {
	if py, err := p.LookPath("python3"); err == nil {
		if _, err := p.RunCmd(py, "-c", "import materialyoucolor"); err == nil {
			return true
		}
	}
	// On NixOS, matugen is wrapped with a private python3 + materialyoucolor PATH prefix.
	matugenPath, err := p.LookPath("matugen")
	if err != nil {
		return false
	}
	data, err := p.ReadFile(matugenPath)
	if err != nil || !strings.HasPrefix(string(data), "#!") {
		return false
	}
	for _, line := range strings.Split(string(data), "\n") {
		if !strings.Contains(line, "PATH") {
			continue
		}
		for _, field := range strings.FieldsFunc(line, func(r rune) bool {
			return r == '\'' || r == '"' || r == ':' || r == '=' || r == ' ' || r == '\t'
		}) {
			if !strings.HasPrefix(field, "/") {
				continue
			}
			py := filepath.Join(field, "python3")
			if info, err := p.Stat(py); err == nil && !info.IsDir() {
				if _, err := p.RunCmd(py, "-c", "import materialyoucolor"); err == nil {
					return true
				}
			}
		}
	}
	return false
}

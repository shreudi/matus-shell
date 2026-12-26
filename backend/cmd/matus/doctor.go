package main

import (
	"encoding/json"
	"fmt"
	"net"
	"os"
	"os/exec"
	"os/user"
	"path/filepath"
	"sort"
	"strings"
	"time"

	"matus/internal/dots"
	"matus/internal/supervisor"
)

type checkStatus string

const (
	statusOK   checkStatus = "ok"
	statusWarn checkStatus = "warn"
	statusFail checkStatus = "fail"
)

type doctorCheck struct {
	Section string      `json:"section"`
	Name    string      `json:"name"`
	Status  checkStatus `json:"status"`
	Detail  string      `json:"detail,omitempty"`
	Hint    string      `json:"hint,omitempty"`
	Pkg     string      `json:"package,omitempty"`
	AUR     bool        `json:"aur,omitempty"`
}

type doctorReport struct {
	Distro          string        `json:"distro"`
	IsArch          bool          `json:"is_arch"`
	IsNixOS         bool          `json:"is_nixos,omitempty"`
	HasPacman       bool          `json:"-"`
	AURHelper       string        `json:"aur_helper,omitempty"`
	Checks          []doctorCheck `json:"checks"`
	Passed          int           `json:"passed"`
	Warnings        int           `json:"warnings"`
	Failed          int           `json:"failed"`
	MissingPacman   []string      `json:"missing_pacman,omitempty"`
	MissingAUR      []string      `json:"missing_aur,omitempty"`
	InstallCommands []string      `json:"install_commands,omitempty"`
}

type archDepResult struct {
	check   doctorCheck
	missing bool
	skipped bool
}

type archDep struct {
	pkg        string
	aliases    []string
	bin        string
	binAliases []string
	aur        bool
	required   bool
	purpose    string
	nixHint    string
}

var coreArchDeps = []archDep{
	{pkg: "quickshell", aliases: []string{"quickshell-git"}, bin: "qs", required: true, purpose: "QML shell framework"},
	{pkg: "hyprland", aliases: []string{"hyprland-git"}, bin: "hyprctl", required: true, purpose: "Wayland compositor", nixHint: "Enable programs.hyprland.enable = true; in your NixOS config"},
	{pkg: "matugen", aliases: []string{"matugen-bin", "matugen-git"}, bin: "matugen", required: true, purpose: "Material You color generation"},
	{pkg: "qt6-m3shapes-git", aliases: []string{"qt6-m3shapes"}, aur: true, required: true, purpose: "Material 3 Expressive shapes"},
	{pkg: "qt6-base", required: true, purpose: "Qt6 core libraries"},
	{pkg: "qt6-declarative", required: true, purpose: "Qt6 QML/Quick runtime"},
	{pkg: "qt6-multimedia", required: true, purpose: "Qt6 Multimedia (QtMultimedia QML module)"},
	{pkg: "qt6-svg", required: true, purpose: "Qt6 SVG support"},
	{pkg: "qt6-wayland", required: true, purpose: "Qt6 Wayland QPA plugin"},
	{pkg: "pipewire", bin: "pipewire", required: true, purpose: "Audio server", nixHint: "Enable services.pipewire.enable = true; in your NixOS config"},
	{pkg: "wireplumber", bin: "wireplumber", required: true, purpose: "PipeWire session manager", nixHint: "Enable services.pipewire.wireplumber.enable = true; in your NixOS config"},
	{pkg: "libpulse", required: true, purpose: "PulseAudio/PipeWire client library"},
	{pkg: "networkmanager", bin: "nmcli", required: true, purpose: "Network management", nixHint: "Enable networking.networkmanager.enable = true; in your NixOS config"},
	{pkg: "xdg-desktop-portal-hyprland", aliases: []string{"xdg-desktop-portal-hyprland-git"}, required: true, purpose: "Desktop portal for Hyprland"},
	{pkg: "xdg-desktop-portal-gtk", required: true, purpose: "GTK Settings & file-chooser portal"},
	{pkg: "gsettings-desktop-schemas", required: true, purpose: "GTK/GNOME GSettings schemas (apply-gtk.sh)"},
	{pkg: "xdg-utils", bin: "xdg-open", required: true, purpose: "XDG desktop helpers"},
	{pkg: "wl-clipboard", bin: "wl-paste", required: true, purpose: "Wayland clipboard utilities"},
	{pkg: "libnotify", bin: "notify-send", required: true, purpose: "Desktop notifications"},
	{pkg: "jq", bin: "jq", required: true, purpose: "JSON CLI utility"},
	{pkg: "git", bin: "git", required: true, purpose: "matus-dots sync (setup/update)"},
	{pkg: "fontconfig", bin: "fc-list", required: true, purpose: "font discovery and cache"},
	{pkg: "skwd-deck-bin", aliases: []string{"skwd-deck", "skwd-deck-git"}, bin: "skwd-walld", aur: true, required: true, purpose: "delegated wallpaper daemon"},
	{pkg: "skwd-paper-bin", aliases: []string{"skwd-paper", "skwd-paper-git"}, bin: "skwd-paper", binAliases: []string{"skwd-paper-v2"}, aur: true, required: true, purpose: "skwd wallpaper renderer"},
}

var featureArchDeps = []archDep{
	{pkg: "skwd-deck-steamworks-bin", aliases: []string{"skwd-deck-steamworks"}, bin: "skwd-steam", aur: true, purpose: "Wallpaper Engine integration"},
	{pkg: "cava", bin: "cava", purpose: "audio visualizer"},
	{pkg: "cliphist", bin: "cliphist", purpose: "clipboard history"},
	{pkg: "wl-clip-persist", bin: "wl-clip-persist", purpose: "Wayland clipboard persistence"},
	{pkg: "gpu-screen-recorder", aliases: []string{"gpu-screen-recorder-git"}, bin: "gpu-screen-recorder", purpose: "screen recording", nixHint: "Enable programs.gpu-screen-recorder.enable = true; in your NixOS config"},
	{pkg: "slurp", bin: "slurp", purpose: "fallback region selector"},
	{pkg: "swappy", bin: "swappy", purpose: "screenshot annotation"},
	{pkg: "hyprsunset", aliases: []string{"hyprsunset-git"}, bin: "hyprsunset", purpose: "night light"},
	{pkg: "brightnessctl", bin: "brightnessctl", purpose: "backlight control"},
	{pkg: "ddcutil", bin: "ddcutil", purpose: "external monitor DDC/CI brightness", nixHint: "Enable hardware.i2c.enable = true; and add your user to the 'i2c' group in your NixOS config"},
	{pkg: "bluez", purpose: "Bluetooth stack"},
	{pkg: "bluez-utils", bin: "bluetoothctl", purpose: "Bluetooth utilities", nixHint: "Enable hardware.bluetooth.enable = true; in your NixOS config"},
	{pkg: "cpupower", bin: "cpupower", purpose: "CPU power management"},
	{pkg: "polkit", bin: "pkexec", purpose: "privileged CPU governor switching", nixHint: "Enable security.polkit.enable = true; in your NixOS config"},
	{pkg: "pciutils", bin: "lspci", purpose: "GPU vendor/model detection"},
	{pkg: "ffmpeg", bin: "ffmpeg", purpose: "animated wallpaper poster extraction"},
	{pkg: "libqalculate", bin: "qalc", purpose: "launcher calculator"},
	{pkg: "trash-cli", bin: "trash-put", purpose: "trash management"},
	{pkg: "yad", bin: "yad", purpose: "file picker dialogs"},
	{pkg: "gnome-keyring", bin: "gnome-keyring-daemon", purpose: "secrets/keyring service", nixHint: "Enable services.gnome.gnome-keyring.enable = true; in your NixOS config"},
}

var themeArchDeps = []archDep{
	{pkg: "ttf-material-symbols-variable", aliases: []string{"ttf-material-symbols-variable-git"}, aur: true, required: true, purpose: "Material Symbols icon font"},
	{pkg: "ttf-jetbrains-mono-nerd", purpose: "monospace Nerd Font"},
	{pkg: "noto-fonts-emoji", purpose: "emoji font"},
	{pkg: "papirus-icon-theme", purpose: "Papirus icon theme"},
	{pkg: "bibata-cursor-theme-bin", aliases: []string{"bibata-cursor-theme"}, aur: true, purpose: "Bibata cursor theme"},
	{pkg: "yamis-icon-theme-git", aliases: []string{"yamis-icon-theme"}, aur: true, purpose: "YAMIS icon theme"},
}

func handleDoctor(args []string) {
	if code := executeDoctor(args); code != 0 {
		os.Exit(code)
	}
}

func executeDoctor(args []string) int {
	var jsonOut bool
	var noColor bool

	for _, a := range args {
		switch a {
		case "--json":
			jsonOut = true
		case "--no-color":
			noColor = true
		default:
			usageError("doctor", "unknown flag %q", a)
		}
	}

	useTUI := !jsonOut && !noColor && shouldUseColor(os.Stdout)
	var report doctorReport
	if useTUI {
		var scanned doctorReport
		tuiData, cancelled := dots.RunDoctorScanTUI(version, func() dots.DoctorReportData {
			scanned = runDoctor()
			return toDoctorReportData(scanned)
		})
		if cancelled {
			return 130
		}
		report = scanned
		fmt.Print(dots.RenderDoctorReportTUI(tuiData))
	} else {
		report = runDoctor()
		if jsonOut {
			enc := json.NewEncoder(os.Stdout)
			enc.SetIndent("", "  ")
			_ = enc.Encode(report)
		} else {
			printDoctorReport(report, false)
		}
	}

	if report.Failed > 0 {
		return 1
	}
	return 0
}

func toDoctorReportData(r doctorReport) dots.DoctorReportData {
	items := make([]dots.DoctorCheckItem, 0, len(r.Checks))
	for _, c := range r.Checks {
		items = append(items, dots.DoctorCheckItem{
			Section: c.Section,
			Name:    c.Name,
			Status:  string(c.Status),
			Detail:  c.Detail,
			Hint:    c.Hint,
		})
	}
	return dots.DoctorReportData{
		Version:         version,
		Distro:          r.Distro,
		Checks:          items,
		Passed:          r.Passed,
		Warnings:        r.Warnings,
		Failed:          r.Failed,
		InstallCommands: r.InstallCommands,
	}
}

func isTTY(f *os.File) bool {
	if f == nil {
		return false
	}
	fi, err := f.Stat()
	if err != nil {
		return false
	}
	return (fi.Mode() & os.ModeCharDevice) != 0
}

func shouldUseColor(f *os.File) bool {
	if os.Getenv("NO_COLOR") != "" || os.Getenv("TERM") == "dumb" {
		return false
	}
	return isTTY(f)
}

func parseOSRelease(data string) map[string]string {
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
		v = strings.Trim(v, `"'`)
		out[k] = v
	}
	return out
}

func isArchDistro(osRel map[string]string) bool {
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

func isNixOSDistro(osRel map[string]string) bool {
	return strings.ToLower(osRel["ID"]) == "nixos"
}

func checkNixOSDconf(section string, lookPath func(string) (string, error)) *doctorCheck {
	if _, err := lookPath("dconf"); err == nil {
		return nil
	}
	return &doctorCheck{
		Section: section,
		Name:    "dconf",
		Status:  statusWarn,
		Detail:  "dconf not found in PATH",
		Hint:    "Enable programs.dconf.enable = true; in your NixOS config for live GTK/gsettings updates",
	}
}

// parsePacmanQ parses `pacman -Q` output ("<name> <version>") into a map.
func parsePacmanQ(output string) map[string]string {
	pkgs := map[string]string{}
	for _, line := range strings.Split(output, "\n") {
		fields := strings.Fields(line)
		if len(fields) >= 2 {
			pkgs[fields[0]] = fields[1]
		}
	}
	return pkgs
}

// matchArchPackage checks whether dep.pkg or any of its aliases is installed.
func matchArchPackage(installed map[string]string, dep archDep) (pkgName, ver string, ok bool) {
	if v, found := installed[dep.pkg]; found {
		return dep.pkg, v, true
	}
	for _, alias := range dep.aliases {
		if v, found := installed[alias]; found {
			return alias, v, true
		}
	}
	return "", "", false
}

// parseFontFamilies parses `fc-list : family` output into a lowercased set of family names.
func parseFontFamilies(output string) map[string]bool {
	families := map[string]bool{}
	for _, line := range strings.Split(output, "\n") {
		for _, part := range strings.Split(line, ",") {
			name := strings.ToLower(strings.TrimSpace(part))
			if name != "" {
				families[name] = true
			}
		}
	}
	return families
}

func detectAURHelper() string {
	for _, helper := range []string{"paru", "yay"} {
		if _, err := exec.LookPath(helper); err == nil {
			return helper
		}
	}
	return ""
}

func isInGroup(groupName string) (bool, error) {
	u, err := user.Current()
	if err != nil {
		return false, err
	}
	gids, err := u.GroupIds()
	if err != nil {
		return false, err
	}
	for _, gid := range gids {
		if g, err := user.LookupGroupId(gid); err == nil && g.Name == groupName {
			return true, nil
		}
	}
	return false, nil
}

func formatInstallHints(missingPacman, missingAUR []string, aurHelper string) []string {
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

func qmlModuleSearchPaths(qmlImportPathEnv, home, qtpathsOut string) []string {
	var raw []string
	if qmlImportPathEnv != "" {
		raw = append(raw, strings.Split(qmlImportPathEnv, ":")...)
	}
	if home != "" {
		raw = append(raw, filepath.Join(home, ".local", "lib", "qt6", "qml"))
	}
	if p := strings.TrimSpace(qtpathsOut); p != "" {
		raw = append(raw, p)
	}
	raw = append(raw, "/usr/lib/qt6/qml", "/usr/lib64/qt6/qml")

	seen := make(map[string]bool, len(raw))
	out := make([]string, 0, len(raw))
	for _, p := range raw {
		p = strings.TrimSpace(p)
		if p == "" {
			continue
		}
		clean := filepath.Clean(p)
		if seen[clean] {
			continue
		}
		seen[clean] = true
		out = append(out, clean)
	}
	return out
}

func defaultQMLModuleSearchPaths() []string {
	home, _ := os.UserHomeDir()
	var qtpathsOut string
	if qtpaths, err := exec.LookPath("qtpaths6"); err == nil {
		if out, err := exec.Command(qtpaths, "--query", "QT_INSTALL_QML").Output(); err == nil {
			qtpathsOut = string(out)
		}
	}
	return qmlModuleSearchPaths(os.Getenv("QML_IMPORT_PATH"), home, qtpathsOut)
}

func findQMLModule(module string, searchPaths []string) (string, bool) {
	for _, dir := range searchPaths {
		qmldir := filepath.Join(dir, module, "qmldir")
		if info, err := os.Stat(qmldir); err == nil && !info.IsDir() {
			return qmldir, true
		}
	}
	return "", false
}

func lookPathArchDepBin(dep archDep) (string, bool) {
	if dep.bin != "" {
		if path, err := exec.LookPath(dep.bin); err == nil {
			return path, true
		}
	}
	for _, alt := range dep.binAliases {
		if path, err := exec.LookPath(alt); err == nil {
			return path, true
		}
	}
	return "", false
}

func checkArchDep(section string, dep archDep, installed map[string]string, hasPacman, isNixOS bool, qmlPaths []string) archDepResult {
	if hasPacman {
		if matched, ver, ok := matchArchPackage(installed, dep); ok {
			detail := ver
			if matched != dep.pkg {
				detail = fmt.Sprintf("%s (%s)", ver, matched)
			}
			if dep.bin != "" || len(dep.binAliases) > 0 {
				if _, ok := lookPathArchDepBin(dep); !ok {
					return archDepResult{
						check: doctorCheck{
							Section: section,
							Name:    dep.pkg,
							Status:  statusWarn,
							Detail:  fmt.Sprintf("%s installed, but %q not in PATH", detail, dep.bin),
							Pkg:     dep.pkg,
							AUR:     dep.aur,
						},
					}
				}
			}
			return archDepResult{
				check: doctorCheck{
					Section: section,
					Name:    dep.pkg,
					Status:  statusOK,
					Detail:  detail,
					Pkg:     dep.pkg,
					AUR:     dep.aur,
				},
			}
		}
	}

	if dep.pkg == "qt6-m3shapes-git" {
		if qmldir, ok := findQMLModule("M3Shapes", qmlPaths); ok {
			detail := qmldir
			if hasPacman {
				detail = fmt.Sprintf("%s (manual QML module)", qmldir)
			}
			return archDepResult{
				check: doctorCheck{
					Section: section,
					Name:    dep.pkg,
					Status:  statusOK,
					Detail:  detail,
					Pkg:     dep.pkg,
					AUR:     dep.aur,
				},
			}
		}
		if !hasPacman {
			hint := "Build and install from source with 'make install-m3shapes'"
			if isNixOS {
				hint = "Use the matus-shell flake package or 'nix develop' so QML_IMPORT_PATH includes m3shapes"
			}
			return archDepResult{
				check: doctorCheck{
					Section: section,
					Name:    dep.pkg,
					Status:  missingStatus(dep.required),
					Detail:  "missing (Material 3 Expressive shapes)",
					Hint:    hint,
					Pkg:     dep.pkg,
					AUR:     dep.aur,
				},
				missing: true,
			}
		}
	}

	if !hasPacman {
		if dep.bin == "" && len(dep.binAliases) == 0 {
			// Arch-only library/meta package without a binary check; skip cleanly on non-Arch.
			return archDepResult{skipped: true}
		}
		if path, ok := lookPathArchDepBin(dep); ok {
			return archDepResult{
				check: doctorCheck{
					Section: section,
					Name:    dep.pkg,
					Status:  statusOK,
					Detail:  path,
					Pkg:     dep.pkg,
					AUR:     dep.aur,
				},
			}
		}
	}

	detail := "missing"
	if dep.purpose != "" {
		detail = "missing (" + dep.purpose + ")"
	}
	if hasPacman && dep.aur {
		detail += " [AUR]"
	}
	var hint string
	if isNixOS && dep.nixHint != "" {
		hint = dep.nixHint
	}
	return archDepResult{
		check: doctorCheck{
			Section: section,
			Name:    dep.pkg,
			Status:  missingStatus(dep.required),
			Detail:  detail,
			Hint:    hint,
			Pkg:     dep.pkg,
			AUR:     dep.aur,
		},
		missing: true,
	}
}

func missingStatus(required bool) checkStatus {
	if required {
		return statusFail
	}
	return statusWarn
}

func runDoctor() doctorReport {
	report := doctorReport{}

	// 1. System & Environment
	hasPacman := checkEnvironment(&report)

	// Single pacman -Q query for all Arch package checks
	installedPkgs := map[string]string{}
	if hasPacman {
		if out, err := exec.Command("pacman", "-Q").Output(); err == nil {
			installedPkgs = parsePacmanQ(string(out))
		}
	}

	qmlPaths := defaultQMLModuleSearchPaths()
	missingPacmanSet := map[string]bool{}
	missingAURSet := map[string]bool{}
	recordDep := func(section string, deps []archDep) {
		for _, dep := range deps {
			res := checkArchDep(section, dep, installedPkgs, hasPacman, report.IsNixOS, qmlPaths)
			if res.skipped {
				continue
			}
			report.Checks = append(report.Checks, res.check)
			if res.missing && hasPacman {
				if dep.aur {
					missingAURSet[dep.pkg] = true
				} else {
					missingPacmanSet[dep.pkg] = true
				}
			}
		}
	}

	// 2. Core Packages
	recordDep("Core Packages", coreArchDeps)

	// 3. Feature Packages
	recordDep("Feature Packages", featureArchDeps)

	// 4. Fonts & Themes
	const secFonts = "Fonts & Themes"
	report.Checks = append(report.Checks, checkFonts(secFonts, report.IsNixOS)...)
	recordDep(secFonts, themeArchDeps)

	// 5. Shell & Runtime
	report.Checks = append(report.Checks, checkRuntime("Shell & Runtime")...)

	// 6. Dotfiles (installed components' optional_deps)
	dotfileChecks, dotfileMissingPkgs, dotfileMissingCompIDs := checkInstalledDotfiles("Dotfiles", installedPkgs, hasPacman)
	report.Checks = append(report.Checks, dotfileChecks...)

	// Tally counts & collect install commands
	for _, c := range report.Checks {
		switch c.Status {
		case statusOK:
			report.Passed++
		case statusWarn:
			report.Warnings++
		case statusFail:
			report.Failed++
		}
	}
	if hasPacman {
		for _, pkg := range dotfileMissingPkgs {
			if !missingPacmanSet[pkg] && !missingAURSet[pkg] {
				missingAURSet[pkg] = true
			}
		}
	}
	for pkg := range missingPacmanSet {
		report.MissingPacman = append(report.MissingPacman, pkg)
	}
	for pkg := range missingAURSet {
		report.MissingAUR = append(report.MissingAUR, pkg)
	}
	sort.Strings(report.MissingPacman)
	sort.Strings(report.MissingAUR)
	report.InstallCommands = formatInstallHints(report.MissingPacman, report.MissingAUR, report.AURHelper)
	if report.IsNixOS && len(dotfileMissingCompIDs) > 0 {
		report.InstallCommands = append(report.InstallCommands, formatNixOSComponentsSnippet(dotfileMissingCompIDs))
	}

	return report
}

func checkInstalledDotfiles(section string, installedPkgs map[string]string, hasPacman bool) ([]doctorCheck, []string, []string) {
	state := dots.LoadState()
	if len(state.InstalledIDs) == 0 {
		return nil, nil, nil
	}
	dotsDir, _, err := dots.ResolveDotsDir("", false)
	if err != nil {
		return nil, nil, nil
	}
	manifest, err := dots.LoadManifest(dotsDir)
	if err != nil {
		return nil, nil, nil
	}
	return checkDotfileDepsWithMap(section, state.InstalledIDs, manifest, installedPkgs, hasPacman)
}

func matchDotfileDep(pkg string, installedPkgs map[string]string, hasPacman bool) (ver string, ok bool) {
	if hasPacman {
		if v, found := installedPkgs[pkg]; found {
			return v, true
		}
		base := strings.TrimSuffix(strings.TrimSuffix(pkg, "-bin"), "-git")
		for _, variant := range []string{base, base + "-bin", base + "-git"} {
			if variant != pkg {
				if v, found := installedPkgs[variant]; found {
					return v + " (" + variant + ")", true
				}
			}
		}
	}
	if path, err := exec.LookPath(pkg); err == nil {
		return path, true
	}
	if dots.ProbeNonBinaryOptionalDep(pkg) {
		return "installed", true
	}
	return "", false
}

func checkDotfileDepsWithMap(section string, installedIDs []string, m *dots.Manifest, installedPkgs map[string]string, hasPacman bool) (checks []doctorCheck, missingPkgs []string, missingCompIDs []string) {
	if len(installedIDs) == 0 || m == nil {
		return nil, nil, nil
	}
	byID := make(map[string]dots.Component, len(m.Components))
	for _, c := range m.Components {
		byID[c.ID] = c
	}

	type depGroup struct {
		pkg       string
		compIDs   []string
		compNames []string
		seenComp  map[string]bool
	}
	var order []string
	groups := make(map[string]*depGroup)
	for _, id := range installedIDs {
		comp, ok := byID[id]
		if !ok || len(comp.OptionalDeps) == 0 {
			continue
		}
		compName := comp.Name
		if compName == "" {
			compName = comp.ID
		}
		for _, pkg := range comp.OptionalDeps {
			g, exists := groups[pkg]
			if !exists {
				g = &depGroup{pkg: pkg, seenComp: make(map[string]bool)}
				groups[pkg] = g
				order = append(order, pkg)
			}
			if !g.seenComp[comp.ID] {
				g.seenComp[comp.ID] = true
				g.compIDs = append(g.compIDs, comp.ID)
				g.compNames = append(g.compNames, compName)
			}
		}
	}

	missingCompSeen := make(map[string]bool)
	for _, pkg := range order {
		g := groups[pkg]
		neededBy := strings.Join(g.compNames, ", ")
		ver, installed := matchDotfileDep(pkg, installedPkgs, hasPacman)
		if installed {
			detail := fmt.Sprintf("needed by %s", neededBy)
			if ver != "" {
				detail = fmt.Sprintf("%s (needed by %s)", ver, neededBy)
			}
			checks = append(checks, doctorCheck{
				Section: section,
				Name:    pkg,
				Status:  statusOK,
				Detail:  detail,
				Pkg:     pkg,
			})
		} else {
			checks = append(checks, doctorCheck{
				Section: section,
				Name:    pkg,
				Status:  statusWarn,
				Detail:  fmt.Sprintf("missing (needed by %s)", neededBy),
				Pkg:     pkg,
			})
			missingPkgs = append(missingPkgs, pkg)
			for _, compID := range g.compIDs {
				if !missingCompSeen[compID] {
					missingCompSeen[compID] = true
					missingCompIDs = append(missingCompIDs, compID)
				}
			}
		}
	}
	return checks, missingPkgs, missingCompIDs
}

func checkEnvironment(report *doctorReport) bool {
	const secEnv = "System & Environment"
	var osRel map[string]string
	if data, err := os.ReadFile("/etc/os-release"); err == nil {
		osRel = parseOSRelease(string(data))
		report.Distro = osRel["PRETTY_NAME"]
		if report.Distro == "" {
			report.Distro = osRel["ID"]
		}
		report.IsArch = isArchDistro(osRel)
		report.IsNixOS = isNixOSDistro(osRel)
	}

	_, pacmanErr := exec.LookPath("pacman")
	hasPacman := pacmanErr == nil
	report.HasPacman = hasPacman

	if report.IsArch && hasPacman {
		report.Checks = append(report.Checks, doctorCheck{
			Section: secEnv,
			Name:    "distro",
			Status:  statusOK,
			Detail:  report.Distro,
		})
	} else if hasPacman {
		report.Checks = append(report.Checks, doctorCheck{
			Section: secEnv,
			Name:    "distro",
			Status:  statusWarn,
			Detail:  fmt.Sprintf("%s (pacman found; Arch-targeted checks active)", report.Distro),
		})
	} else {
		distroName := report.Distro
		detailFmt := "%s (non-Arch / manual install mode — pacman not found)"
		if report.IsNixOS {
			if distroName == "" {
				distroName = "NixOS"
			}
			detailFmt = "%s (NixOS — checking PATH, QML modules, fonts, and shaders)"
		} else if distroName == "" {
			distroName = "unknown"
		}
		report.Checks = append(report.Checks, doctorCheck{
			Section: secEnv,
			Name:    "distro",
			Status:  statusOK,
			Detail:  fmt.Sprintf(detailFmt, distroName),
		})
		if report.IsNixOS {
			if c := checkNixOSDconf(secEnv, exec.LookPath); c != nil {
				report.Checks = append(report.Checks, *c)
			}
		}
	}

	if hasPacman {
		report.AURHelper = detectAURHelper()
		if report.AURHelper != "" {
			report.Checks = append(report.Checks, doctorCheck{
				Section: secEnv,
				Name:    "aur-helper",
				Status:  statusOK,
				Detail:  report.AURHelper,
			})
		} else {
			report.Checks = append(report.Checks, doctorCheck{
				Section: secEnv,
				Name:    "aur-helper",
				Status:  statusWarn,
				Detail:  "neither paru nor yay found in PATH",
				Hint:    "Install paru or yay to manage AUR packages",
			})
		}
	}

	if wd := os.Getenv("WAYLAND_DISPLAY"); wd != "" {
		report.Checks = append(report.Checks, doctorCheck{
			Section: secEnv,
			Name:    "wayland",
			Status:  statusOK,
			Detail:  wd,
		})
	} else {
		report.Checks = append(report.Checks, doctorCheck{
			Section: secEnv,
			Name:    "wayland",
			Status:  statusWarn,
			Detail:  "WAYLAND_DISPLAY is not set",
		})
	}

	if his := os.Getenv("HYPRLAND_INSTANCE_SIGNATURE"); his != "" {
		report.Checks = append(report.Checks, doctorCheck{
			Section: secEnv,
			Name:    "hyprland-session",
			Status:  statusOK,
			Detail:  "active",
		})
	} else {
		report.Checks = append(report.Checks, doctorCheck{
			Section: secEnv,
			Name:    "hyprland-session",
			Status:  statusWarn,
			Detail:  "HYPRLAND_INSTANCE_SIGNATURE is not set",
		})
	}

	if rd := os.Getenv("XDG_RUNTIME_DIR"); rd != "" {
		if info, err := os.Stat(rd); err == nil && info.IsDir() {
			report.Checks = append(report.Checks, doctorCheck{
				Section: secEnv,
				Name:    "xdg-runtime-dir",
				Status:  statusOK,
				Detail:  rd,
			})
		} else {
			report.Checks = append(report.Checks, doctorCheck{
				Section: secEnv,
				Name:    "xdg-runtime-dir",
				Status:  statusFail,
				Detail:  fmt.Sprintf("%s does not exist", rd),
			})
		}
	} else {
		report.Checks = append(report.Checks, doctorCheck{
			Section: secEnv,
			Name:    "xdg-runtime-dir",
			Status:  statusWarn,
			Detail:  "XDG_RUNTIME_DIR not set (falling back to /tmp)",
		})
	}

	if inInput, err := isInGroup("input"); err == nil {
		if inInput {
			report.Checks = append(report.Checks, doctorCheck{
				Section: secEnv,
				Name:    "input-group",
				Status:  statusOK,
				Detail:  "user is in 'input' group",
			})
		} else {
			hint := "Run: sudo usermod -aG input $USER (then re-login)"
			if report.IsNixOS {
				hint = `Add your user to 'input' group in NixOS config: users.users.<name>.extraGroups = [ "input" ];`
			}
			report.Checks = append(report.Checks, doctorCheck{
				Section: secEnv,
				Name:    "input-group",
				Status:  statusWarn,
				Detail:  "user is not in 'input' group (needed for hardware Caps/Num lock LED events)",
				Hint:    hint,
			})
		}
	}

	return hasPacman
}

func checkFonts(section string, isNixOS bool) []doctorCheck {
	fontFamilies := map[string]bool{}
	hasFcList := false
	if _, err := exec.LookPath("fc-list"); err == nil {
		hasFcList = true
		if out, err := exec.Command("fc-list", ":", "family").Output(); err == nil {
			fontFamilies = parseFontFamilies(string(out))
		}
	}

	const nixFontHint = "Enable programs.matus-shell.fonts.enable = true; in your NixOS / Home Manager config"

	var checks []doctorCheck
	checkFont := func(family string, required bool, hint string) {
		if isNixOS {
			hint = nixFontHint
		}
		if !hasFcList {
			checks = append(checks, doctorCheck{
				Section: section,
				Name:    family,
				Status:  missingStatus(required),
				Detail:  "fc-list not found (install fontconfig to verify)",
				Hint:    hint,
			})
			return
		}
		if fontFamilies[strings.ToLower(family)] {
			checks = append(checks, doctorCheck{
				Section: section,
				Name:    family,
				Status:  statusOK,
				Detail:  "font installed",
			})
			return
		}
		checks = append(checks, doctorCheck{
			Section: section,
			Name:    family,
			Status:  missingStatus(required),
			Detail:  "font not found in fontconfig",
			Hint:    hint,
		})
	}

	checkFont("Google Sans Flex", true, "Install matus-shell-git (bundles font in /usr/share/fonts/matus/) or copy quickshell/assets/fonts/GoogleSansFlex.ttf to ~/.local/share/fonts/ and run fc-cache -f")
	checkFont("Material Symbols Rounded", true, "Install ttf-material-symbols-variable (AUR) or pkgs.material-symbols (Nix) and run fc-cache -f")
	checkFont("JetBrainsMono Nerd Font", false, "Install ttf-jetbrains-mono-nerd (Arch) or pkgs.nerd-fonts.jetbrains-mono (Nix) and run fc-cache -f")
	checkFont("Noto Color Emoji", false, "Install noto-fonts-emoji (Arch) or pkgs.noto-fonts-color-emoji (Nix) and run fc-cache -f")
	checkFont("Titan One", false, "Optional clock font — copy quickshell/assets/fonts/TitanOne-Regular.ttf to ~/.local/share/fonts/ and run fc-cache -f")
	checkFont("Lucid Poster", false, "Optional clock font — copy quickshell/assets/fonts/LucidPoster.ttf to ~/.local/share/fonts/ and run fc-cache -f")
	return checks
}

func checkRuntime(section string) []doctorCheck {
	var checks []doctorCheck
	mgr := supervisor.NewManager()
	target := mgr.QSTargetArgs()
	var shellDir string
	shellPath := resolveShellQMLPath(target)
	if shellPath != "" {
		shellDir = filepath.Dir(shellPath)
		checks = append(checks, doctorCheck{
			Section: section,
			Name:    "shell.qml",
			Status:  statusOK,
			Detail:  shellPath,
		})
	} else if len(target) == 2 && target[0] == "-p" {
		checks = append(checks, doctorCheck{
			Section: section,
			Name:    "shell.qml",
			Status:  statusFail,
			Detail:  fmt.Sprintf("not found at %s", target[1]),
		})
	} else {
		checks = append(checks, doctorCheck{
			Section: section,
			Name:    "shell.qml",
			Status:  statusWarn,
			Detail:  fmt.Sprintf("fallback target %s (no local shell.qml found)", strings.Join(target, " ")),
		})
	}

	if shellDir != "" {
		checks = append(checks, checkCompiledShaders(section, shellDir))
	}

	if st := mgr.Status(); st.Running {
		sockPath := st.SocketPath
		conn, err := net.DialTimeout("unix", sockPath, 1*time.Second)
		if err == nil {
			_ = conn.Close()
			checks = append(checks, doctorCheck{
				Section: section,
				Name:    "matus-daemon",
				Status:  statusOK,
				Detail:  fmt.Sprintf("running (PID %d, socket %s)", st.PID, sockPath),
			})
		} else {
			checks = append(checks, doctorCheck{
				Section: section,
				Name:    "matus-daemon",
				Status:  statusWarn,
				Detail:  fmt.Sprintf("PID %d alive, but socket %s unreachable", st.PID, sockPath),
				Hint:    "Run 'matus restart' to recover the daemon",
			})
		}
	} else {
		checks = append(checks, doctorCheck{
			Section: section,
			Name:    "matus-daemon",
			Status:  statusWarn,
			Detail:  "not running",
			Hint:    "Start with 'matus run -d'",
		})
	}

	return checks
}

func resolveShellQMLPath(target []string) string {
	if envDir := strings.TrimSpace(os.Getenv("MATUS_SHELL_DIR")); envDir != "" {
		shellPath := envDir
		if !strings.HasSuffix(shellPath, ".qml") {
			shellPath = filepath.Join(shellPath, "shell.qml")
		}
		if _, err := os.Stat(shellPath); err == nil {
			return shellPath
		}
	}
	if len(target) != 2 {
		return ""
	}
	if target[0] == "-p" {
		if _, err := os.Stat(target[1]); err == nil {
			return target[1]
		}
		return ""
	}
	if target[0] == "-c" {
		if cfgDir, err := os.UserConfigDir(); err == nil {
			p := filepath.Join(cfgDir, "quickshell", target[1], "shell.qml")
			if _, err := os.Stat(p); err == nil {
				return p
			}
		}
		p := filepath.Join("/etc/xdg/quickshell", target[1], "shell.qml")
		if _, err := os.Stat(p); err == nil {
			return p
		}
	}
	return ""
}

func checkCompiledShaders(section, shellDir string) doctorCheck {
	fragDir := filepath.Join(shellDir, "Shaders", "frag")
	qsbDir := filepath.Join(shellDir, "Shaders", "qsb")

	entries, err := os.ReadDir(fragDir)
	if err != nil {
		return doctorCheck{
			Section: section,
			Name:    "shaders",
			Status:  statusWarn,
			Detail:  fmt.Sprintf("shader source dir not readable (%s)", fragDir),
		}
	}

	total := 0
	var missing []string
	for _, e := range entries {
		if e.IsDir() || !strings.HasSuffix(e.Name(), ".frag") {
			continue
		}
		total++
		qsbPath := filepath.Join(qsbDir, e.Name()+".qsb")
		if _, err := os.Stat(qsbPath); err != nil {
			missing = append(missing, e.Name())
		}
	}

	if len(missing) == 0 {
		return doctorCheck{
			Section: section,
			Name:    "shaders",
			Status:  statusOK,
			Detail:  fmt.Sprintf("%d/%d compiled", total, total),
		}
	}

	sort.Strings(missing)
	return doctorCheck{
		Section: section,
		Name:    "shaders",
		Status:  statusFail,
		Detail:  fmt.Sprintf("missing %d/%d compiled .frag.qsb (%s)", len(missing), total, strings.Join(missing, ", ")),
		Hint:    "Run 'make build' or './scripts/internal/compile-shaders.sh'",
	}
}

func formatDoctorDistroLabel(report doctorReport) string {
	if report.IsArch && report.HasPacman {
		return "Arch Linux"
	}
	if report.Distro != "" {
		return report.Distro
	}
	if report.IsNixOS {
		return "NixOS"
	}
	return "non-Arch"
}

func printDoctorReport(report doctorReport, useColor bool) {
	const (
		ansiReset  = "\033[0m"
		ansiBold   = "\033[1m"
		ansiDim    = "\033[2m"
		ansiRed    = "\033[31m"
		ansiGreen  = "\033[32m"
		ansiYellow = "\033[33m"
		ansiCyan   = "\033[36m"
	)
	paint := func(code, s string) string {
		if !useColor {
			return s
		}
		return code + s + ansiReset
	}

	distroLabel := formatDoctorDistroLabel(report)
	fmt.Printf("%s\n", paint(ansiBold, fmt.Sprintf("matus doctor (v%s — %s)", version, distroLabel)))

	currentSection := ""
	for _, c := range report.Checks {
		if c.Section != currentSection {
			currentSection = c.Section
			fmt.Printf("\n%s\n", paint(ansiBold+ansiCyan, currentSection))
		}
		var badge string
		switch c.Status {
		case statusOK:
			badge = paint(ansiGreen, "[ OK ]")
		case statusWarn:
			badge = paint(ansiYellow, "[WARN]")
		case statusFail:
			badge = paint(ansiRed, "[FAIL]")
		}
		if c.Detail != "" {
			fmt.Printf("  %s %-30s %s\n", badge, c.Name, c.Detail)
		} else {
			fmt.Printf("  %s %s\n", badge, c.Name)
		}
		if c.Hint != "" {
			fmt.Printf("         %s\n", paint(ansiDim, "-> "+c.Hint))
		}
	}

	fmt.Printf("\n%s %s, %s, %s\n",
		paint(ansiBold, "Summary:"),
		paint(ansiGreen, fmt.Sprintf("%d ok", report.Passed)),
		paint(ansiYellow, fmt.Sprintf("%d warn", report.Warnings)),
		paint(ansiRed, fmt.Sprintf("%d fail", report.Failed)),
	)

	if len(report.InstallCommands) > 0 {
		fmt.Printf("\n%s\n", paint(ansiBold, "To install missing packages:"))
		for _, cmd := range report.InstallCommands {
			fmt.Printf("  %s\n", cmd)
		}
	}
}

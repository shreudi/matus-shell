package dots

import (
	"encoding/json"
	"fmt"
	"io"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strings"
	"time"
)

// ApplyOptions configures how dotfile components are installed.
type ApplyOptions struct {
	DryRun     bool
	BackupRoot string
}

// ApplyResult summarizes the outcome of installing one component.
type ApplyResult struct {
	ComponentID     string
	Copied          []string
	BackedUp        []string
	Skipped         []string
	Hints           []string
	NeedsHyprReload bool
	Err             error
}

// State tracks the last applied dots commit and installed component IDs.
type State struct {
	LastRev      string   `json:"last_rev"`
	InstalledIDs []string `json:"installed_ids"`
	UpdatedAt    string   `json:"updated_at"`
}

// StatePath returns ~/.local/share/matus/dots-state.json.
func StatePath() string {
	return filepath.Join(filepath.Dir(UserDotsDir()), "dots-state.json")
}

// LoadState loads the persisted dots state, returning an empty State if absent.
func LoadState() State {
	data, err := os.ReadFile(StatePath())
	if err != nil {
		return State{}
	}
	var st State
	_ = json.Unmarshal(data, &st)
	return st
}

// MergeStateIDs merges added component IDs into existing, deduplicating while
// preserving first-seen order and ignoring empty IDs.
func MergeStateIDs(existing, added []string) []string {
	seen := make(map[string]bool, len(existing)+len(added))
	out := make([]string, 0, len(existing)+len(added))
	for _, id := range existing {
		if id == "" || seen[id] {
			continue
		}
		seen[id] = true
		out = append(out, id)
	}
	for _, id := range added {
		if id == "" || seen[id] {
			continue
		}
		seen[id] = true
		out = append(out, id)
	}
	return out
}

// SaveState persists the dots state to disk.
func SaveState(st State) error {
	path := StatePath()
	if err := os.MkdirAll(filepath.Dir(path), 0755); err != nil {
		return err
	}
	st.UpdatedAt = time.Now().Format(time.RFC3339)
	data, err := json.MarshalIndent(st, "", "  ")
	if err != nil {
		return err
	}
	return os.WriteFile(path, data, 0644)
}

// DefaultBackupRoot returns ~/.config/matushell/backups/config.bak-<timestamp>.
func DefaultBackupRoot() string {
	home, _ := os.UserHomeDir()
	ts := time.Now().Format("20060102-150405")
	return filepath.Join(home, ".config", "matushell", "backups", "config.bak-"+ts)
}

// ApplyComponent installs a single manifest component into $HOME with backups.
func ApplyComponent(dotsDir string, comp Component, opts ApplyOptions) ApplyResult {
	res := ApplyResult{ComponentID: comp.ID}
	if opts.BackupRoot == "" {
		opts.BackupRoot = DefaultBackupRoot()
	}

	src := filepath.Join(dotsDir, comp.Source)
	dst := ExpandHome(comp.Target)
	if err := applyEntry(src, dst, comp.OnlyIfMissing, comp.PreserveFiles, opts, &res); err != nil {
		res.Err = err
		return res
	}

	for _, extra := range comp.ExtraCopies {
		eSrc := filepath.Join(dotsDir, extra.Source)
		eDst := ExpandHome(extra.Target)
		if err := applyEntry(eSrc, eDst, extra.OnlyIfMissing, nil, opts, &res); err != nil {
			res.Err = err
			return res
		}
	}

	if comp.ID == "hypr" || strings.HasSuffix(filepath.Clean(dst), string(filepath.Separator)+".config"+string(filepath.Separator)+"hypr") {
		res.NeedsHyprReload = true
	}

	if comp.PostCmd != "" && !opts.DryRun {
		remaining, deferred := splitDeferredHyprReload(comp.PostCmd)
		if deferred {
			res.NeedsHyprReload = true
		}
		if remaining != "" {
			cmd := exec.Command("sh", "-c", remaining)
			if out, err := cmd.CombinedOutput(); err != nil {
				res.Hints = append(res.Hints, fmt.Sprintf("post_cmd %q failed: %s", remaining, strings.TrimSpace(string(out))))
			}
		}
	}
	if comp.PostHint != "" {
		res.Hints = append(res.Hints, comp.PostHint)
	}
	return res
}

// splitDeferredHyprReload removes `hyprctl reload` segments from a shell
// command string so setup never triggers a compositor reload mid-install
// (which can trip Hyprland emergency mode before all configs are in place).
func splitDeferredHyprReload(postCmd string) (remaining string, deferred bool) {
	parts := strings.Split(postCmd, "&&")
	kept := make([]string, 0, len(parts))
	for _, raw := range parts {
		part := strings.TrimSpace(raw)
		if part == "" {
			continue
		}
		// Split on ';' before matching so sibling commands in the same
		// segment (e.g. "fc-cache -f; hyprctl reload") are never dropped.
		subParts := strings.Split(part, ";")
		subKept := make([]string, 0, len(subParts))
		for _, sp := range subParts {
			spTrim := strings.TrimSpace(sp)
			if spTrim == "" {
				continue
			}
			if isHyprReloadSegment(spTrim) {
				deferred = true
				continue
			}
			subKept = append(subKept, spTrim)
		}
		if len(subKept) > 0 {
			kept = append(kept, strings.Join(subKept, "; "))
		}
	}
	return strings.Join(kept, " && "), deferred
}

func isHyprReloadSegment(segment string) bool {
	fields := strings.Fields(strings.ToLower(segment))
	for i := 0; i < len(fields)-1; i++ {
		bin := filepath.Base(fields[i])
		if bin == "hyprctl" && fields[i+1] == "reload" {
			return true
		}
	}
	return false
}

// ReloadHyprland runs `hyprctl reload` once when inside an active Hyprland
// session. Call only after full setup completes so partial writes never trip
// emergency mode.
func ReloadHyprland() error {
	if os.Getenv("HYPRLAND_INSTANCE_SIGNATURE") == "" {
		return nil
	}
	hyprctl, err := exec.LookPath("hyprctl")
	if err != nil {
		return nil
	}
	cmd := exec.Command(hyprctl, "reload")
	if out, err := cmd.CombinedOutput(); err != nil {
		return fmt.Errorf("hyprctl reload failed: %s (%w)", strings.TrimSpace(string(out)), err)
	}
	return nil
}

func applyEntry(src, dst string, onlyIfMissing bool, preserveFiles []string, opts ApplyOptions, res *ApplyResult) error {
	srcInfo, err := os.Stat(src)
	if err != nil {
		return fmt.Errorf("source %s: %w", src, err)
	}

	_, dstErr := os.Lstat(dst)
	dstExists := dstErr == nil

	if onlyIfMissing && dstExists {
		res.Skipped = append(res.Skipped, dst+" (exists)")
		return nil
	}

	if opts.DryRun {
		if dstExists {
			res.BackedUp = append(res.BackedUp, backupPathFor(opts.BackupRoot, dst))
		}
		res.Copied = append(res.Copied, dst)
		return nil
	}

	// Preserve requested files/directories (e.g. fish_variables, conf.d) before moving existing target.
	var preserved []string
	var preserveTmp string
	if dstExists && srcInfo.IsDir() && len(preserveFiles) > 0 {
		for _, rel := range preserveFiles {
			p := filepath.Join(dst, rel)
			if _, err := os.Lstat(p); err != nil {
				continue
			}
			if preserveTmp == "" {
				tmpDir, err := os.MkdirTemp("", "matus-dots-preserve-*")
				if err != nil {
					return fmt.Errorf("create preserve temp dir: %w", err)
				}
				preserveTmp = tmpDir
				defer func() { _ = os.RemoveAll(preserveTmp) }()
			}
			if err := copyPath(p, filepath.Join(preserveTmp, rel)); err != nil {
				return fmt.Errorf("preserve %s: %w", p, err)
			}
			preserved = append(preserved, rel)
		}
	}

	// Back up existing target.
	if dstExists {
		backupDst := backupPathFor(opts.BackupRoot, dst)
		if err := os.MkdirAll(filepath.Dir(backupDst), 0755); err != nil {
			return err
		}
		if err := copyPath(dst, backupDst); err != nil {
			return fmt.Errorf("backup %s: %w", dst, err)
		}
		if err := os.RemoveAll(dst); err != nil {
			return fmt.Errorf("remove existing %s: %w", dst, err)
		}
		res.BackedUp = append(res.BackedUp, backupDst)
	}

	if err := copyPath(src, dst); err != nil {
		return fmt.Errorf("copy %s -> %s: %w", src, dst, err)
	}

	for _, rel := range preserved {
		p := filepath.Join(dst, rel)
		_ = os.RemoveAll(p)
		if err := copyPath(filepath.Join(preserveTmp, rel), p); err != nil {
			return fmt.Errorf("restore preserved %s: %w", p, err)
		}
	}

	res.Copied = append(res.Copied, dst)
	return nil
}

func backupPathFor(backupRoot, dst string) string {
	cleanDst := filepath.Clean(dst)
	if home, err := os.UserHomeDir(); err == nil && home != "" {
		configDir := filepath.Join(home, ".config")
		if rel, err := filepath.Rel(configDir, cleanDst); err == nil && rel != "." && !strings.HasPrefix(rel, "..") {
			return filepath.Join(backupRoot, rel)
		}
		if rel, err := filepath.Rel(home, cleanDst); err == nil && rel != "." && !strings.HasPrefix(rel, "..") {
			return filepath.Join(backupRoot, rel)
		}
	}
	trimmed := strings.TrimPrefix(cleanDst, string(filepath.Separator))
	if trimmed == "" || trimmed == "." {
		return filepath.Join(backupRoot, filepath.Base(cleanDst))
	}
	return filepath.Join(backupRoot, trimmed)
}

func copyPath(src, dst string) error {
	info, err := os.Lstat(src)
	if err != nil {
		return err
	}
	if info.Mode()&os.ModeSymlink != 0 {
		return copySymlink(src, dst)
	}
	if !info.IsDir() {
		return copyFile(src, dst, info.Mode())
	}
	return filepath.WalkDir(src, func(path string, d fs.DirEntry, walkErr error) error {
		if walkErr != nil {
			return walkErr
		}
		rel, err := filepath.Rel(src, path)
		if err != nil {
			return err
		}
		target := filepath.Join(dst, rel)
		if d.Type()&os.ModeSymlink != 0 {
			return copySymlink(path, target)
		}
		if d.IsDir() {
			return os.MkdirAll(target, 0755)
		}
		fi, err := d.Info()
		if err != nil {
			return err
		}
		return copyFile(path, target, fi.Mode())
	})
}

func copySymlink(src, dst string) error {
	linkTarget, err := os.Readlink(src)
	if err != nil {
		return err
	}
	if err := os.MkdirAll(filepath.Dir(dst), 0755); err != nil {
		return err
	}
	_ = os.Remove(dst)
	return os.Symlink(linkTarget, dst)
}

func copyFile(src, dst string, mode fs.FileMode) error {
	if err := os.MkdirAll(filepath.Dir(dst), 0755); err != nil {
		return err
	}
	in, err := os.Open(src)
	if err != nil {
		return err
	}
	defer func() { _ = in.Close() }()

	out, err := os.OpenFile(dst, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, mode.Perm())
	if err != nil {
		return err
	}
	defer func() { _ = out.Close() }()

	_, err = io.Copy(out, in)
	return err
}

func moveTapeToBackup(tapeDir, backupDst string) (string, error) {
	if _, err := os.Lstat(tapeDir); err != nil {
		if os.IsNotExist(err) {
			return "", nil
		}
		return "", fmt.Errorf("stat existing tape %s: %w", tapeDir, err)
	}
	if err := os.MkdirAll(filepath.Dir(backupDst), 0755); err != nil {
		return "", fmt.Errorf("create tape backup dir %s: %w", filepath.Dir(backupDst), err)
	}
	if err := os.Rename(tapeDir, backupDst); err == nil {
		return backupDst, nil
	}
	if err := copyPath(tapeDir, backupDst); err != nil {
		return "", fmt.Errorf("backup existing tape %s: %w", tapeDir, err)
	}
	if err := os.RemoveAll(tapeDir); err != nil {
		return backupDst, fmt.Errorf("remove old tape %s after backup: %w", tapeDir, err)
	}
	return backupDst, nil
}

type tapeBackup struct {
	origPath   string
	backupPath string
}

func rollbackMovedTapes(moved []tapeBackup) []string {
	remaining := make([]string, 0, len(moved))
	for _, m := range moved {
		if _, statErr := os.Lstat(m.origPath); os.IsNotExist(statErr) {
			if rerr := os.Rename(m.backupPath, m.origPath); rerr == nil {
				continue
			}
		}
		remaining = append(remaining, m.backupPath)
	}
	return remaining
}

func moveTapesToBackup(tapesRoot, backupRoot string) ([]tapeBackup, error) {
	var moved []tapeBackup
	for _, name := range []string{"matus", "matushell"} {
		origPath := filepath.Join(tapesRoot, name)
		backupDst := filepath.Join(backupRoot, "tapes-"+name)
		backupPath, err := moveTapeToBackup(origPath, backupDst)
		if backupPath != "" {
			moved = append(moved, tapeBackup{origPath: origPath, backupPath: backupPath})
		}
		if err != nil {
			_ = rollbackMovedTapes(moved)
			return nil, err
		}
	}
	return moved, nil
}

const (
	// TapesInstallURL is the upstream install script for tapes.
	TapesInstallURL = "https://raw.githubusercontent.com/futurekismo-oss/tapes/main/install.sh"
	// TapesInstallCmd is the shell command used to auto-install tapes.
	TapesInstallCmd = "curl -fsSL " + TapesInstallURL + " | bash"
)

// FindTapesBin returns the path to the tapes binary, checking $PATH first and
// then common install locations used by the upstream install script.
func FindTapesBin() (string, error) {
	if p, err := exec.LookPath("tapes"); err == nil {
		return p, nil
	}
	for _, candidate := range []string{
		ExpandHome("~/.local/bin/tapes"),
		"/usr/local/bin/tapes",
	} {
		if info, err := os.Stat(candidate); err == nil && !info.IsDir() && info.Mode()&0111 != 0 {
			return candidate, nil
		}
	}
	return "", exec.ErrNotFound
}

// InstallTapes downloads and installs tapes via the upstream curl|bash script.
// Uses inherited stdio so sudo or NixOS confirmation prompts remain interactive.
func InstallTapes() (string, error) {
	if _, err := exec.LookPath("curl"); err != nil {
		return "", fmt.Errorf("curl is required to auto-install tapes: %w", err)
	}
	if _, err := exec.LookPath("bash"); err != nil {
		return "", fmt.Errorf("bash is required to auto-install tapes: %w", err)
	}
	cmd := exec.Command("bash", "-o", "pipefail", "-c", TapesInstallCmd)
	cmd.Stdin = os.Stdin
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr
	if err := cmd.Run(); err != nil {
		return "", fmt.Errorf("tapes install script failed: %w", err)
	}
	bin, err := FindTapesBin()
	if err != nil {
		return "", fmt.Errorf("tapes binary not found after running installer (checked $PATH, ~/.local/bin/tapes, /usr/local/bin/tapes)")
	}
	return bin, nil
}

// ApplyWithTapes runs `tapes install -n matus` using tapes found via
// FindTapesBin, moving any existing ~/.tapes/matus or legacy ~/.tapes/matushell
// into <DefaultBackupRoot>/tapes-<name> first.
func ApplyWithTapes(dotsDir string, dryRun bool) ([]string, error) {
	tapesBin, err := FindTapesBin()
	if err != nil {
		if dryRun {
			return nil, nil
		}
		return nil, fmt.Errorf("tapes is not installed on $PATH (run: %s)", TapesInstallCmd)
	}
	if dryRun {
		return nil, nil
	}
	staging, err := os.MkdirTemp("", "matus-tapes-*")
	if err != nil {
		return nil, err
	}
	defer func() { _ = os.RemoveAll(staging) }()

	entries, err := os.ReadDir(dotsDir)
	if err != nil {
		return nil, err
	}
	for _, e := range entries {
		name := e.Name()
		if name == ".git" || name == "matushell" || name == ManifestFileName {
			continue
		}
		if err := copyPath(filepath.Join(dotsDir, name), filepath.Join(staging, name)); err != nil {
			return nil, err
		}
	}

	moved, err := moveTapesToBackup(ExpandHome("~/.tapes"), DefaultBackupRoot())
	backups := make([]string, 0, len(moved))
	for _, m := range moved {
		backups = append(backups, m.backupPath)
	}
	if err != nil {
		return backups, err
	}

	cmd := exec.Command(tapesBin, "install", staging, "-n", "matus")
	cmd.Stdin = os.Stdin
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr
	if err := cmd.Run(); err != nil {
		return rollbackMovedTapes(moved), fmt.Errorf("tapes install failed: %w", err)
	}

	// Copy user override templates if missing.
	overrideSrc := filepath.Join(dotsDir, "matushell", "hypr")
	overrideDst := ExpandHome("~/.config/matushell/hypr")
	if _, err := os.Stat(overrideSrc); err == nil {
		if _, err := os.Stat(overrideDst); os.IsNotExist(err) {
			_ = copyPath(overrideSrc, overrideDst)
		}
	}
	return backups, nil
}

// CheckOptionalDeps checks which optional Arch packages are installed.
// Queries `pacman -Q` at most once and matches common -git/-bin variants.
func CheckOptionalDeps(deps []string) (installed []string, missing []string) {
	if len(deps) == 0 {
		return nil, nil
	}
	pkgs, hasPacman := queryInstalledPacmanPkgs()
	return checkOptionalDepsWithMap(deps, pkgs, hasPacman)
}

// CheckManifestOptionalDeps checks optional_deps for all components using a
// single `pacman -Q` invocation.
func CheckManifestOptionalDeps(components []Component) map[string][]string {
	pkgs, hasPacman := queryInstalledPacmanPkgs()
	return checkManifestOptionalDepsWithMap(components, pkgs, hasPacman)
}

func checkManifestOptionalDepsWithMap(components []Component, pkgs map[string]bool, hasPacman bool) map[string][]string {
	out := make(map[string][]string, len(components))
	forEachMissingOptionalDep(components, pkgs, hasPacman, func(id string, miss []string) {
		out[id] = miss
	})
	return out
}

// MissingDepInfo maps a missing optional dependency to the components that need it.
type MissingDepInfo struct {
	Package        string
	ComponentIDs   []string
	ComponentNames []string
}

// MissingOptionalDepOwners returns missing optional_deps across components,
// preserving first-seen package order and listing each component ID/name that needs it.
func MissingOptionalDepOwners(components []Component) []MissingDepInfo {
	pkgs, hasPacman := queryInstalledPacmanPkgs()
	return missingOptionalDepOwnersWithMap(components, pkgs, hasPacman)
}

func missingOptionalDepOwnersWithMap(components []Component, pkgs map[string]bool, hasPacman bool) []MissingDepInfo {
	return MissingDepOwnersFromMap(components, checkManifestOptionalDepsWithMap(components, pkgs, hasPacman))
}

// MissingDepOwnersFromMap builds an ordered list of missing packages and the
// components needing them from a precomputed component-ID -> missing-packages map.
func MissingDepOwnersFromMap(components []Component, missingByID map[string][]string) []MissingDepInfo {
	idxByPkg := make(map[string]int)
	var out []MissingDepInfo
	for _, c := range components {
		miss := missingByID[c.ID]
		if len(miss) == 0 {
			continue
		}
		name := c.Name
		if name == "" {
			name = c.ID
		}
		for _, pkg := range miss {
			idx, exists := idxByPkg[pkg]
			if !exists {
				idxByPkg[pkg] = len(out)
				out = append(out, MissingDepInfo{
					Package:        pkg,
					ComponentIDs:   []string{c.ID},
					ComponentNames: []string{name},
				})
				continue
			}
			if !slices.Contains(out[idx].ComponentIDs, c.ID) {
				out[idx].ComponentIDs = append(out[idx].ComponentIDs, c.ID)
				out[idx].ComponentNames = append(out[idx].ComponentNames, name)
			}
		}
	}
	return out
}

// MissingOptionalDeps returns the deduplicated list of missing optional_deps
// across the given components, preserving first-seen order.
func MissingOptionalDeps(components []Component) []string {
	pkgs, hasPacman := queryInstalledPacmanPkgs()
	return missingOptionalDepsWithMap(components, pkgs, hasPacman)
}

func missingOptionalDepsWithMap(components []Component, pkgs map[string]bool, hasPacman bool) []string {
	seen := make(map[string]bool)
	var missing []string
	forEachMissingOptionalDep(components, pkgs, hasPacman, func(_ string, miss []string) {
		for _, pkg := range miss {
			if !seen[pkg] {
				seen[pkg] = true
				missing = append(missing, pkg)
			}
		}
	})
	return missing
}

func forEachMissingOptionalDep(components []Component, pkgs map[string]bool, hasPacman bool, fn func(id string, miss []string)) {
	for _, c := range components {
		if len(c.OptionalDeps) == 0 {
			continue
		}
		_, miss := checkOptionalDepsWithMap(c.OptionalDeps, pkgs, hasPacman)
		if len(miss) > 0 {
			fn(c.ID, miss)
		}
	}
}

func queryInstalledPacmanPkgs() (map[string]bool, bool) {
	if _, err := exec.LookPath("pacman"); err != nil {
		return nil, false
	}
	out, err := exec.Command("pacman", "-Q").Output()
	if err != nil {
		return nil, false
	}
	pkgs := make(map[string]bool)
	for _, line := range strings.Split(string(out), "\n") {
		fields := strings.Fields(line)
		if len(fields) >= 1 {
			pkgs[fields[0]] = true
		}
	}
	return pkgs, true
}

func checkOptionalDepsWithMap(deps []string, installedPkgs map[string]bool, hasPacman bool) (installed []string, missing []string) {
	for _, pkg := range deps {
		if isPkgInstalledWithMap(pkg, installedPkgs, hasPacman) {
			installed = append(installed, pkg)
		} else {
			missing = append(missing, pkg)
		}
	}
	return installed, missing
}

func isPkgInstalledWithMap(pkg string, installedPkgs map[string]bool, hasPacman bool) bool {
	if hasPacman {
		if installedPkgs[pkg] {
			return true
		}
		base := strings.TrimSuffix(strings.TrimSuffix(pkg, "-bin"), "-git")
		for _, variant := range []string{base, base + "-bin", base + "-git"} {
			if variant != pkg && installedPkgs[variant] {
				return true
			}
		}
	}
	if _, err := exec.LookPath(pkg); err == nil {
		return true
	}
	return ProbeNonBinaryOptionalDep(pkg)
}

// ProbeNonBinaryOptionalDep detects non-binary dotfile dependencies (GTK themes,
// Qt6 plugins, Python libraries) on non-Arch distros such as NixOS where pacman
// is unavailable and exec.LookPath cannot find them.
func ProbeNonBinaryOptionalDep(pkg string) bool {
	base := strings.TrimSuffix(strings.TrimSuffix(pkg, "-bin"), "-git")
	switch base {
	case "adw-gtk-theme":
		return hasGTKTheme("adw-gtk3") || hasGTKTheme("adw-gtk3-dark")
	case "darkly":
		return hasQt6Plugin("styles", "darkly")
	case "qtengine":
		return hasQt6Plugin("platformthemes", "qt6engine") || hasQt6Plugin("platformthemes", "qtengine")
	case "python-materialyoucolor":
		return hasPythonMaterialYouColor()
	default:
		return false
	}
}

func hasGTKTheme(name string) bool {
	var dirs []string
	if home, err := os.UserHomeDir(); err == nil && home != "" {
		dirs = append(dirs,
			filepath.Join(home, ".local", "share"),
			filepath.Join(home, ".themes"),
			filepath.Join(home, ".nix-profile", "share"),
		)
	}
	if xdg := os.Getenv("XDG_DATA_DIRS"); xdg != "" {
		dirs = append(dirs, filepath.SplitList(xdg)...)
	}
	if user := os.Getenv("USER"); user != "" {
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
		if info, err := os.Stat(candidate); err == nil && info.IsDir() {
			return true
		}
	}
	return false
}

func hasQt6Plugin(subdir, needle string) bool {
	var dirs []string
	if qtPath := os.Getenv("QT_PLUGIN_PATH"); qtPath != "" {
		dirs = append(dirs, filepath.SplitList(qtPath)...)
	}
	if home, err := os.UserHomeDir(); err == nil && home != "" {
		dirs = append(dirs, filepath.Join(home, ".nix-profile", "lib", "qt-6", "plugins"))
	}
	if user := os.Getenv("USER"); user != "" {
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
		entries, err := os.ReadDir(filepath.Join(dir, subdir))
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

func hasPythonMaterialYouColor() bool {
	if py, err := exec.LookPath("python3"); err == nil {
		if exec.Command(py, "-c", "import materialyoucolor").Run() == nil {
			return true
		}
	}
	// On NixOS, matugen is wrapped with a private python3 + materialyoucolor PATH prefix.
	matugenPath, err := exec.LookPath("matugen")
	if err != nil {
		return false
	}
	data, err := os.ReadFile(matugenPath)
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
			if info, err := os.Stat(py); err == nil && !info.IsDir() {
				if exec.Command(py, "-c", "import materialyoucolor").Run() == nil {
					return true
				}
			}
		}
	}
	return false
}

// ChangedComponentsSince returns a map of component IDs whose source paths
// changed between prevRev and HEAD in dotsDir.
func ChangedComponentsSince(dotsDir, prevRev string, m *Manifest) map[string]bool {
	changed := make(map[string]bool)
	if prevRev == "" || m == nil {
		return changed
	}
	out, err := exec.Command("git", "-C", dotsDir, "diff", "--name-only", prevRev+"..HEAD").Output()
	if err != nil {
		return changed
	}
	files := strings.Split(strings.TrimSpace(string(out)), "\n")
	for _, f := range files {
		if f == "" {
			continue
		}
		for _, c := range m.Components {
			if matchesSource(f, c.Source) {
				changed[c.ID] = true
			}
			for _, ex := range c.ExtraCopies {
				if matchesSource(f, ex.Source) {
					changed[c.ID] = true
				}
			}
		}
	}
	return changed
}

func matchesSource(filePath, source string) bool {
	return filePath == source || strings.HasPrefix(filePath, source+"/")
}

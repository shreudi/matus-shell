package dots

import (
	"encoding/json"
	"fmt"
	"io"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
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
	ComponentID string
	Copied      []string
	BackedUp    []string
	Skipped     []string
	Hints       []string
	Err         error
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

	if comp.PostCmd != "" && !opts.DryRun {
		cmd := exec.Command("sh", "-c", comp.PostCmd)
		if out, err := cmd.CombinedOutput(); err != nil {
			res.Hints = append(res.Hints, fmt.Sprintf("post_cmd %q failed: %s", comp.PostCmd, strings.TrimSpace(string(out))))
		}
	}
	if comp.PostHint != "" {
		res.Hints = append(res.Hints, comp.PostHint)
	}
	return res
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

// ApplyWithTapes runs `tapes install` if tapes is already installed on $PATH.
func ApplyWithTapes(dotsDir string, dryRun bool) error {
	tapesBin, err := exec.LookPath("tapes")
	if err != nil {
		return fmt.Errorf("tapes is not installed on $PATH (install tapes first or omit --with-tapes)")
	}
	if dryRun {
		return nil
	}
	staging, err := os.MkdirTemp("", "matus-tapes-*")
	if err != nil {
		return err
	}
	defer func() { _ = os.RemoveAll(staging) }()

	entries, err := os.ReadDir(dotsDir)
	if err != nil {
		return err
	}
	for _, e := range entries {
		name := e.Name()
		if name == ".git" || name == "matushell" || name == ManifestFileName {
			continue
		}
		if err := copyPath(filepath.Join(dotsDir, name), filepath.Join(staging, name)); err != nil {
			return err
		}
	}

	cmd := exec.Command(tapesBin, "install", staging, "-n", "matushell")
	cmd.Stdin = os.Stdin
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("tapes install failed: %w", err)
	}

	// Copy user override templates if missing.
	overrideSrc := filepath.Join(dotsDir, "matushell", "hypr")
	overrideDst := ExpandHome("~/.config/matushell/hypr")
	if _, err := os.Stat(overrideSrc); err == nil {
		if _, err := os.Stat(overrideDst); os.IsNotExist(err) {
			_ = copyPath(overrideSrc, overrideDst)
		}
	}
	return nil
}

// CheckOptionalDeps checks which optional Arch packages are installed.
func CheckOptionalDeps(deps []string) (installed []string, missing []string) {
	for _, pkg := range deps {
		if isPkgInstalled(pkg) {
			installed = append(installed, pkg)
		} else {
			missing = append(missing, pkg)
		}
	}
	return installed, missing
}

func isPkgInstalled(pkg string) bool {
	if _, err := exec.LookPath("pacman"); err == nil {
		if exec.Command("pacman", "-Q", pkg).Run() == nil {
			return true
		}
	}
	_, err := exec.LookPath(pkg)
	return err == nil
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

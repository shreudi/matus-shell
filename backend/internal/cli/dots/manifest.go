package dots

import (
	"context"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"

	"github.com/BurntSushi/toml"
)

const (
	DefaultRepoURL   = "https://github.com/shreudi/matus-dots.git"
	ManifestFileName = "manifest.toml"
)

// Manifest describes the available dotfile components in matus-dots.
type Manifest struct {
	Version    int         `toml:"version"`
	Repo       string      `toml:"repo"`
	Components []Component `toml:"components"`
}

// Component is a single selectable dotfile group.
type Component struct {
	ID            string      `toml:"id"`
	Name          string      `toml:"name"`
	Description   string      `toml:"description"`
	Category      string      `toml:"category"`
	MutexGroup    string      `toml:"mutex_group"`
	Source        string      `toml:"source"`
	Target        string      `toml:"target"`
	Default       bool        `toml:"default"`
	OnlyIfMissing bool        `toml:"only_if_missing"`
	PreserveFiles []string    `toml:"preserve_files"`
	OptionalDeps  []string    `toml:"optional_deps"`
	PostCmd       string      `toml:"post_cmd"`
	PostHint      string      `toml:"post_hint"`
	ExtraCopies   []ExtraCopy `toml:"extra_copies"`
}

// ExtraCopy describes an additional copy operation for a component.
type ExtraCopy struct {
	Source        string `toml:"source"`
	Target        string `toml:"target"`
	OnlyIfMissing bool   `toml:"only_if_missing"`
}

// LoadManifest reads and parses manifest.toml from dotsDir.
func LoadManifest(dotsDir string) (*Manifest, error) {
	path := filepath.Join(dotsDir, ManifestFileName)
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, fmt.Errorf("read %s: %w", path, err)
	}
	var m Manifest
	if _, err := toml.Decode(string(data), &m); err != nil {
		return nil, fmt.Errorf("parse %s: %w", path, err)
	}
	if m.Repo == "" {
		m.Repo = DefaultRepoURL
	}
	return &m, nil
}

// UserDotsDir returns ~/.local/share/matus/dots.
func UserDotsDir() string {
	if xdg := os.Getenv("XDG_DATA_HOME"); xdg != "" {
		return filepath.Join(xdg, "matus", "dots")
	}
	home, _ := os.UserHomeDir()
	return filepath.Join(home, ".local", "share", "matus", "dots")
}

// ResolveDotsDir resolves the dots directory using:
// 1. explicit override (--dots-dir)
// 2. ~/.local/share/matus/dots (cloning/pulling when syncOnline is true)
// 3. ./dots (local dev checkout fallback)
// Returns (resolvedDir, sourceLabel, error).
func ResolveDotsDir(override string, syncOnline bool) (string, string, error) {
	if override != "" {
		abs, err := filepath.Abs(ExpandHome(override))
		if err != nil {
			return "", "", err
		}
		if hasManifest(abs) {
			return abs, "custom", nil
		}
		return "", "", fmt.Errorf("no %s found in %s", ManifestFileName, abs)
	}

	userDir := UserDotsDir()
	if syncOnline {
		if err := SyncDotsRepo(userDir, DefaultRepoURL); err == nil && hasManifest(userDir) {
			return userDir, "user-git", nil
		}
	}
	if hasManifest(userDir) {
		return userDir, "user-cache", nil
	}
	if cwd, err := os.Getwd(); err == nil {
		localDots := filepath.Join(cwd, "dots")
		if hasManifest(localDots) {
			return localDots, "dev-local", nil
		}
	}
	return "", "", fmt.Errorf("could not locate matus-dots (checked %s and ./dots)", userDir)
}

// SyncDotsRepo clones or fast-forward pulls repoURL into destDir.
func SyncDotsRepo(destDir, repoURL string) error {
	if _, err := exec.LookPath("git"); err != nil {
		return fmt.Errorf("git not found: %w", err)
	}
	if _, err := os.Stat(filepath.Join(destDir, ".git")); err == nil {
		cmd := exec.Command("git", "-C", destDir, "pull", "--ff-only", "--quiet")
		if out, err := cmd.CombinedOutput(); err != nil {
			return fmt.Errorf("git pull failed: %s (%w)", strings.TrimSpace(string(out)), err)
		}
		return nil
	}
	if err := os.MkdirAll(filepath.Dir(destDir), 0755); err != nil {
		return err
	}
	cmd := exec.Command("git", "clone", "--depth", "1", "--quiet", repoURL, destDir)
	if out, err := cmd.CombinedOutput(); err != nil {
		return fmt.Errorf("git clone failed: %s (%w)", strings.TrimSpace(string(out)), err)
	}
	return nil
}

// GitHeadRev returns the current HEAD commit hash of a git directory, or "".
func GitHeadRev(dir string) string {
	out, err := exec.Command("git", "-C", dir, "rev-parse", "HEAD").Output()
	if err != nil {
		return ""
	}
	return strings.TrimSpace(string(out))
}

// GitRemoteHeadRev queries the remote HEAD commit hash using `git ls-remote`
// with a bounded timeout, returning "" when offline or unreachable.
func GitRemoteHeadRev(dir, repoURL string, timeout time.Duration) string {
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	return GitRemoteHeadRevContext(ctx, dir, repoURL)
}

// GitRemoteHeadRevContext queries the remote HEAD commit hash using
// `git ls-remote`, honoring ctx for cancellation and deadlines.
func GitRemoteHeadRevContext(ctx context.Context, dir, repoURL string) string {
	if _, err := exec.LookPath("git"); err != nil {
		return ""
	}
	target := repoURL
	if target == "" {
		target = DefaultRepoURL
	}

	var cmd *exec.Cmd
	if dir != "" {
		if _, err := os.Stat(filepath.Join(dir, ".git")); err == nil {
			cmd = exec.CommandContext(ctx, "git", "-C", dir, "ls-remote", "--quiet", "origin", "HEAD")
		}
	}
	if cmd == nil {
		cmd = exec.CommandContext(ctx, "git", "ls-remote", "--quiet", target, "HEAD")
	}
	cmd.Env = append(os.Environ(), "GIT_TERMINAL_PROMPT=0")
	out, err := cmd.Output()
	if err != nil {
		return ""
	}
	fields := strings.Fields(string(out))
	if len(fields) == 0 {
		return ""
	}
	return strings.TrimSpace(fields[0])
}

func hasManifest(dir string) bool {
	_, err := os.Stat(filepath.Join(dir, ManifestFileName))
	return err == nil
}

// ExpandHome expands a leading ~/ to the user's home directory.
func ExpandHome(p string) string {
	if p == "~" {
		home, _ := os.UserHomeDir()
		return home
	}
	if strings.HasPrefix(p, "~/") {
		home, _ := os.UserHomeDir()
		return filepath.Join(home, p[2:])
	}
	return p
}

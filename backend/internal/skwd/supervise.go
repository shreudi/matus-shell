package skwd

import (
	"bytes"
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"reflect"
	"sync"
	"sync/atomic"
	"syscall"
	"time"

	"matus/internal/logger"
)

// Supervisor manages the child lifecycle of skwd-walld.
type Supervisor struct {
	walldPath   string
	cmd         *exec.Cmd
	waitDone    chan struct{}
	mu          sync.Mutex
	lastSpawn   time.Time
	running     atomic.Bool
	userStopped atomic.Bool
	connected   func() bool
	quit        chan struct{}
	closeOnce   sync.Once

	// Scene-clamp state the current cmd was spawned with, and the
	// shell-reported power state (UPower via skwd_battery) it keys off
	spawnedClamp    bool
	reportedBattery bool

	// adoptWarned latches the one-time warning for an adopted (not spawned
	// by us) walld running without matushell's renderer env
	adoptWarned bool

	// postSpawnHook is a test seam
	postSpawnHook func(pid int)
}

// NewSupervisor checks for the skwd-walld binary and initializes supervision.
func NewSupervisor() *Supervisor {
	EnsureSkwdConfig(false)

	path, err := exec.LookPath("skwd-walld")
	if err != nil {
		logger.Debugf("SKWD", "skwd-walld binary is not available in PATH")
	} else {
		logger.Debugf("SKWD", "Discovered skwd-walld at %s", path)
	}

	return &Supervisor{
		walldPath: path,
		quit:      make(chan struct{}),
	}
}

// IsAvailable reports whether the skwd-walld binary was discovered.
func (s *Supervisor) IsAvailable() bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.walldPath != ""
}

// IsRunning reports whether our managed child process is currently active.
func (s *Supervisor) IsRunning() bool {
	return s.running.Load()
}

// walldEnv builds the renderer environment. walld passes its full environment
// through to renderer children (no env_clear upstream), and never overrides
// these keys on the apply path (config performance.gpuDevice stays "auto",
// scene max/fx envs are only set in walld's own performance mode), so they
// reach skwd-wall-vk verbatim:
//   - SKWD_VK_DEVICE=discrete: WE scenes pick iGPU on hybrid auto and crash
//     Hyprland from the weight; discrete wins on AC, and upstream falls back
//     to automatic selection (iGPU) when the dGPU is gone on battery.
//   - SKWD_VK_SCENE_SHM=1: scenes present via shared-memory buffers instead
//     of the DMA-BUF path.
//   - SKWD_VK_PRESENT=shm: videos and transition overlays read their own shm
//     switch (SKWD_VK_SCENE_SHM covers scenes only). Cross-GPU dmabufs from
//     wall-vk abort Hyprland's Mesa fence path on hybrid, so every wall-vk
//     presenter is forced onto shared-memory buffers.
//   - When the battery scene policy is active (on battery + matushell toggle
//     on), clamp the scene policy the way skwd-paper-v2's manifest
//     policy.scene would: max_dimension 1280, effect chains/passes 4. The
//     scene fps cap is walld's own weRender.fps default (30).
func walldEnv(sceneClamps bool) []string {
	env := []string{
		"SKWD_WALL_V2_CONFIG=" + skwdConfigDir(),
		"SKWD_VK_LAYER=background",
		"SKWD_VK_DEVICE=discrete",
		"SKWD_VK_SCENE_SHM=1",
		"SKWD_VK_PRESENT=shm",
	}
	if sceneClamps {
		env = append(env,
			"SKWD_VK_SCENE_MAX=1280",
			"SKWD_VK_SCENE_FX=4",
			"SKWD_VK_FX_PASSES=4",
		)
	}
	return env
}

// sceneOptimizeEnabled reads the matushell toggle gating the battery scene
// policy. Default on when the config predates the key.
func sceneOptimizeEnabled() bool {
	cfg, err := readMatusConfig()
	if err != nil || cfg.Wallpaper.OptimizeScenesOnBattery == nil {
		return true
	}
	return *cfg.Wallpaper.OptimizeScenesOnBattery
}

// SetBatteryMode records the shell-reported power state (UPower is the single
// battery source; the daemon never reads sysfs itself).
func (s *Supervisor) SetBatteryMode(onBattery bool) {
	s.mu.Lock()
	s.reportedBattery = onBattery
	s.mu.Unlock()
}

// batteryMode returns the shell-reported power state.
func (s *Supervisor) batteryMode() bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.reportedBattery
}

// SceneEnvStale reports whether the running walld was spawned with a scene
// policy env that no longer matches the desired one (power state + toggle).
func (s *Supervisor) SceneEnvStale() bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.cmd == nil {
		return false
	}
	return s.spawnedClamp != (s.reportedBattery && sceneOptimizeEnabled())
}

// Restart kills the running walld and respawns it immediately, bypassing the
// respawn cooldown. Used for battery scene-policy env swaps; boot
// reconciliation re-applies the wallpaper on reconnect.
func (s *Supervisor) Restart() {
	s.mu.Lock()
	s.lastSpawn = time.Time{}
	s.mu.Unlock()
	s.killChild()
	_ = s.EnsureRunning(false)
}

// EnsureSkwdConfig guarantees that ~/.config/skwd-wall-v2/config.json is configured
// for matushell integration: wallpaperLayer=background, notify=false, matugen=false, restoreOnStartup=false.
// onBattery is the shell-reported power state, driving the battery-only
// weRender.disableParticles scene optimization.
func EnsureSkwdConfig(onBattery bool) {
	ensureSkwdConfig(onBattery, nil, nil)
}

func normalizeLibraryFolders(folders []string) []string {
	out := make([]string, 0, len(folders))
	seen := make(map[string]bool, len(folders))
	for _, f := range folders {
		clean := cleanPath(f)
		if clean == "" || seen[clean] {
			continue
		}
		seen[clean] = true
		out = append(out, clean)
	}
	return out
}

func userHomeDir() string {
	home, err := os.UserHomeDir()
	if err != nil {
		return os.Getenv("HOME")
	}
	return home
}

func skwdConfigDir() string {
	if override := os.Getenv("SKWD_WALL_V2_CONFIG"); override != "" {
		return override
	}
	configDir := os.Getenv("XDG_CONFIG_HOME")
	if configDir == "" {
		configDir = filepath.Join(userHomeDir(), ".config")
	}
	return filepath.Join(configDir, "matushell", "skwd")
}

func skwdConfigPath() string {
	return filepath.Join(skwdConfigDir(), "config.json")
}

func ensureSkwdConfig(onBattery bool, explicitFolders []string, explicitColors map[string]map[string]string) bool {
	cfgPath := skwdConfigPath()
	_ = os.MkdirAll(filepath.Dir(cfgPath), 0700)

	var root map[string]any
	data, err := os.ReadFile(cfgPath)
	if err == nil && len(bytes.TrimSpace(data)) > 0 {
		if err := json.Unmarshal(data, &root); err != nil {
			logger.Warnf("SKWD", "skwd-wall-v2 config is not valid JSON; skipping integration setup: %v", err)
			return false
		}
	}
	if root == nil {
		root = make(map[string]any)
	}

	modified := false
	colorsChanged := false

	// 1. paper.wallpaperLayer = "background"
	paper, ok := root["paper"].(map[string]any)
	if !ok || paper == nil {
		paper = make(map[string]any)
		root["paper"] = paper
	}
	if paper["wallpaperLayer"] != "background" {
		paper["wallpaperLayer"] = "background"
		modified = true
	}

	// 2. general.notifyOnWallpaperChange = false
	general, ok := root["general"].(map[string]any)
	if !ok || general == nil {
		general = make(map[string]any)
		root["general"] = general
	}
	if notify, ok := general["notifyOnWallpaperChange"].(bool); !ok || notify {
		general["notifyOnWallpaperChange"] = false
		modified = true
	}

	// 3. features.matugen = false (matushell manages matugen internally)
	features, ok := root["features"].(map[string]any)
	if !ok || features == nil {
		features = make(map[string]any)
		root["features"] = features
	}
	if matugen, ok := features["matugen"].(bool); !ok || matugen {
		features["matugen"] = false
		modified = true
	}

	// 3b. theme.policy = "off" — stop skwd-walld's 1.0.1 theme engine from
	// overwriting ~/.cache/skwd-wall-v2/colors.json and caching its own palette
	// in memory over matushell's Matugen palette.
	theme, ok := root["theme"].(map[string]any)
	if !ok || theme == nil {
		theme = make(map[string]any)
		root["theme"] = theme
	}
	if policy, ok := theme["policy"].(string); !ok || policy != "off" {
		theme["policy"] = "off"
		modified = true
	}

	// 4. restoreOnStartup = false (matushell manage it instead)
	if restore, ok := root["restoreOnStartup"].(bool); !ok || restore {
		root["restoreOnStartup"] = false
		modified = true
	}

	// 5. playback.fullscreen = true
	playback, ok := root["playback"].(map[string]any)
	if !ok || playback == nil {
		playback = make(map[string]any)
		root["playback"] = playback
	}
	if fs, ok := playback["fullscreen"].(bool); !ok || !fs {
		playback["fullscreen"] = true
		modified = true
	}
	if scope, ok := playback["fullscreenScope"].(string); !ok || scope != "display" {
		playback["fullscreenScope"] = "display"
		modified = true
	}

	// 6. paths.steamWorkshop
	paths, ok := root["paths"].(map[string]any)
	if !ok || paths == nil {
		paths = make(map[string]any)
		root["paths"] = paths
	}
	wsDir := ""
	if cfg, err := readMatusConfig(); err == nil && cfg.Wallpaper.WeWorkshopDir != "" {
		if resolved, ok := ResolveWorkshopDir(cfg.Wallpaper.WeWorkshopDir); ok {
			wsDir = resolved
		}
	}
	currentWS, _ := paths["steamWorkshop"].(string)
	if wsDir != "" {
		if currentWS != wsDir {
			paths["steamWorkshop"] = wsDir
			modified = true
		}
	} else if currentWS == "" {
		paths["steamWorkshop"] = DefaultWorkshopDir()
		modified = true
	} else if _, ok := ResolveWorkshopDir(currentWS); !ok {
		defaultDir := DefaultWorkshopDir()
		if currentWS != defaultDir {
			paths["steamWorkshop"] = defaultDir
			modified = true
		}
	}

	// 7. library.folders = explicitFolders (if provided & non-empty) or LibraryFolders().
	// Without this, files in extra matushell dirs are scan-invisible (watcher gates
	// on the library policy) and never get skwd thumbs.
	folders := normalizeLibraryFolders(explicitFolders)
	if len(folders) == 0 {
		folders = LibraryFolders()
	}
	if len(folders) > 0 {
		lib, ok := root["library"].(map[string]any)
		if !ok || lib == nil {
			lib = make(map[string]any)
			root["library"] = lib
		}
		same := false
		switch cur := lib["folders"].(type) {
		case []any:
			if len(cur) == len(folders) {
				same = true
				for i, f := range folders {
					if s, _ := cur[i].(string); s != f {
						same = false
						break
					}
				}
			}
		case []string:
			if len(cur) == len(folders) {
				same = true
				for i, f := range folders {
					if cur[i] != f {
						same = false
						break
					}
				}
			}
		}
		if !same {
			lib["folders"] = folders
			modified = true
		}
	}

	// 8. weRender.sceneClips = false — upstream defaults this to true and
	// spawns 2 uncapped 1080p@30fps skwd-wall-vk scene-clip pre-bake processes
	// on boot/scan.done that matushell never uses, causing heavy resource spikes.
	weRender, ok := root["weRender"].(map[string]any)
	if !ok || weRender == nil {
		weRender = make(map[string]any)
		root["weRender"] = weRender
	}
	if sceneClips, ok := weRender["sceneClips"].(bool); !ok || sceneClips {
		weRender["sceneClips"] = false
		modified = true
	}

	// 9. weRender.disableParticles — part of the battery scene policy. Managed
	// here ONLY while the matushell toggle is on, so walld's own GUI setting is
	// untouched otherwise; walld reads this per scene spawn (it always
	// overrides the renderer env with this key), so it must live in config
	// rather than walld's inherited environment. Toggling off releases the key
	// back to enabled if we had disabled it.
	var matusCfg *minimalConfig
	if matus, err := readMatusConfig(); err == nil {
		matusCfg = matus
		optimize := matus.Wallpaper.OptimizeScenesOnBattery == nil || *matus.Wallpaper.OptimizeScenesOnBattery
		cur, curOK := weRender["disableParticles"].(bool)
		if optimize {
			if !curOK || cur != onBattery {
				weRender["disableParticles"] = onBattery
				modified = true
			}
		} else if curOK && cur {
			weRender["disableParticles"] = false
			modified = true
		}
	}

	// 10. transition.colors — sync per-transition colour overrides from
	// explicitColors (live IPC sync) or MatusConfig.wallpaper.skwdTransitionColors.
	var rawColors map[string]map[string]string
	hasColors := false
	if explicitColors != nil {
		rawColors = explicitColors
		hasColors = true
	} else if matusCfg != nil && matusCfg.Wallpaper.SkwdTransitionColors != nil {
		rawColors = matusCfg.Wallpaper.SkwdTransitionColors
		hasColors = true
	}
	if hasColors {
		sanitized := sanitizeTransitionColors(rawColors)
		transition, _ := root["transition"].(map[string]any)
		if sanitized != nil {
			if transition == nil {
				transition = make(map[string]any)
				root["transition"] = transition
			}
			if !reflect.DeepEqual(transition["colors"], sanitized) {
				transition["colors"] = sanitized
				modified = true
				colorsChanged = true
			}
		} else if transition != nil {
			if _, exists := transition["colors"]; exists {
				delete(transition, "colors")
				modified = true
				colorsChanged = true
			}
		}
	}

	if modified {
		out, err := json.MarshalIndent(root, "", "  ")
		if err != nil {
			logger.Warnf("SKWD", "Failed to encode skwd-wall-v2 config: %v", err)
			return false
		}
		// Atomic temp+rename so walld (or a crash) never observes a half-written file.
		tmp := fmt.Sprintf("%s.tmp.%d.%d", cfgPath, os.Getpid(), time.Now().UnixNano())
		defer os.Remove(tmp)
		if err := os.WriteFile(tmp, out, 0600); err != nil {
			logger.Warnf("SKWD", "Failed to write skwd-wall-v2 config: %v", err)
			return false
		}
		if err := os.Rename(tmp, cfgPath); err != nil {
			logger.Warnf("SKWD", "Failed to finalize skwd-wall-v2 config: %v", err)
			return false
		}
		logger.Infof("SKWD", "Configured skwd-wall-v2 settings in %s", cfgPath)
	}
	return colorsChanged
}

// EnsureRunning starts skwd-walld if it is not already running and rate limits respawns.
func (s *Supervisor) EnsureRunning(alreadyConnected bool) error {
	s.mu.Lock()
	defer s.mu.Unlock()

	// A Stop that lands before we take the lock must win: spawning after
	// Stop's killChild completed would orphan walld with no supervisor.
	select {
	case <-s.quit:
		return nil
	default:
	}

	EnsureSkwdConfig(s.reportedBattery)

	if s.walldPath == "" {
		return ErrWalldNotFound
	}

	if s.userStopped.Load() {
		logger.Debugf("SKWD", "walld spawn suppressed: unloaded by shell")
		return nil
	}

	if alreadyConnected || s.running.Load() {
		// A walld we did not spawn runs with whatever env its parent gave it
		// (no GPU pins) and killChild cannot touch it (cmd == nil); the only
		// remedy is letting it exit so the respawn path takes over.
		if alreadyConnected && !s.running.Load() && !s.adoptWarned && walldWantedByConfig() {
			s.adoptWarned = true
			logger.Warnf("SKWD", "Adopted external skwd-walld without matushell renderer env (GPU pins missing); pkill skwd-walld so matus respawns it with pins")
		}
		return nil
	}

	now := time.Now()
	if !s.lastSpawn.IsZero() && now.Sub(s.lastSpawn) < minRespawnCooldown {
		logger.Warnf("SKWD", "Spawn rate-limited (last spawn was %v ago)", now.Sub(s.lastSpawn))
		return nil
	}

	s.lastSpawn = now
	s.adoptWarned = false
	sceneClamps := s.reportedBattery && sceneOptimizeEnabled()
	cmd := exec.Command(s.walldPath, "--wait-for-session")
	cmd.Env = append(os.Environ(), walldEnv(sceneClamps)...)
	s.spawnedClamp = sceneClamps
	// Run in its own process group
	cmd.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}

	if err := cmd.Start(); err != nil {
		logger.Errorf("SKWD", "Failed to start skwd-walld: %v", err)
		return err
	}

	// A shutdown may have raced the spawn; honor it immediately.
	if s.postSpawnHook != nil {
		s.postSpawnHook(cmd.Process.Pid)
	}
	if s.userStopped.Load() {
		_ = syscall.Kill(-cmd.Process.Pid, syscall.SIGTERM)
		logger.Infof("SKWD", "Spawned skwd-walld (PID %d); unload requested, stopping", cmd.Process.Pid)
		go func(c *exec.Cmd) {
			_ = c.Wait()
		}(cmd)
		return nil
	}

	s.cmd = cmd
	s.running.Store(true)
	waitDone := make(chan struct{})
	s.waitDone = waitDone
	logger.Infof("SKWD", "Spawned skwd-walld (PID %d)", cmd.Process.Pid)

	go func(c *exec.Cmd) {
		err := c.Wait()
		// Single Wait owner (os/exec forbids concurrent Wait on one Cmd):
		// signal completion before taking mu so killChild's select can observe
		// it while still holding the lock.
		close(waitDone)
		s.mu.Lock()
		if s.cmd == c {
			s.cmd = nil
			s.running.Store(false)
		}
		s.mu.Unlock()

		if err != nil {
			logger.Warnf("SKWD", "skwd-walld exited: %v", err)
		} else {
			logger.Infof("SKWD", "skwd-walld exited cleanly")
		}

		// Auto-respawn after the cooldown so a mid-session crash cannot leave
		// the animated wallpaper dead until the next manual apply
		select {
		case <-s.quit:
			return
		case <-time.After(minRespawnCooldown):
		}
		select {
		case <-s.quit:
			return
		default:
		}
		if s.connected != nil && s.connected() {
			return // another walld instance is already serving the socket
		}
		_ = s.EnsureRunning(false)
	}(cmd)

	return nil
}

// Stop terminates the supervised child process for good (daemon shutdown).
func (s *Supervisor) Stop() {
	s.closeOnce.Do(func() {
		close(s.quit)
		s.killChild()
	})
}

// StopTemporarily kills the supervised walld and suppresses respawns until
// Resume
func (s *Supervisor) StopTemporarily() {
	s.userStopped.Store(true)
	s.killChild()
}

// Resume clears a StopTemporarily so EnsureRunning can spawn again
func (s *Supervisor) Resume() {
	s.userStopped.Store(false)
	s.mu.Lock()
	s.lastSpawn = time.Time{}
	s.mu.Unlock()
}

// killChild terminates the running child's process group, escalating to
// SIGKILL after 2 seconds
func (s *Supervisor) killChild() {
	s.mu.Lock()
	defer s.mu.Unlock()

	if s.cmd == nil || s.cmd.Process == nil || !s.running.Load() {
		return
	}

	logger.Infof("SKWD", "Stopping skwd-walld (PID %d)", s.cmd.Process.Pid)
	_ = syscall.Kill(-s.cmd.Process.Pid, syscall.SIGTERM)

	waitDone := s.waitDone
	if waitDone != nil {
		select {
		case <-waitDone:
		case <-time.After(2 * time.Second):
			logger.Warnf("SKWD", "skwd-walld did not exit in time; killing")
			_ = syscall.Kill(-s.cmd.Process.Pid, syscall.SIGKILL)
		}
	}
	s.cmd = nil
	s.running.Store(false)
}

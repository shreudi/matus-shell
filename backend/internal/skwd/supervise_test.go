package skwd

import (
	"bytes"
	"encoding/json"
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"syscall"
	"testing"
	"time"
)

// seedConfig writes a config file into an isolated XDG_CONFIG_HOME and returns
// its path. Must be called after t.Setenv.
func seedConfig(t *testing.T, content string) string {
	t.Helper()
	cfgDir := filepath.Join(os.Getenv("XDG_CONFIG_HOME"), "skwd-wall-v2")
	if err := os.MkdirAll(cfgDir, 0700); err != nil {
		t.Fatalf("failed to create config dir: %v", err)
	}
	cfgPath := filepath.Join(cfgDir, "config.json")
	if err := os.WriteFile(cfgPath, []byte(content), 0600); err != nil {
		t.Fatalf("failed to seed config: %v", err)
	}
	return cfgPath
}

func TestEnsureSkwdConfig(t *testing.T) {
	t.Run("merges integration keys and preserves user keys", func(t *testing.T) {
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		cfgPath := seedConfig(t, `{
			"paper": {"wallpaperLayer": "overlay", "customPaper": 1},
			"general": {"notifyOnWallpaperChange": true, "locale": "en"},
			"features": {"matugen": true},
			"restoreOnStartup": true,
			"playback": {"fullscreen": false, "customPlayback": "keep"},
			"userSection": {"keep": "me"}
		}`)

		EnsureSkwdConfig(false)

		data, err := os.ReadFile(cfgPath)
		if err != nil {
			t.Fatalf("config missing after EnsureSkwdConfig: %v", err)
		}
		var root map[string]any
		if err := json.Unmarshal(data, &root); err != nil {
			t.Fatalf("config is not valid JSON: %v", err)
		}

		paper := root["paper"].(map[string]any)
		if paper["wallpaperLayer"] != "background" {
			t.Errorf("paper.wallpaperLayer = %v; want background", paper["wallpaperLayer"])
		}
		if paper["customPaper"] != float64(1) {
			t.Errorf("user key paper.customPaper lost: %v", paper["customPaper"])
		}
		general := root["general"].(map[string]any)
		if general["notifyOnWallpaperChange"] != false {
			t.Errorf("general.notifyOnWallpaperChange = %v; want false", general["notifyOnWallpaperChange"])
		}
		if general["locale"] != "en" {
			t.Errorf("user key general.locale lost: %v", general["locale"])
		}
		features := root["features"].(map[string]any)
		if features["matugen"] != false {
			t.Errorf("features.matugen = %v; want false", features["matugen"])
		}
		if root["restoreOnStartup"] != false {
			t.Errorf("restoreOnStartup = %v; want false", root["restoreOnStartup"])
		}
		playback := root["playback"].(map[string]any)
		if playback["fullscreen"] != true {
			t.Errorf("playback.fullscreen = %v; want true", playback["fullscreen"])
		}
		if playback["fullscreenScope"] != "display" {
			t.Errorf("playback.fullscreenScope = %v; want display", playback["fullscreenScope"])
		}
		if playback["customPlayback"] != "keep" {
			t.Errorf("user key playback.customPlayback lost: %v", playback["customPlayback"])
		}
		if root["userSection"].(map[string]any)["keep"] != "me" {
			t.Errorf("userSection was wiped: %v", root["userSection"])
		}
		weRender := root["weRender"].(map[string]any)
		if sc, ok := weRender["sceneClips"].(bool); !ok || sc {
			t.Errorf("weRender.sceneClips = %v (ok=%v); want false", weRender["sceneClips"], ok)
		}
	})

	t.Run("malformed config is left untouched", func(t *testing.T) {
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		broken := `{"broken`
		cfgPath := seedConfig(t, broken)

		EnsureSkwdConfig(false)

		data, err := os.ReadFile(cfgPath)
		if err != nil {
			t.Fatalf("config missing after EnsureSkwdConfig: %v", err)
		}
		if string(data) != broken {
			t.Errorf("malformed config was rewritten: %q", string(data))
		}
	})

	t.Run("empty file gets a fresh integration config", func(t *testing.T) {
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		cfgPath := seedConfig(t, "")

		EnsureSkwdConfig(false)

		data, err := os.ReadFile(cfgPath)
		if err != nil {
			t.Fatalf("config missing after EnsureSkwdConfig: %v", err)
		}
		var root map[string]any
		if err := json.Unmarshal(data, &root); err != nil {
			t.Fatalf("config is not valid JSON: %v", err)
		}
		if root["restoreOnStartup"] != false || root["paper"] == nil || root["general"] == nil || root["features"] == nil || root["playback"] == nil || root["weRender"] == nil {
			t.Errorf("fresh config missing integration keys: %s", string(data))
		}
	})
}

func TestSupervisorUnloadSuppressesSpawn(t *testing.T) {
	binDir := t.TempDir()
	fake := filepath.Join(binDir, "skwd-walld")
	if err := os.WriteFile(fake, []byte("#!/bin/sh\nexec sleep 30\n"), 0755); err != nil {
		t.Fatalf("failed to write fake walld: %v", err)
	}
	t.Setenv("PATH", binDir)
	t.Setenv("XDG_CONFIG_HOME", t.TempDir())

	s := NewSupervisor()
	defer s.Stop()

	s.StopTemporarily()
	if !s.IsAvailable() {
		t.Fatal("binary should stay available after unload")
	}
	if err := s.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning while unloaded: %v", err)
	}
	if s.IsRunning() {
		t.Fatal("spawn not suppressed after StopTemporarily")
	}

	s.Resume()
	if err := s.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning after Resume: %v", err)
	}
	deadline := time.Now().Add(3 * time.Second)
	for !s.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if !s.IsRunning() {
		t.Fatal("walld not running after Resume")
	}

	// Unload again and resume within the 30s spawn cooldown: an intentional
	// resume bypasses the crash cooldown and must spawn immediately.
	s.StopTemporarily()
	s.Resume()
	if err := s.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning after in-cooldown Resume: %v", err)
	}
	deadline = time.Now().Add(3 * time.Second)
	for !s.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if !s.IsRunning() {
		t.Fatal("walld not respawned after Resume within spawn cooldown")
	}
}

// StopTemporarily on a running child must group-kill it and fully reap it:
// running clears promptly and the pid answers kill(pid,0) with ESRCH (a
// zombie would still answer nil).
func TestSupervisorStopTemporarilyKillsAndReapsChild(t *testing.T) {
	binDir := t.TempDir()
	fake := filepath.Join(binDir, "skwd-walld")
	if err := os.WriteFile(fake, []byte("#!/bin/sh\nexec sleep 30\n"), 0755); err != nil {
		t.Fatalf("failed to write fake walld: %v", err)
	}
	t.Setenv("PATH", binDir)
	t.Setenv("XDG_CONFIG_HOME", t.TempDir())

	s := NewSupervisor()
	defer s.Stop()

	if err := s.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning: %v", err)
	}
	deadline := time.Now().Add(3 * time.Second)
	for !s.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if !s.IsRunning() {
		t.Fatal("walld not running after spawn")
	}

	s.mu.Lock()
	pid := s.cmd.Process.Pid
	s.mu.Unlock()

	s.StopTemporarily()

	deadline = time.Now().Add(2 * time.Second)
	for s.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if s.IsRunning() {
		t.Fatal("child still marked running after StopTemporarily")
	}
	if err := syscall.Kill(pid, 0); !errors.Is(err, syscall.ESRCH) {
		t.Fatalf("child pid %d not reaped after unload: kill(pid,0) = %v (want ESRCH)", pid, err)
	}
}

// The post-spawn unload re-check is the fixed spawn/kill race: an unload that
// lands between Start() and the check must SIGTERM the raced child (group
// kill), never mark it running, and stay suppressed afterwards. The seam pins
// the window deterministically.
func TestSupervisorUnloadDuringSpawnRacesKill(t *testing.T) {
	binDir := t.TempDir()
	fake := filepath.Join(binDir, "skwd-walld")
	if err := os.WriteFile(fake, []byte("#!/bin/sh\nexec sleep 30\n"), 0755); err != nil {
		t.Fatalf("failed to write fake walld: %v", err)
	}
	t.Setenv("PATH", binDir)
	t.Setenv("XDG_CONFIG_HOME", t.TempDir())

	s := NewSupervisor()
	defer s.Stop()

	var racedPid int
	s.postSpawnHook = func(pid int) {
		racedPid = pid
		s.userStopped.Store(true)
	}

	if err := s.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning: %v", err)
	}
	if s.IsRunning() {
		t.Fatal("raced unload must not mark the supervisor running")
	}

	deadline := time.Now().Add(3 * time.Second)
	for time.Now().Before(deadline) {
		if err := syscall.Kill(racedPid, 0); errors.Is(err, syscall.ESRCH) {
			break
		}
		time.Sleep(20 * time.Millisecond)
	}
	if err := syscall.Kill(racedPid, 0); !errors.Is(err, syscall.ESRCH) {
		t.Fatalf("raced child pid %d still alive or unreaped: kill(pid,0) = %v", racedPid, err)
	}

	// The suppression stays armed: no respawn on the next EnsureRunning.
	if err := s.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning after raced unload: %v", err)
	}
	if s.IsRunning() {
		t.Fatal("spawn not suppressed after raced unload")
	}
}

func TestEnsureSkwdConfigIdempotent(t *testing.T) {
	t.Setenv("XDG_CONFIG_HOME", t.TempDir())

	EnsureSkwdConfig(false)
	cfgPath := filepath.Join(os.Getenv("XDG_CONFIG_HOME"), "skwd-wall-v2", "config.json")
	first, err := os.ReadFile(cfgPath)
	if err != nil {
		t.Fatalf("config missing after first run: %v", err)
	}

	EnsureSkwdConfig(false)
	second, err := os.ReadFile(cfgPath)
	if err != nil {
		t.Fatalf("config missing after second run: %v", err)
	}

	if !bytes.Equal(first, second) {
		t.Errorf("EnsureSkwdConfig is not idempotent:\nfirst:  %s\nsecond: %s", first, second)
	}
}

func seedMatushellConfig(t *testing.T, wallpaper string) {
	t.Helper()
	dir := filepath.Join(os.Getenv("XDG_CONFIG_HOME"), "matushell")
	if err := os.MkdirAll(dir, 0700); err != nil {
		t.Fatalf("failed to create matushell config dir: %v", err)
	}
	if err := os.WriteFile(filepath.Join(dir, "config.json"), []byte(wallpaper), 0600); err != nil {
		t.Fatalf("failed to seed matushell config: %v", err)
	}
}

func TestWalldEnv(t *testing.T) {
	t.Parallel()
	ac := walldEnv(false)
	for _, want := range []string{"SKWD_VK_LAYER=background", "SKWD_VK_DEVICE=discrete", "SKWD_VK_SCENE_SHM=1", "SKWD_VK_PRESENT=shm"} {
		found := false
		for _, kv := range ac {
			if kv == want {
				found = true
				break
			}
		}
		if !found {
			t.Errorf("AC env missing %s: %v", want, ac)
		}
	}
	for _, kv := range ac {
		if len(kv) > len("SKWD_VK_SCENE_") && kv[:len("SKWD_VK_SCENE_")] == "SKWD_VK_SCENE_" && kv != "SKWD_VK_SCENE_SHM=1" {
			t.Errorf("AC env must not carry scene clamps, got %s", kv)
		}
	}

	battery := walldEnv(true)
	joined := map[string]bool{}
	for _, kv := range battery {
		joined[kv] = true
	}
	for _, want := range []string{"SKWD_VK_SCENE_MAX=1280", "SKWD_VK_SCENE_FX=4", "SKWD_VK_FX_PASSES=4"} {
		if !joined[want] {
			t.Errorf("battery env missing %s: %v", want, battery)
		}
	}
}

func TestEnsureRunningAdoptedWalld(t *testing.T) {
	binDir := t.TempDir()
	fake := filepath.Join(binDir, "skwd-walld")
	if err := os.WriteFile(fake, []byte("#!/bin/sh\nexec sleep 30\n"), 0755); err != nil {
		t.Fatalf("failed to write fake walld: %v", err)
	}
	t.Setenv("PATH", binDir)
	t.Setenv("XDG_CONFIG_HOME", t.TempDir())
	seedMatushellConfig(t, `{"wallpaper":{"path":"file:///home/u/wall.mp4","enabled":true,"parallaxEnabled":false}}`)

	s := NewSupervisor()
	defer s.Stop()

	// An already-connected walld we never spawned must be left alone (never
	// spawned over) and trip the one-time GPU-pin warning latch.
	if err := s.EnsureRunning(true); err != nil {
		t.Fatalf("EnsureRunning adoption: %v", err)
	}
	s.mu.Lock()
	warned, spawned := s.adoptWarned, s.cmd != nil
	s.mu.Unlock()
	if !warned {
		t.Fatal("adoption should latch the GPU-pin warning")
	}
	if spawned {
		t.Fatal("adopted walld must not be replaced by a spawn")
	}

	// An owned spawn clears the latch: subsequent connections are ours.
	if err := s.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning spawn: %v", err)
	}
	deadline := time.Now().Add(3 * time.Second)
	for s.cmd == nil && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	s.mu.Lock()
	warned, spawned = s.adoptWarned, s.cmd != nil
	s.mu.Unlock()
	if warned {
		t.Fatal("latch should clear after an owned spawn")
	}
	if !spawned {
		t.Fatal("EnsureRunning should spawn after adoption")
	}
}

func TestSceneEnvStale(t *testing.T) {
	t.Run("no cmd is never stale", func(t *testing.T) {
		// Hermetic env: SceneEnvStale consults the on-disk toggle and must not
		// depend on the developer's live matushell config
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		s := &Supervisor{}
		s.SetBatteryMode(true)
		if s.SceneEnvStale() {
			t.Fatal("SceneEnvStale = true without a running walld")
		}
	})

	t.Run("matching mode is not stale", func(t *testing.T) {
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		s := &Supervisor{cmd: &exec.Cmd{}}
		s.SetBatteryMode(false)
		if s.SceneEnvStale() {
			t.Fatal("SceneEnvStale = true for a walld spawned on AC while on AC")
		}
	})

	t.Run("flipped mode is stale", func(t *testing.T) {
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		s := &Supervisor{cmd: &exec.Cmd{}}
		s.SetBatteryMode(true)
		if !s.SceneEnvStale() {
			t.Fatal("SceneEnvStale = false for a walld spawned on AC while on battery")
		}
	})

	t.Run("toggle off never goes stale", func(t *testing.T) {
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		seedMatushellConfig(t, `{"wallpaper":{"optimizeScenesOnBattery":false}}`)
		s := &Supervisor{cmd: &exec.Cmd{}}
		s.SetBatteryMode(true)
		if s.SceneEnvStale() {
			t.Fatal("SceneEnvStale = true while the scene toggle is off")
		}
	})
}

func TestSupervisorRestartSwapsEnv(t *testing.T) {
	binDir := t.TempDir()
	fake := filepath.Join(binDir, "skwd-walld")
	if err := os.WriteFile(fake, []byte("#!/bin/sh\nexec sleep 30\n"), 0755); err != nil {
		t.Fatalf("failed to write fake walld: %v", err)
	}
	t.Setenv("PATH", binDir)
	t.Setenv("XDG_CONFIG_HOME", t.TempDir())

	s := NewSupervisor()
	defer s.Stop()

	if err := s.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning: %v", err)
	}
	deadline := time.Now().Add(3 * time.Second)
	for !s.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	s.mu.Lock()
	firstPid := s.cmd.Process.Pid
	spawnedBattery := s.spawnedClamp
	s.mu.Unlock()
	if spawnedBattery {
		t.Fatal("walld spawned with battery env while reported state is AC")
	}

	// Flip the power state and restart: cooldown must not suppress the swap.
	s.SetBatteryMode(true)
	if !s.SceneEnvStale() {
		t.Fatal("scene env not stale after power flip")
	}

	s.Restart()

	deadline = time.Now().Add(3 * time.Second)
	for !s.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if !s.IsRunning() {
		t.Fatal("walld not running after Restart")
	}
	s.mu.Lock()
	newPid := s.cmd.Process.Pid
	restartedBattery := s.spawnedClamp
	s.mu.Unlock()
	if !restartedBattery {
		t.Fatal("restarted walld did not pick up the battery env after the power flip")
	}
	if newPid == firstPid {
		t.Fatal("Restart reused the same walld process")
	}

	// Rapid flip back: restart bypasses the 30s respawn cooldown.
	s.SetBatteryMode(false)
	s.Restart()
	deadline = time.Now().Add(3 * time.Second)
	for !s.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if !s.IsRunning() {
		t.Fatal("walld not running after cooldown-bypassing restart")
	}
	s.mu.Lock()
	spawnedBattery = s.spawnedClamp
	s.mu.Unlock()
	if spawnedBattery {
		t.Fatal("restarted walld kept battery env after flip back to AC")
	}
}

func TestEnsureSkwdConfigBatteryParticles(t *testing.T) {
	// Matushell toggle on: disableParticles follows the power source.
	t.Run("toggle on writes power-dependent value", func(t *testing.T) {
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		seedMatushellConfig(t, `{"wallpaper":{"optimizeScenesOnBattery":true}}`)
		cfgPath := seedConfig(t, `{}`)

		EnsureSkwdConfig(true)

		data, err := os.ReadFile(cfgPath)
		if err != nil {
			t.Fatalf("config missing: %v", err)
		}
		var root map[string]any
		if err := json.Unmarshal(data, &root); err != nil {
			t.Fatalf("config not JSON: %v", err)
		}
		weRender, _ := root["weRender"].(map[string]any)
		if enabled, _ := weRender["disableParticles"].(bool); !enabled {
			t.Errorf("disableParticles = %v, want true on battery", weRender["disableParticles"])
		}
	})

	t.Run("toggle on restores false on AC", func(t *testing.T) {
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		seedMatushellConfig(t, `{"wallpaper":{"optimizeScenesOnBattery":true}}`)
		cfgPath := seedConfig(t, `{"weRender":{"disableParticles":true}}`)

		EnsureSkwdConfig(false)

		data, _ := os.ReadFile(cfgPath)
		var root map[string]any
		if err := json.Unmarshal(data, &root); err != nil {
			t.Fatalf("config not JSON: %v", err)
		}
		weRender, _ := root["weRender"].(map[string]any)
		if enabled, _ := weRender["disableParticles"].(bool); enabled {
			t.Errorf("disableParticles = %v, want false on AC", weRender["disableParticles"])
		}
	})

	t.Run("toggle off releases a managed disable", func(t *testing.T) {
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		seedMatushellConfig(t, `{"wallpaper":{"optimizeScenesOnBattery":false}}`)
		cfgPath := seedConfig(t, `{"weRender":{"disableParticles":true}}`)

		EnsureSkwdConfig(true)

		data, _ := os.ReadFile(cfgPath)
		var root map[string]any
		if err := json.Unmarshal(data, &root); err != nil {
			t.Fatalf("config not JSON: %v", err)
		}
		weRender, _ := root["weRender"].(map[string]any)
		if enabled, _ := weRender["disableParticles"].(bool); enabled {
			t.Error("disableParticles stuck true after releasing management")
		}
	})

	t.Run("absent key defaults to managed (stays power-dependent)", func(t *testing.T) {
		t.Setenv("XDG_CONFIG_HOME", t.TempDir())
		seedMatushellConfig(t, `{"wallpaper":{}}`)
		cfgPath := seedConfig(t, `{"weRender":{"disableParticles":true}}`)

		EnsureSkwdConfig(true)

		data, _ := os.ReadFile(cfgPath)
		var root map[string]any
		if err := json.Unmarshal(data, &root); err != nil {
			t.Fatalf("config not JSON: %v", err)
		}
		weRender, _ := root["weRender"].(map[string]any)
		if enabled, _ := weRender["disableParticles"].(bool); !enabled {
			t.Error("disableParticles was rewritten while the matushell toggle is off")
		}
	})
}

func TestEnsureRunningSceneClampGate(t *testing.T) {
	binDir := t.TempDir()
	fake := filepath.Join(binDir, "skwd-walld")
	if err := os.WriteFile(fake, []byte("#!/bin/sh\nexec sleep 30\n"), 0755); err != nil {
		t.Fatalf("failed to write fake walld: %v", err)
	}
	t.Setenv("PATH", binDir)
	t.Setenv("XDG_CONFIG_HOME", t.TempDir())

	seedMatushellConfig(t, `{"wallpaper":{"optimizeScenesOnBattery":false}}`)

	s := NewSupervisor()
	defer s.Stop()
	s.SetBatteryMode(true) // on battery, but the toggle gates the policy off

	if err := s.EnsureRunning(false); err != nil {
		t.Fatalf("EnsureRunning: %v", err)
	}
	deadline := time.Now().Add(3 * time.Second)
	for !s.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	s.mu.Lock()
	env := s.cmd.Env
	clamped := false
	for _, kv := range env {
		if kv == "SKWD_VK_SCENE_MAX=1280" {
			clamped = true
		}
	}
	s.mu.Unlock()
	if clamped {
		t.Fatal("walld spawned with scene clamps while the toggle is off")
	}
	if s.SceneEnvStale() {
		t.Fatal("scene env considered stale while the toggle is off")
	}

	// Enable the toggle: the policy is now wanted, the env goes stale and a
	// restart must spawn with the clamps.
	seedMatushellConfig(t, `{"wallpaper":{"optimizeScenesOnBattery":true}}`)
	if !s.SceneEnvStale() {
		t.Fatal("scene env not stale after enabling the toggle on battery")
	}
	s.Restart()
	deadline = time.Now().Add(3 * time.Second)
	for !s.IsRunning() && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	s.mu.Lock()
	clamped = false
	for _, kv := range s.cmd.Env {
		if kv == "SKWD_VK_SCENE_MAX=1280" {
			clamped = true
		}
	}
	s.mu.Unlock()
	if !clamped {
		t.Fatal("walld restarted without scene clamps while the toggle is on and battery is reported")
	}
}

func TestEnsureSkwdConfigSceneClipsDisabled(t *testing.T) {
	tests := []struct {
		name              string
		matusCfg          string
		skwdCfg           string
		onBattery         bool
		wantParticlesSet  bool
		wantParticlesVal  bool
		wantCustomQuality float64
	}{
		{
			name:     "missing weRender without matushell config",
			skwdCfg:  `{}`,
			matusCfg: "",
		},
		{
			name:              "forces sceneClips false and preserves other weRender keys",
			matusCfg:          `{"wallpaper":{"optimizeScenesOnBattery":true}}`,
			skwdCfg:           `{"weRender":{"sceneClips":true,"disableParticles":true,"fps":60}}`,
			onBattery:         true,
			wantParticlesSet:  true,
			wantParticlesVal:  true,
			wantCustomQuality: 60,
		},
		{
			name:             "keeps sceneClips false when battery toggle is off",
			matusCfg:         `{"wallpaper":{"optimizeScenesOnBattery":false}}`,
			skwdCfg:          `{"weRender":{"sceneClips":true,"disableParticles":true}}`,
			onBattery:        true,
			wantParticlesSet: true,
			wantParticlesVal: false,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			t.Setenv("XDG_CONFIG_HOME", t.TempDir())
			if tc.matusCfg != "" {
				seedMatushellConfig(t, tc.matusCfg)
			}
			cfgPath := seedConfig(t, tc.skwdCfg)

			EnsureSkwdConfig(tc.onBattery)

			data, err := os.ReadFile(cfgPath)
			if err != nil {
				t.Fatalf("config missing: %v", err)
			}
			var root map[string]any
			if err := json.Unmarshal(data, &root); err != nil {
				t.Fatalf("config not JSON: %v", err)
			}
			weRender, ok := root["weRender"].(map[string]any)
			if !ok {
				t.Fatalf("weRender missing from config: %s", string(data))
			}
			if sc, ok := weRender["sceneClips"].(bool); !ok || sc {
				t.Errorf("weRender.sceneClips = %v (ok=%v), want false", weRender["sceneClips"], ok)
			}
			if tc.wantParticlesSet {
				if dp, ok := weRender["disableParticles"].(bool); !ok || dp != tc.wantParticlesVal {
					t.Errorf("weRender.disableParticles = %v (ok=%v), want %v", weRender["disableParticles"], ok, tc.wantParticlesVal)
				}
			}
			if tc.wantCustomQuality != 0 {
				if fps, _ := weRender["fps"].(float64); fps != tc.wantCustomQuality {
					t.Errorf("weRender.fps = %v, want %v", weRender["fps"], tc.wantCustomQuality)
				}
			}
		})
	}
}

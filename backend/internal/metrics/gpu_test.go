package metrics

import (
	"os"
	"path/filepath"
	"testing"
)

func TestIsDrmNodeName(t *testing.T) {
	cases := map[string]bool{
		"card0":       true,
		"card12":      true,
		"renderD128":  true,
		"card1-DP-1":  false, // connector pseudo-device
		"renderD":     false, // no index digits
		"card":        false,
		"version":     false,
		"card0-extra": false,
	}
	for in, want := range cases {
		if got := isDrmNodeName(in); got != want {
			t.Errorf("isDrmNodeName(%q) = %v; want %v", in, got, want)
		}
	}
}

func TestParseFdinfo(t *testing.T) {
	content := "pos:\t0\n" +
		"flags:\t01240002\n" +
		"mnt_id:\t22\n" +
		"\n" +
		"drm-driver:\txe\n" +
		"drm-client-id:\t5\n" +
		"drm-engine-capacity-render:\t1\n" +
		"drm-engine-render:\t637330170 ns\n" +
		"drm-cycles-render:\t1234567\n" +
		"drm-total-cycles-render:\t7654321\n" +
		"drm-engine-copy:\t1000 ns\n"

	path := filepath.Join(t.TempDir(), "fdinfo")
	if err := os.WriteFile(path, []byte(content), 0o600); err != nil {
		t.Fatal(err)
	}

	clientID, engines := parseFdinfo(path)
	if clientID != 5 {
		t.Errorf("clientID = %d; want 5", clientID)
	}
	render := engines["render"]
	if render.busyNs != 637330170 {
		t.Errorf("render busyNs = %d; want 637330170", render.busyNs)
	}
	if render.busyCycles != 1234567 {
		t.Errorf("render busyCycles = %d; want 1234567", render.busyCycles)
	}
	if render.totalCycles != 7654321 {
		t.Errorf("render totalCycles = %d; want 7654321", render.totalCycles)
	}
	if engines["copy"].busyNs != 1000 {
		t.Errorf("copy busyNs = %d; want 1000", engines["copy"].busyNs)
	}
	if _, ok := engines["capacity-render"]; ok {
		t.Errorf("drm-engine-capacity-* line should not be parsed as an engine")
	}
}

func TestEngineFraction(t *testing.T) {
	wall := uint64(2_000_000_000) // 2s sample interval

	cases := []struct {
		name  string
		prev  fdEngine
		cur   fdEngine
		wall  uint64
		check func(f float64) bool
	}{
		{
			name: "cycles ratio",
			prev: fdEngine{busyCycles: 100, totalCycles: 1000},
			cur:  fdEngine{busyCycles: 400, totalCycles: 3000},
			wall: wall,
			check: func(f float64) bool {
				return approx(f, 0.15) // 300 / 2000
			},
		},
		{
			name: "engine ns vs wall",
			prev: fdEngine{busyNs: 1_000_000_000},
			cur:  fdEngine{busyNs: 2_000_000_000},
			wall: wall,
			check: func(f float64) bool {
				return approx(f, 0.5)
			},
		},
		{
			name: "capped at one",
			prev: fdEngine{busyNs: 0},
			cur:  fdEngine{busyNs: 9_000_000_000},
			wall: wall,
			check: func(f float64) bool {
				return f == 1
			},
		},
		{
			name: "backward counter resets",
			prev: fdEngine{busyNs: 5_000},
			cur:  fdEngine{busyNs: 100},
			wall: wall,
			check: func(f float64) bool {
				return f == 0
			},
		},
		{
			name: "no wall on first tick",
			prev: fdEngine{},
			cur:  fdEngine{busyNs: 9_000},
			wall: 0,
			check: func(f float64) bool {
				return f == 0
			},
		},
	}
	for _, tc := range cases {
		if got := engineFraction(tc.prev, tc.cur, tc.wall); !tc.check(got) {
			t.Errorf("%s: engineFraction = %v", tc.name, got)
		}
	}
}

func TestFdinfoUsage(t *testing.T) {
	cases := []struct {
		name    string
		engines map[string]float64
		want    int
	}{
		{"idle", map[string]float64{}, 0},
		{"single engine", map[string]float64{"drm-engine-render": 0.42}, 42},
		{"busiest engine wins", map[string]float64{"drm-engine-render": 0.6, "drm-engine-copy": 0.3}, 60},
		{"client sum capped", map[string]float64{"drm-engine-render": 1.4}, 100},
	}
	for _, tc := range cases {
		if got := fdinfoUsage(tc.engines); got != tc.want {
			t.Errorf("%s: fdinfoUsage = %d; want %d", tc.name, got, tc.want)
		}
	}
}

func TestFallbackClientID(t *testing.T) {
	if got := fallbackClientID("1234", "57"); got != (1234<<32)|57 {
		t.Errorf("fallbackClientID = %d", got)
	}
	if got := fallbackClientID("self", "57"); got != 0 {
		t.Errorf("non-numeric pid should give 0, got %d", got)
	}
}

func TestClientKey(t *testing.T) {
	// A reported drm-client-id wins: every fd of one client maps to the same
	// key, so the sampler counts the client once no matter how many fds it holds.
	if key, ok := clientKey(20, "1122", "5"); !ok || key != 20 {
		t.Errorf("clientKey(20, ...) = %d, %v; want 20, true", key, ok)
	}
	if key, ok := clientKey(20, "1122", "6"); !ok || key != 20 {
		t.Errorf("second fd of same client = %d, %v; want same key 20, true", key, ok)
	}
	// Drivers without a client id fall back to the pid/fd composite.
	if key, ok := clientKey(0, "1234", "57"); !ok || key != (1234<<32)|57 {
		t.Errorf("clientKey(0, ...) = %d, %v; want pid/fd composite, true", key, ok)
	}
	if _, ok := clientKey(0, "self", "57"); ok {
		t.Errorf("clientKey(0, non-numeric pid) should not be ok")
	}
}

func TestCleanGpuName(t *testing.T) {
	cases := map[string]string{
		"NVIDIA Corporation GA104 [GeForce RTX 3070] (rev a1)":                         "GeForce RTX 3070",
		"Advanced Micro Devices, Inc. [AMD/ATI] Navi 31 [Radeon RX 7900 XTX] (rev c8)": "Radeon RX 7900 XTX",
		"Advanced Micro Devices, Inc. [AMD/ATI] Device 164e (rev c1)":                  "Device 164e",
		"Intel Corporation Raptor Lake-S [UHD Graphics 770]":                           "UHD 770",
		"Intel Raptor Lake-S GT1 [UHD Graphics 730]":                                   "UHD 730",
		"NVIDIA GeForce RTX 4080":                                                      "NVIDIA GeForce RTX 4080", // nvidia-smi style, no brackets
		"TU104 [GeForce RTX 2070]":                                                     "GeForce RTX 2070",
	}
	for in, want := range cases {
		if got := cleanGpuName(in); got != want {
			t.Errorf("cleanGpuName(%q) = %q; want %q", in, got, want)
		}
	}
}

func approx(got, want float64) bool {
	diff := got - want
	if diff < 0 {
		diff = -diff
	}
	return diff < 0.001
}

func TestNewGPUCollectorInitialization(t *testing.T) {
	g := NewGPUCollector()
	if g.fdClients == nil {
		t.Fatal("expected g.fdClients to be initialized, got nil")
	}
	if g.fdMisses == nil {
		t.Fatal("expected g.fdMisses to be initialized, got nil")
	}
	if g.fdDisabled == nil {
		t.Fatal("expected g.fdDisabled to be initialized, got nil")
	}

	// Verify sampleFdinfo does not panic with initialized state.
	dummyInfo := GPUInfo{
		Key:    "0000:00:02.0",
		Name:   "Intel UHD",
		Slot:   "0000:00:02.0",
		Type:   "generic",
		Driver: "i915",
	}
	usage, temp, state := g.sampleFdinfo(dummyInfo)
	if usage < 0 || usage > 100 {
		t.Errorf("unexpected usage %d", usage)
	}
	if temp < 0 {
		t.Errorf("unexpected temp %d", temp)
	}
	if state != GPUStateActive && state != GPUStateUnsupported {
		t.Errorf("unexpected state %q", state)
	}
}

func TestReadHwmonTemp(t *testing.T) {
	if got := readHwmonTemp(""); got != 0 {
		t.Errorf("readHwmonTemp(\"\") = %d; want 0", got)
	}

	tempDir := t.TempDir()
	path := filepath.Join(tempDir, "temp1_input")
	if err := os.WriteFile(path, []byte("45000\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	if got := readHwmonTemp(path); got != 45 {
		t.Errorf("readHwmonTemp(%q) = %d; want 45", path, got)
	}
}

func TestSetSelectedIndex(t *testing.T) {
	g := &GPUCollector{
		gpuList: []GPUInfo{
			{Slot: "0000:00:02.0", Name: "Intel iGPU"},
			{Slot: "0000:01:00.0", Name: "NVIDIA dGPU"},
		},
	}
	if !g.SetSelectedIndex(1) {
		t.Errorf("expected selection change to true")
	}
	if g.selectedIndex != 1 {
		t.Errorf("expected selectedIndex 1, got %d", g.selectedIndex)
	}
	// Redundant change should return false
	if g.SetSelectedIndex(1) {
		t.Errorf("expected redundant change to return false")
	}
}

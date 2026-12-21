package metrics

import (
	"bytes"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"

	"matus/internal/logger"
)

// GPU utilization sampling strategy by kernel driver:
//   - nvidia (proprietary): nvidia-smi query, skipped while the GPU is
//     runtime-suspended so an RTD3 dGPU is never woken just for metrics.
//   - amdgpu: sysfs gpu_busy_percent (exact, one file read; this attribute is
//     amdgpu-only — i915/xe/nouveau never had it).
//   - everything else (i915, xe, nouveau, ...): DRM fdinfo deltas from /proc,
//     the portable source used by intel_gpu_top and nvtop: every open DRM fd
//     reports cumulative engine counters (drm-engine-*/drm-cycles-*) and
//     utilization is the busy delta over the sample interval. Fds sharing one
//     file description (dup'd or fork-inherited copies) report identical
//     counters under one drm-client-id and would multiply busy time if counted
//     per fd, so samples are deduplicated by drm-client-id. Separate open()s
//     (card + renderD) are separate clients that count independently.

// GPUInfo describes a detected GPU device.
type GPUInfo struct {
	Key       string `json:"key"`    // Device key (PCI slot, e.g. "0000:01:00.0")
	Name      string `json:"name"`   // Human-readable clean name
	Slot      string `json:"slot"`   // PCI slot identifier (e.g. "0000:01:00.0")
	Type      string `json:"type"`   // "nvidia" | "generic"
	Driver    string `json:"driver"` // Kernel driver: amdgpu, i915, xe, nvidia, ...
	HwmonTemp string `json:"-"`      // sysfs hwmon temp*_input path if available
}

// Values for GPUData.State.
const (
	GPUStateActive      = "active"
	GPUStateSleeping    = "sleeping"    // PCI runtime-suspended; sampling deliberately skipped to avoid waking the device
	GPUStateUnsupported = "unsupported" // driver cannot report utilization
)

// gpuUnsupportedTicks is how many consecutive fdinfo samples without engine
// data downgrade a generic GPU to "unsupported" (driver without fdinfo stats).
const (
	gpuUnsupportedTicks    = 15
	fdinfoFullScanInterval = 10 * time.Second
	nvidiaMinInterval      = 2 * time.Second
)

// GPUData represents current GPU metrics and device list.
type GPUData struct {
	Type          string    `json:"type"` // "nvidia" | "generic" | "none"
	Available     bool      `json:"available"`
	State         string    `json:"state"` // GPUStateActive | GPUStateSleeping | GPUStateUnsupported
	Usage         int       `json:"usage"`
	Temp          int       `json:"temp"`
	Name          string    `json:"name"`
	List          []GPUInfo `json:"list"`
	SelectedIndex int       `json:"selectedIndex"`
}

// fdEngine holds one engine's cumulative counters of one DRM client fdinfo.
type fdEngine struct {
	busyCycles  uint64 // drm-cycles-<name>
	totalCycles uint64 // drm-total-cycles-<name>
	busyNs      uint64 // drm-engine-<name>
}

// fdClient tracks one DRM client (one drm-client-id, however many fds it holds)
// across samples.
type fdClient struct {
	slot     string
	engines  map[string]fdEngine
	lastSeen int
}

// GPUCollector probes and samples GPU utilization and temperature.
type GPUCollector struct {
	gpuList       []GPUInfo
	selectedIndex int
	hasNvidiaSmi  bool
	mu            sync.Mutex

	// fdinfo sampler state for non-amdgpu generic drivers.
	nodeToSlot     map[string]string    // /dev/dri node name -> PCI slot
	fdClients      map[uint64]*fdClient // drm-client-id (or pid/fd fallback) -> last cumulative counters
	fdWall         time.Time            // wall clock of the previous fdinfo tick (ns deltas)
	fdSlot         string               // PCI slot the fdinfo state belongs to; reset on switch
	fdTicks        int                  // total fdinfo samples taken
	fdMisses       map[string]int       // PCI slot -> consecutive samples without engine data
	fdDisabled     map[string]bool      // PCI slot -> sticky "cannot report" downgrade
	fdPids         []string             // cached DRM-holding PIDs for fast-path ticks
	fdLastFullScan time.Time            // wall clock of last full /proc scan
	fdBuf          [4096]byte           // reusable buffer for reading /proc/<pid>/fdinfo/<fd>

	// Cached hwmon paths and persistent sysfs FDs.
	hwmonPaths  map[string]string
	hwmonProbed map[string]bool
	busyFDs     map[string]*os.File
	tempFDs     map[string]*os.File
	sysfsBuf    [128]byte

	// Throttled async nvidia-smi cache.
	nvSlot     string
	nvUsage    int
	nvTemp     int
	nvLastPoll time.Time
	nvInFlight bool
}

// NewGPUCollector initializes GPU probing across installed PCI GPUs.
func NewGPUCollector() *GPUCollector {
	g := &GPUCollector{
		fdClients:   map[uint64]*fdClient{},
		fdMisses:    map[string]int{},
		fdDisabled:  map[string]bool{},
		hwmonPaths:  map[string]string{},
		hwmonProbed: map[string]bool{},
		busyFDs:     map[string]*os.File{},
		tempFDs:     map[string]*os.File{},
	}
	g.probe()
	return g
}

// Close releases persistent sysfs file descriptors held by GPUCollector.
func (g *GPUCollector) Close() {
	g.mu.Lock()
	defer g.mu.Unlock()
	for k, f := range g.busyFDs {
		if f != nil {
			_ = f.Close()
		}
		delete(g.busyFDs, k)
	}
	for k, f := range g.tempFDs {
		if f != nil {
			_ = f.Close()
		}
		delete(g.tempFDs, k)
	}
}

// SetSelectedIndex updates the active GPU index and reports whether it changed.
func (g *GPUCollector) SetSelectedIndex(index int) bool {
	g.mu.Lock()
	defer g.mu.Unlock()

	if len(g.gpuList) == 0 {
		return false
	}
	target := index
	if target < 0 {
		target = 0
	} else if target >= len(g.gpuList) {
		target = len(g.gpuList) - 1
	}

	if target == g.selectedIndex {
		return false
	}
	g.selectedIndex = target
	return true
}

// probe discovers GPUs by scanning PCI bus display-class devices (VGA/3D/display).
func (g *GPUCollector) probe() {
	g.hasNvidiaSmi = false
	if _, err := exec.LookPath("nvidia-smi"); err == nil {
		g.hasNvidiaSmi = true
	}

	var list []GPUInfo
	devices, _ := filepath.Glob("/sys/bus/pci/devices/*")
	for _, devPath := range devices {
		if class := readSysfsLine(filepath.Join(devPath, "class")); !strings.HasPrefix(class, "0x03") {
			continue
		}

		slot := filepath.Base(devPath)
		driver := ""
		if target, err := os.Readlink(filepath.Join(devPath, "driver")); err == nil {
			driver = filepath.Base(target)
		}
		gpuType := "generic"
		if driver == "nvidia" {
			gpuType = "nvidia"
		}

		list = append(list, GPUInfo{
			Key:       slot,
			Name:      resolveGenericGpuName(devPath, slot),
			Slot:      slot,
			Type:      gpuType,
			Driver:    driver,
			HwmonTemp: findHwmonTempPath(devPath, slot),
		})
	}
	sort.Slice(list, func(i, j int) bool { return list[i].Slot < list[j].Slot })

	g.gpuList = list
	g.nodeToSlot = mapDrmNodesToSlots()

	drivers := make([]string, len(list))
	for i, gpu := range list {
		drivers[i] = gpu.Driver
	}
	logger.Infof("Metrics", "GPU probe: %d device(s) [%s], nvidia-smi=%v", len(list), strings.Join(drivers, ", "), g.hasNvidiaSmi)
}

// Sample queries metrics for the selected GPU.
func (g *GPUCollector) Sample() GPUData {
	g.mu.Lock()
	defer g.mu.Unlock()

	if len(g.gpuList) == 0 {
		return GPUData{
			Type:      "none",
			Available: false,
			State:     GPUStateUnsupported,
			List:      []GPUInfo{},
		}
	}

	if g.selectedIndex >= len(g.gpuList) {
		g.selectedIndex = len(g.gpuList) - 1
	}
	selected := g.gpuList[g.selectedIndex]

	// A runtime-suspended GPU is deliberately not sampled
	if isPciSleeping(selected.Slot) {
		return g.data(selected, 0, 0, GPUStateSleeping)
	}

	var usage, temp int
	var state string
	switch {
	case selected.Type == "nvidia":
		usage, temp, state = g.sampleNvidia(selected)
	case selected.Driver == "amdgpu":
		usage, temp, state = g.sampleSysfsBusy(selected)
	default:
		usage, temp, state = g.sampleFdinfo(selected)
	}
	return g.data(selected, usage, temp, state)
}

func (g *GPUCollector) data(selected GPUInfo, usage, temp int, state string) GPUData {
	return GPUData{
		Type:          selected.Type,
		Available:     true,
		State:         state,
		Usage:         usage,
		Temp:          temp,
		Name:          selected.Name,
		List:          g.gpuList,
		SelectedIndex: g.selectedIndex,
	}
}

// sampleNvidia queries nvidia-smi for usage and temp targeting the PCI slot directly.
// Spawns are throttled to at most once per nvidiaMinInterval and run asynchronously
// so g.mu is never held across exec.Command.
func (g *GPUCollector) sampleNvidia(info GPUInfo) (int, int, string) {
	hwTemp := g.readCachedHwmonTemp(info.HwmonTemp)

	if !g.hasNvidiaSmi {
		return 0, hwTemp, GPUStateUnsupported
	}

	if g.nvSlot != info.Slot {
		g.nvSlot = info.Slot
		g.nvUsage = 0
		g.nvTemp = 0
		g.nvLastPoll = time.Time{}
	}

	if !g.nvInFlight && (g.nvLastPoll.IsZero() || time.Since(g.nvLastPoll) >= nvidiaMinInterval) {
		g.nvInFlight = true
		g.nvLastPoll = time.Now()
		slot := info.Slot
		go g.pollNvidiaAsync(slot)
	}

	temp := hwTemp
	if temp == 0 {
		temp = g.nvTemp
	}
	return g.nvUsage, temp, GPUStateActive
}

func (g *GPUCollector) pollNvidiaAsync(slot string) {
	out, err := exec.Command("nvidia-smi", "--id="+slot, "--query-gpu=utilization.gpu,temperature.gpu", "--format=csv,noheader,nounits").Output()

	g.mu.Lock()
	defer g.mu.Unlock()
	g.nvInFlight = false
	if g.nvSlot != slot {
		return
	}
	if err != nil || len(out) == 0 {
		return
	}
	parts := strings.Split(strings.TrimSpace(string(out)), ",")
	if len(parts) < 2 {
		return
	}
	g.nvUsage, _ = strconv.Atoi(strings.TrimSpace(parts[0]))
	g.nvTemp, _ = strconv.Atoi(strings.TrimSpace(parts[1]))
}

// sampleSysfsBusy reads gpu_busy_percent from the PCI device directory.
// /sys/class/drm/cardN/device is a symlink to the same directory, so no DRM
// card lookup is needed. gpu_busy_percent exists since kernel 4.19 only.
func (g *GPUCollector) sampleSysfsBusy(info GPUInfo) (int, int, string) {
	path := filepath.Join("/sys/bus/pci/devices", info.Slot, "gpu_busy_percent")
	fp := g.busyFDs[info.Slot]
	n, err := readFileAt0(&fp, path, g.sysfsBuf[:])
	g.busyFDs[info.Slot] = fp
	if err != nil {
		return 0, g.genericTemp(info), GPUStateUnsupported
	}

	pos := 0
	usage := 0
	if u, ok := scanNextUint(g.sysfsBuf[:n], &pos); ok {
		usage = int(u)
	}
	return usage, g.genericTemp(info), GPUStateActive
}

// sampleFdinfo computes utilization from DRM fdinfo deltas under /proc for
// drivers without a busy-percent sysfs file (i915, xe, nouveau, ...).
//
// Fds sharing one file description (dup'd or fork-inherited copies) report
// identical counters under one drm-client-id and would multiply busy time if
// counted per fd, so each client is counted once per tick: duplicate fds of
// the same client are skipped, and clients are keyed by drm-client-id.
// Separate open()s (cardN, renderDN) are separate clients that count
// independently.
func (g *GPUCollector) sampleFdinfo(info GPUInfo) (int, int, string) {
	if g.fdDisabled[info.Slot] {
		return 0, g.genericTemp(info), GPUStateUnsupported
	}

	// Client ids are per-device and fdWall only measures the interval since
	// the last sample of THIS device: switching GPUs must not diff against
	// the other device's clients or dilute the first delta over the time
	// spent sampling the previous one.
	if g.fdSlot != info.Slot {
		g.fdSlot = info.Slot
		g.fdClients = map[uint64]*fdClient{}
		g.fdWall = time.Time{}
		g.fdPids = nil
		g.fdLastFullScan = time.Time{}
	}

	now := time.Now()
	wallNs := uint64(0)
	if !g.fdWall.IsZero() {
		if d := now.Sub(g.fdWall); d > 0 {
			wallNs = uint64(d.Nanoseconds())
		}
	}
	g.fdWall = now
	g.fdTicks++

	busyPerEngine := map[string]float64{}
	seenClients := map[uint64]bool{} // drm-client-ids already counted this tick
	sawClientsForSlot := false
	sawEngines := false

	fullScan := g.fdLastFullScan.IsZero() || now.Sub(g.fdLastFullScan) >= fdinfoFullScanInterval
	var pidNames []string
	if fullScan {
		pids, err := os.ReadDir("/proc")
		if err != nil {
			return 0, g.genericTemp(info), GPUStateActive
		}
		pidNames = make([]string, 0, len(pids))
		for _, pid := range pids {
			if pid.IsDir() && isAllDigits(pid.Name()) {
				pidNames = append(pidNames, pid.Name())
			}
		}
		g.fdLastFullScan = now
		g.fdPids = g.fdPids[:0]
	} else {
		pidNames = g.fdPids
	}

	for _, pidName := range pidNames {
		fdDir := filepath.Join("/proc", pidName, "fd")
		fds, err := os.ReadDir(fdDir)
		if err != nil {
			continue // process exited or permission denied
		}
		pidHasDrm := false
		for _, fd := range fds {
			target, err := os.Readlink(filepath.Join(fdDir, fd.Name()))
			if err != nil {
				continue
			}
			node, ok := strings.CutPrefix(target, "/dev/dri/")
			if !ok || g.nodeToSlot[node] != info.Slot {
				continue
			}

			pidHasDrm = true
			sawClientsForSlot = true
			clientID, engines := parseFdinfoBuf(filepath.Join("/proc", pidName, "fdinfo", fd.Name()), g.fdBuf[:])
			if len(engines) == 0 {
				continue
			}
			sawEngines = true

			fdKey, ok := clientKey(clientID, pidName, fd.Name())
			if !ok {
				continue
			}
			if clientID != 0 {
				if seenClients[clientID] {
					continue // same client via another fd; counters already counted
				}
				seenClients[clientID] = true
			}

			if prev := g.fdClients[fdKey]; prev != nil && prev.slot == info.Slot {
				for name, cur := range engines {
					p, ok := prev.engines[name]
					if !ok {
						continue
					}
					if frac := engineFraction(p, cur, wallNs); frac > 0 {
						busyPerEngine[name] += frac
					}
				}
			}
			g.fdClients[fdKey] = &fdClient{slot: info.Slot, engines: engines, lastSeen: g.fdTicks}
		}
		if fullScan && pidHasDrm {
			g.fdPids = append(g.fdPids, pidName)
		}
	}

	// Prune clients gone for several ticks so client-id reuse can't leak.
	for id, client := range g.fdClients {
		if g.fdTicks-client.lastSeen > 5 {
			delete(g.fdClients, id)
		}
	}

	if sawEngines {
		g.fdMisses[info.Slot] = 0
	} else if sawClientsForSlot {
		// Only count consecutive misses toward downgrade if DRM clients exist
		// for this card but provide no engine statistics (incompatible driver).
		g.fdMisses[info.Slot]++
		if g.fdMisses[info.Slot] >= gpuUnsupportedTicks {
			g.fdDisabled[info.Slot] = true
			logger.Warnf("Metrics", "GPU %s (%s): no fdinfo engine data after %d samples with active clients, marking utilization unsupported", info.Slot, info.Driver, gpuUnsupportedTicks)
		}
	}

	return fdinfoUsage(busyPerEngine), g.genericTemp(info), GPUStateActive
}

// genericTemp reads the cached hwmon path, refreshing it at most once if it went stale.
func (g *GPUCollector) genericTemp(info GPUInfo) int {
	path, cached := g.hwmonPaths[info.Slot]
	if !cached {
		path = info.HwmonTemp
	}
	temp := g.readCachedHwmonTemp(path)
	if temp == 0 && !g.hwmonProbed[info.Slot] {
		g.hwmonProbed[info.Slot] = true
		resolved := findHwmonTempPath(filepath.Join("/sys/bus/pci/devices", info.Slot), info.Slot)
		g.hwmonPaths[info.Slot] = resolved
		if resolved != "" && resolved != path {
			temp = g.readCachedHwmonTemp(resolved)
		}
	}
	return temp
}

func (g *GPUCollector) readCachedHwmonTemp(path string) int {
	if path == "" {
		return 0
	}
	fp := g.tempFDs[path]
	n, err := readFileAt0(&fp, path, g.sysfsBuf[:64])
	g.tempFDs[path] = fp
	if err != nil {
		return 0
	}
	pos := 0
	milli, ok := scanNextUint(g.sysfsBuf[:n], &pos)
	if !ok {
		return 0
	}
	return int(milli / 1000)
}

// engineFraction converts one client-engine's counter deltas into a busy
// fraction of the sample interval.
func engineFraction(prev, cur fdEngine, wallNs uint64) float64 {
	if cur.totalCycles > prev.totalCycles && cur.busyCycles >= prev.busyCycles {
		return clampUnit(float64(cur.busyCycles-prev.busyCycles) / float64(cur.totalCycles-prev.totalCycles))
	}
	if wallNs > 0 && cur.busyNs >= prev.busyNs {
		return clampUnit(float64(cur.busyNs-prev.busyNs) / float64(wallNs))
	}
	return 0
}

func clampUnit(f float64) float64 {
	if f > 1 {
		return 1
	}
	return f
}

// fdinfoUsage collapses per-engine busy fractions into one percentage: engines
// are summed across clients (time-sliced sharing) then capped at 100%, and the
// busiest engine defines overall GPU utilization.
func fdinfoUsage(busyPerEngine map[string]float64) int {
	busiest := 0.0
	for _, frac := range busyPerEngine {
		if f := clampUnit(frac); f > busiest {
			busiest = f
		}
	}
	return int(busiest*100 + 0.5)
}

// parseFdinfo extracts the DRM client id and cumulative engine counters from a
// /proc/<pid>/fdinfo/<fd> file. Drivers only emit lines for engines the client
// has used; missing counters stay zero.
func parseFdinfo(path string) (uint64, map[string]fdEngine) {
	var buf [4096]byte
	return parseFdinfoBuf(path, buf[:])
}

func parseFdinfoBuf(path string, buf []byte) (uint64, map[string]fdEngine) {
	f, err := os.Open(path)
	if err != nil {
		return 0, nil
	}
	n, err := f.Read(buf)
	_ = f.Close()
	if n <= 0 && err != nil {
		return 0, nil
	}

	var clientID uint64
	engines := map[string]fdEngine{}
	data := buf[:n]
	for len(data) > 0 {
		lineEnd := bytes.IndexByte(data, '\n')
		var line []byte
		if lineEnd >= 0 {
			line = data[:lineEnd]
			data = data[lineEnd+1:]
		} else {
			line = data
			data = nil
		}

		key, value, found := bytes.Cut(line, []byte{':'})
		if !found {
			continue
		}
		key = bytes.TrimRight(key, " \t")
		switch {
		case bytes.Equal(key, []byte("drm-client-id")):
			clientID = parseU64Bytes(value)
		case bytes.HasPrefix(key, []byte("drm-engine-capacity-")):
			// Capacity describes engine instance count, not runtime statistics.
			continue
		case bytes.HasPrefix(key, []byte("drm-total-cycles-")):
			name := string(bytes.TrimPrefix(key, []byte("drm-total-cycles-")))
			e := engines[name]
			e.totalCycles = parseU64Bytes(value)
			engines[name] = e
		case bytes.HasPrefix(key, []byte("drm-cycles-")):
			name := string(bytes.TrimPrefix(key, []byte("drm-cycles-")))
			e := engines[name]
			e.busyCycles = parseU64Bytes(value)
			engines[name] = e
		case bytes.HasPrefix(key, []byte("drm-engine-")):
			name := string(bytes.TrimPrefix(key, []byte("drm-engine-")))
			e := engines[name]
			e.busyNs = parseU64Bytes(value)
			engines[name] = e
		}
	}
	return clientID, engines
}

func parseU64Bytes(b []byte) uint64 {
	pos := 0
	v, _ := scanNextUint(b, &pos)
	return v
}

// clientKey picks the stable per-tick identity of one fdinfo file: the
// drm-client-id when the driver reports one (all fds of a client share it),
// else a pid/fd composite. ok is false when neither is available.
func clientKey(clientID uint64, pidName, fdName string) (uint64, bool) {
	if clientID != 0 {
		return clientID, true
	}
	key := fallbackClientID(pidName, fdName)
	return key, key != 0
}

func fallbackClientID(pidName, fdName string) uint64 {
	pid, err1 := strconv.ParseUint(pidName, 10, 32)
	fd, err2 := strconv.ParseUint(fdName, 10, 32)
	if err1 != nil || err2 != nil {
		return 0
	}
	return pid<<32 | fd
}

// mapDrmNodesToSlots links /dev/dri node names (cardN, renderDNNN) to the PCI
// slot of their backing device so fdinfo fds can be attributed to a GPU.
func mapDrmNodesToSlots() map[string]string {
	nodes := map[string]string{}
	links, _ := filepath.Glob("/sys/class/drm/*")
	for _, link := range links {
		name := filepath.Base(link)
		if !isDrmNodeName(name) {
			continue
		}
		target, err := os.Readlink(filepath.Join(link, "device"))
		if err != nil {
			continue
		}
		slot := filepath.Base(target)
		if !strings.Contains(slot, ":") {
			continue // non-PCI device (simpledrm and other virtual cards)
		}
		nodes[name] = slot
	}
	return nodes
}

func isDrmNodeName(name string) bool {
	for _, prefix := range []string{"card", "renderD"} {
		if rest, ok := strings.CutPrefix(name, prefix); ok && isAllDigits(rest) {
			return true
		}
	}
	return false
}

func isAllDigits(s string) bool {
	if s == "" {
		return false
	}
	for _, r := range s {
		if r < '0' || r > '9' {
			return false
		}
	}
	return true
}

func readSysfsLine(path string) string {
	data, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	return strings.TrimSpace(string(data))
}

// cleanGpuName turns lspci device names into compact marketing names:
// "NVIDIA Corporation GA104 [GeForce RTX 3070] (rev a1)" -> "GeForce RTX 3070".
func cleanGpuName(raw string) string {
	cleaned := strings.TrimSpace(raw)

	// Prefer the bracketed marketing name lspci puts after the chip code
	if start, end := strings.LastIndex(cleaned, "["), strings.LastIndex(cleaned, "]"); start >= 0 && end > start {
		bracketed := cleaned[start+1 : end]
		if bracketed != "AMD/ATI" {
			cleaned = bracketed
		} else {
			cleaned = strings.TrimSpace(cleaned[:start] + cleaned[end+1:])
		}
	}

	// Strip common lspci vendor prefixes if still present.
	for _, prefix := range []string{"NVIDIA Corporation", "Advanced Micro Devices, Inc. [AMD/ATI]", "Advanced Micro Devices, Inc.", "Intel Corporation", "Intel"} {
		if rest, ok := strings.CutPrefix(cleaned, prefix); ok {
			cleaned = strings.TrimSpace(rest)
			break
		}
	}

	// Drop silicon revision suffix and trademark markers.
	if idx := strings.Index(cleaned, "(rev"); idx > 0 {
		cleaned = strings.TrimSpace(cleaned[:idx])
	}
	for _, r := range []string{"(R)", "(TM)", "(r)", "(tm)", "Graphics"} {
		cleaned = strings.ReplaceAll(cleaned, r, "")
	}
	return strings.Join(strings.Fields(cleaned), " ")
}

// resolveGenericGpuName attempts to extract the model name from sysfs or lspci.
func resolveGenericGpuName(devicePath, slot string) string {
	// Try lspci if available
	if lspciPath, err := exec.LookPath("lspci"); err == nil && slot != "" {
		out, err := exec.Command(lspciPath, "-s", slot).Output()
		if err == nil && len(out) > 0 {
			line := strings.TrimSpace(string(out))
			colonIdx := strings.LastIndex(line, ":")
			if colonIdx >= 0 {
				if name := cleanGpuName(line[colonIdx+1:]); name != "" {
					return name
				}
			}
		}
	}

	// Fallback to vendor / device info
	vendor := readSysfsLine(filepath.Join(devicePath, "vendor"))
	switch vendor {
	case "0x1002":
		return "AMD Radeon GPU"
	case "0x8086":
		return "Intel Graphics"
	case "0x10de":
		return "NVIDIA GPU"
	default:
		return "Integrated GPU"
	}
}

// findHwmonTempPath scans for a sysfs hwmon temp1_input path matching a DRM device or PCI slot.
func findHwmonTempPath(devicePath, slot string) string {
	if devicePath != "" {
		matches, _ := filepath.Glob(filepath.Join(devicePath, "hwmon", "hwmon*", "temp1_input"))
		if len(matches) > 0 {
			return matches[0]
		}
	}
	if slot != "" {
		pciHwmon, _ := filepath.Glob(filepath.Join("/sys/bus/pci/devices", slot, "hwmon", "hwmon*", "temp1_input"))
		if len(pciHwmon) > 0 {
			return pciHwmon[0]
		}
		matches, _ := filepath.Glob("/sys/class/hwmon/hwmon*")
		for _, hPath := range matches {
			link, err := os.Readlink(hPath)
			if err == nil && strings.Contains(link, slot) {
				tempInput := filepath.Join(hPath, "temp1_input")
				if _, err := os.Stat(tempInput); err == nil {
					return tempInput
				}
			}
		}
	}
	return ""
}

// isPciSleeping returns true if the PCI device is in D3hot, D3cold, or suspended power state.
func isPciSleeping(slot string) bool {
	if slot == "" {
		return false
	}
	pciDir := filepath.Join("/sys/bus/pci/devices", slot)
	if pState := readSysfsLine(filepath.Join(pciDir, "power_state")); pState != "" {
		if strings.EqualFold(pState, "D3cold") || strings.EqualFold(pState, "D3hot") {
			return true
		}
	}
	if rState := readSysfsLine(filepath.Join(pciDir, "power", "runtime_status")); rState != "" {
		if strings.EqualFold(rState, "suspended") {
			return true
		}
	}
	return false
}

func readHwmonTemp(path string) int {
	if path == "" {
		return 0
	}
	data, err := os.ReadFile(path)
	if err != nil {
		return 0
	}
	pos := 0
	milli, ok := scanNextUint(data, &pos)
	if !ok {
		return 0
	}
	return int(milli / 1000)
}

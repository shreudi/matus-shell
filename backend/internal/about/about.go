package about

import (
	"context"
	"fmt"
	"math"
	"os"
	"os/exec"
	"runtime/debug"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"

	"golang.org/x/sys/unix"

	"matus/internal/cli/dots"
	"matus/internal/cli/hostenv"
)

const (
	DefaultShellRepoURL = "https://github.com/shreudi/matus-shell.git"

	remoteCheckTimeout = 3 * time.Second
	cmdTimeout         = 2 * time.Second

	statusUpToDate = "up_to_date"
	statusOutdated = "outdated"
	statusUnknown  = "unknown"
	statusNotFound = "not_found"
)

// Config supplies build-time metadata shared between the CLI and daemon server.
type Config struct {
	Version           string
	Commit            string
	InstallMethod     string
	MatusShellRepoURL string
	IsNixInstall      bool
}

// Info is the JSON payload returned by `matus version --json` and IPC `about_info`.
type Info struct {
	CheckedRemote bool         `json:"checkedRemote"`
	CheckedAt     string       `json:"checkedAt"`
	System        SystemInfo   `json:"system"`
	Hardware      HardwareInfo `json:"hardware"`
	Software      SoftwareInfo `json:"software"`
}

// SystemInfo holds host OS, kernel, and firmware details.
type SystemInfo struct {
	Hostname      string `json:"hostname"`
	Device        string `json:"device"`
	Distro        string `json:"distro"`
	DistroID      string `json:"distroId"`
	DistroHomeURL string `json:"distroHomeUrl"`
	DistroDocsURL string `json:"distroDocsUrl"`
	DistroBugsURL string `json:"distroBugsUrl"`
	Kernel        string `json:"kernel"`
	Firmware      string `json:"firmware"`
}

// HardwareInfo holds CPU, GPU, memory, and root filesystem capacity details.
type HardwareInfo struct {
	CPU              string   `json:"cpu"`
	GPUs             []string `json:"gpus"`
	MemoryTotalMB    int64    `json:"memoryTotalMb"`
	MemoryFormatted  string   `json:"memoryFormatted"`
	StorageUsedGB    float64  `json:"storageUsedGb"`
	StorageTotalGB   float64  `json:"storageTotalGb"`
	StorageFormatted string   `json:"storageFormatted"`
}

// SoftwareInfo holds Matushell, dots, and core dependency version details.
type SoftwareInfo struct {
	MatusVersion string           `json:"matusVersion"`
	Shell        ShellInfo        `json:"shell"`
	Dots         DotsInfo         `json:"dots"`
	Dependencies []DependencyInfo `json:"dependencies"`
}

// ShellInfo describes the installed matus-shell build and update state.
type ShellInfo struct {
	InstallMethod  string `json:"installMethod"`
	PackageName    string `json:"packageName"`
	PackageVersion string `json:"packageVersion"`
	LocalCommit    string `json:"localCommit"`
	RemoteCommit   string `json:"remoteCommit"`
	Dirty          bool   `json:"dirty"`
	Status         string `json:"status"`
	DisplayLine    string `json:"displayLine"`
}

// DotsInfo describes the local matus-dots checkout and update state.
type DotsInfo struct {
	Found        bool   `json:"found"`
	LocalCommit  string `json:"localCommit"`
	RemoteCommit string `json:"remoteCommit"`
	Status       string `json:"status"`
	DisplayLine  string `json:"displayLine"`
}

// DependencyInfo holds the detected version string for one required tool.
type DependencyInfo struct {
	Name    string `json:"name"`
	Binary  string `json:"binary"`
	Version string `json:"version"`
}

type depSpec struct {
	name string
	bin  string
	args []string
}

var coreDeps = []depSpec{
	{name: "Quickshell", bin: "qs", args: []string{"--version"}},
	{name: "Hyprland", bin: "hyprctl", args: []string{"version"}},
	{name: "Matugen", bin: "matugen", args: []string{"--version"}},
	{name: "skwd-walld", bin: "skwd-walld", args: []string{"--version"}},
}

// Collect gathers system, hardware, and software information. When checkRemote
// is true, shell and dots remote commit checks run concurrently with a bounded
// timeout.
func Collect(ctx context.Context, cfg Config, checkRemote bool) Info {
	if ctx == nil {
		ctx = context.Background()
	}

	var (
		sysInfo  SystemInfo
		hwInfo   HardwareInfo
		softInfo SoftwareInfo
		wg       sync.WaitGroup
	)

	wg.Add(3)
	go func() {
		defer wg.Done()
		sysInfo = collectSystem()
	}()
	go func() {
		defer wg.Done()
		hwInfo = collectHardware(ctx)
	}()
	go func() {
		defer wg.Done()
		softInfo = collectSoftware(ctx, cfg, checkRemote)
	}()
	wg.Wait()

	info := Info{
		CheckedRemote: checkRemote,
		System:        sysInfo,
		Hardware:      hwInfo,
		Software:      softInfo,
	}
	if checkRemote {
		info.CheckedAt = time.Now().UTC().Format(time.RFC3339)
	}
	return info
}

// PrintVersion prints the plain-text `matus version` output matching the legacy format.
func PrintVersion(cfg Config) {
	soft := collectSoftware(context.Background(), cfg, true)
	fmt.Printf("matus %s\n", soft.MatusVersion)
	fmt.Println(soft.Shell.DisplayLine)
	fmt.Println(soft.Dots.DisplayLine)
	for _, dep := range soft.Dependencies {
		fmt.Println(dep.Version)
	}
}

func collectSoftware(ctx context.Context, cfg Config, checkRemote bool) SoftwareInfo {
	remoteCtx, cancel := context.WithTimeout(ctx, remoteCheckTimeout)
	defer cancel()

	var (
		shell ShellInfo
		dotsI DotsInfo
		deps  = make([]DependencyInfo, len(coreDeps))
		wg    sync.WaitGroup
	)

	wg.Add(2 + len(coreDeps))
	go func() {
		defer wg.Done()
		shell = collectShellInfo(remoteCtx, cfg, checkRemote)
	}()
	go func() {
		defer wg.Done()
		dotsI = collectDotsInfo(remoteCtx, checkRemote)
	}()
	for i, spec := range coreDeps {
		go func(idx int, s depSpec) {
			defer wg.Done()
			deps[idx] = DependencyInfo{
				Name:    s.name,
				Binary:  s.bin,
				Version: depVersion(ctx, s.bin, s.args...),
			}
		}(i, spec)
	}
	wg.Wait()

	return SoftwareInfo{
		MatusVersion: cfg.Version,
		Shell:        shell,
		Dots:         dotsI,
		Dependencies: deps,
	}
}

func collectShellInfo(ctx context.Context, cfg Config, checkRemote bool) ShellInfo {
	isNix := cfg.IsNixInstall || cfg.InstallMethod == "nix"
	var pkgName, pkgVer string
	if !isNix {
		pkgName, pkgVer = hostenv.Detect().MatusPackage()
	}

	rawLocal := resolveLocalCommit(cfg.Commit)
	dirty := strings.HasSuffix(rawLocal, "-dirty")
	cleanLocal := strings.TrimSuffix(rawLocal, "-dirty")

	var remoteRev string
	if checkRemote && cleanLocal != "" && cleanLocal != "unstable" {
		repoURL := cfg.MatusShellRepoURL
		if repoURL == "" {
			repoURL = DefaultShellRepoURL
		}
		remoteRev = dots.GitRemoteHeadRevContext(ctx, "", repoURL)
	}

	method := resolveInstallMethod(isNix, cfg.InstallMethod, pkgName)
	return ShellInfo{
		InstallMethod:  method,
		PackageName:    pkgName,
		PackageVersion: pkgVer,
		LocalCommit:    cleanLocal,
		RemoteCommit:   remoteRev,
		Dirty:          dirty,
		Status:         CommitStatus(rawLocal, remoteRev),
		DisplayLine:    FormatShellStatusLine(isNix, pkgName, pkgVer, cfg.Version, rawLocal, remoteRev),
	}
}

func resolveInstallMethod(isNix bool, configured, pkgName string) string {
	if isNix {
		return "nix"
	}
	if configured != "" {
		return configured
	}
	if pkgName != "" {
		return "pacman"
	}
	return "source"
}

func collectDotsInfo(ctx context.Context, checkRemote bool) DotsInfo {
	dir, _, err := dots.ResolveDotsDir("", false)
	var localRev string
	if err == nil {
		localRev = dots.GitHeadRev(dir)
	}
	if localRev == "" {
		localRev = dots.LoadState().LastRev
	}
	if localRev == "" {
		return DotsInfo{
			Found:       false,
			Status:      statusNotFound,
			DisplayLine: "matus-dots not found",
		}
	}

	var remoteRev string
	if checkRemote {
		remoteRev = dots.GitRemoteHeadRevContext(ctx, dir, dots.DefaultRepoURL)
	}
	return DotsInfo{
		Found:        true,
		LocalCommit:  localRev,
		RemoteCommit: remoteRev,
		Status:       CommitStatus(localRev, remoteRev),
		DisplayLine:  FormatDotsStatusLine(localRev, remoteRev),
	}
}

func collectSystem() SystemInfo {
	info := SystemInfo{}
	if host, err := os.Hostname(); err == nil {
		info.Hostname = host
	}

	info.Device = FormatDevice(
		readTrimmed("/sys/class/dmi/id/product_name"),
		readTrimmed("/sys/class/dmi/id/sys_vendor"),
		readTrimmed("/sys/class/dmi/id/board_vendor"),
		readTrimmed("/sys/class/dmi/id/board_name"),
	)
	info.Firmware = CleanDMIValue(readTrimmed("/sys/class/dmi/id/bios_version"))

	if data, err := os.ReadFile("/etc/os-release"); err == nil {
		osRel := hostenv.ParseOSRelease(string(data))
		info.Distro = osRel["PRETTY_NAME"]
		if info.Distro == "" {
			info.Distro = osRel["NAME"]
		}
		if info.Distro == "" {
			info.Distro = osRel["ID"]
		}
		info.DistroID = osRel["ID"]
		info.DistroHomeURL = osRel["HOME_URL"]
		info.DistroDocsURL = osRel["DOCUMENTATION_URL"]
		info.DistroBugsURL = osRel["BUG_REPORT_URL"]
	}

	info.Kernel = readKernelRelease()
	return info
}

func collectHardware(ctx context.Context) HardwareInfo {
	info := HardwareInfo{
		GPUs: []string{},
	}

	if data, err := os.ReadFile("/proc/cpuinfo"); err == nil {
		info.CPU = ParseCPUInfo(string(data))
	}

	if out, err := runCmdTimeout(ctx, cmdTimeout, "lspci"); err == nil {
		info.GPUs = ParseLspciGPUs(string(out))
	}

	if data, err := os.ReadFile("/proc/meminfo"); err == nil {
		totalKiB := ParseMeminfoTotalKiB(string(data))
		info.MemoryTotalMB, info.MemoryFormatted = FormatMemory(totalKiB)
	}

	var st syscall.Statfs_t
	if err := syscall.Statfs("/", &st); err == nil && st.Bsize > 0 {
		totalBytes := st.Blocks * uint64(st.Bsize)
		freeBytes := st.Bfree * uint64(st.Bsize)
		info.StorageUsedGB, info.StorageTotalGB, info.StorageFormatted = FormatStorage(totalBytes, freeBytes)
	}

	return info
}

func readTrimmed(path string) string {
	data, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	return strings.TrimSpace(string(data))
}

func readKernelRelease() string {
	var uts unix.Utsname
	if err := unix.Uname(&uts); err == nil {
		if rel := strings.TrimSpace(unix.ByteSliceToString(uts.Release[:])); rel != "" {
			return rel
		}
	}
	return readTrimmed("/proc/sys/kernel/osrelease")
}

func runCmdTimeout(ctx context.Context, timeout time.Duration, name string, args ...string) ([]byte, error) {
	cctx, cancel := context.WithTimeout(ctx, timeout)
	defer cancel()
	return exec.CommandContext(cctx, name, args...).Output()
}

func depVersion(ctx context.Context, bin string, args ...string) string {
	out, err := runCmdTimeout(ctx, cmdTimeout, bin, args...)
	if err != nil {
		return bin + " not found"
	}
	f := strings.Fields(strings.SplitN(string(out), "\n", 2)[0])
	if len(f) < 2 {
		return strings.TrimSpace(string(out))
	}
	return f[0] + " " + f[1]
}

// CleanDMIValue returns val trimmed, or "" when it is a generic OEM placeholder.
func CleanDMIValue(val string) string {
	v := strings.TrimSpace(val)
	if v == "" {
		return ""
	}
	switch strings.ToLower(v) {
	case "to be filled by o.e.m.",
		"default string",
		"system product name",
		"system manufacturer",
		"base board product name",
		"base board manufacturer",
		"not specified",
		"unknown",
		"none",
		"n/a",
		"oem",
		"chassis",
		"invalid",
		"0123456789":
		return ""
	}
	return v
}

// FormatDevice combines DMI product/vendor strings, falling back to board fields
// and omitting generic OEM placeholder values.
func FormatDevice(productName, sysVendor, boardVendor, boardName string) string {
	if s := joinVendorAndModel(CleanDMIValue(sysVendor), CleanDMIValue(productName)); s != "" {
		return s
	}
	return joinVendorAndModel(CleanDMIValue(boardVendor), CleanDMIValue(boardName))
}

func joinVendorAndModel(vendor, model string) string {
	if model == "" {
		return vendor
	}
	if vendor == "" {
		return model
	}
	if strings.HasPrefix(strings.ToLower(model), strings.ToLower(vendor)) {
		return model
	}
	return vendor + " " + model
}

// ParseCPUInfo extracts CPU model name and logical thread count from /proc/cpuinfo.
func ParseCPUInfo(content string) string {
	var (
		model   string
		threads int
	)
	for _, line := range strings.Split(content, "\n") {
		key, val, ok := strings.Cut(line, ":")
		if !ok {
			continue
		}
		key = strings.TrimSpace(key)
		val = strings.Join(strings.Fields(val), " ")
		switch key {
		case "processor":
			threads++
		case "model name", "Processor", "Hardware", "Model":
			if model == "" && val != "" {
				model = val
			}
		}
	}
	if model == "" {
		return ""
	}
	if threads == 1 {
		return fmt.Sprintf("%s (1 thread)", model)
	}
	if threads > 1 {
		return fmt.Sprintf("%s (%d threads)", model, threads)
	}
	return model
}

// ParseLspciGPUs extracts cleaned GPU model names from `lspci` output.
// It always returns a non-nil slice.
func ParseLspciGPUs(output string) []string {
	gpus := []string{}
	for _, line := range strings.Split(output, "\n") {
		lower := strings.ToLower(line)
		if !strings.Contains(lower, "vga compatible controller") &&
			!strings.Contains(lower, "3d controller") &&
			!strings.Contains(lower, "display controller") {
			continue
		}
		// Format: "01:00.0 VGA compatible controller: NVIDIA Corporation ..."
		_, desc, ok := strings.Cut(line, ": ")
		if !ok {
			continue
		}
		if cleaned := CleanGPUName(desc); cleaned != "" {
			gpus = append(gpus, cleaned)
		}
	}
	return gpus
}

// CleanGPUName normalizes a raw lspci GPU description into a concise display name.
func CleanGPUName(raw string) string {
	s := strings.TrimSpace(raw)
	if s == "" {
		return ""
	}
	// Strip trailing "(rev xx)".
	if idx := strings.LastIndex(s, " (rev "); idx != -1 && strings.HasSuffix(s, ")") {
		s = strings.TrimSpace(s[:idx])
	}

	vendor := shortGPUVendor(s)

	// Extract the last meaningful bracketed marketing name (skipping [AMD/ATI]).
	var model string
	search := s
	for {
		end := strings.LastIndex(search, "]")
		if end == -1 {
			break
		}
		start := strings.LastIndex(search[:end], "[")
		if start == -1 {
			break
		}
		cand := strings.TrimSpace(search[start+1 : end])
		if cand != "" && !strings.EqualFold(cand, "AMD/ATI") {
			model = cand
			break
		}
		search = search[:start]
	}

	if model != "" {
		if vendor == "" || strings.HasPrefix(strings.ToLower(model), strings.ToLower(vendor)) {
			return model
		}
		return vendor + " " + model
	}

	// Fallback when no bracketed marketing name exists: simplify known vendor prefix.
	if vendor != "" {
		for _, prefix := range []string{
			"Advanced Micro Devices, Inc. [AMD/ATI]",
			"Advanced Micro Devices, Inc.",
			"NVIDIA Corporation",
			"Intel Corporation",
		} {
			if strings.HasPrefix(s, prefix) {
				rest := strings.TrimSpace(strings.TrimPrefix(s, prefix))
				if rest == "" {
					return vendor
				}
				return vendor + " " + rest
			}
		}
	}
	return strings.Join(strings.Fields(s), " ")
}

func shortGPUVendor(s string) string {
	lower := strings.ToLower(s)
	switch {
	case strings.Contains(lower, "nvidia"):
		return "NVIDIA"
	case strings.Contains(lower, "advanced micro devices"), strings.Contains(lower, "amd/ati"):
		return "AMD"
	case strings.Contains(lower, "intel"):
		return "Intel"
	default:
		return ""
	}
}

// ParseMeminfoTotalKiB parses MemTotal (in KiB) from /proc/meminfo content.
func ParseMeminfoTotalKiB(content string) int64 {
	for _, line := range strings.Split(content, "\n") {
		if !strings.HasPrefix(line, "MemTotal:") {
			continue
		}
		fields := strings.Fields(line)
		if len(fields) < 2 {
			return 0
		}
		val, err := strconv.ParseInt(fields[1], 10, 64)
		if err != nil || val < 0 {
			return 0
		}
		return val
	}
	return 0
}

// FormatMemory converts MemTotal KiB into MiB and a GiB display string.
func FormatMemory(totalKiB int64) (totalMB int64, formatted string) {
	if totalKiB <= 0 {
		return 0, ""
	}
	totalMB = totalKiB / 1024
	gib := float64(totalKiB) / (1024 * 1024)
	return totalMB, fmt.Sprintf("%.1f GiB", gib)
}

// FormatStorage converts total and free filesystem bytes into GiB values
// rounded to 1 decimal place and a formatted "used / total GiB" string.
func FormatStorage(totalBytes, freeBytes uint64) (usedGB, totalGB float64, formatted string) {
	if totalBytes == 0 {
		return 0, 0, ""
	}
	var usedBytes uint64
	if totalBytes > freeBytes {
		usedBytes = totalBytes - freeBytes
	}
	const gib = 1024 * 1024 * 1024
	usedGB = math.Round((float64(usedBytes)/gib)*10) / 10
	totalGB = math.Round((float64(totalBytes)/gib)*10) / 10
	formatted = fmt.Sprintf("%.1f / %.1f GiB", usedGB, totalGB)
	return usedGB, totalGB, formatted
}

// ShortRev truncates a commit hash to 7 characters.
func ShortRev(rev string) string {
	if len(rev) > 7 {
		return rev[:7]
	}
	return rev
}

// DisplayShortCommit shortens a commit hash while preserving a trailing "-dirty".
func DisplayShortCommit(rev string) string {
	if rev == "" {
		return ""
	}
	if strings.HasSuffix(rev, "-dirty") {
		return ShortRev(strings.TrimSuffix(rev, "-dirty")) + "-dirty"
	}
	return ShortRev(rev)
}

// CommitStatus returns "up_to_date", "outdated", or "unknown".
func CommitStatus(localCommit, remoteRev string) string {
	if remoteRev == "" {
		return statusUnknown
	}
	cleanLocal := strings.TrimSuffix(localCommit, "-dirty")
	if cleanLocal == "" || cleanLocal == "unstable" {
		return statusUnknown
	}
	localShort := ShortRev(cleanLocal)
	remoteShort := ShortRev(remoteRev)
	if localShort == remoteShort || strings.HasPrefix(remoteRev, cleanLocal) || strings.HasPrefix(cleanLocal, remoteRev) {
		return statusUpToDate
	}
	return statusOutdated
}

// CommitStatusSuffix formats the trailing status suffix used in plain-text output.
func CommitStatusSuffix(localCommit, remoteRev string) string {
	switch CommitStatus(localCommit, remoteRev) {
	case statusUpToDate:
		return " (up to date)"
	case statusOutdated:
		return fmt.Sprintf(" (outdated, latest %s)", ShortRev(remoteRev))
	default:
		return ""
	}
}

// FormatDotsStatusLine formats the plain-text matus-dots status line.
func FormatDotsStatusLine(localRev, remoteRev string) string {
	return fmt.Sprintf("matus-dots %s%s", ShortRev(localRev), CommitStatusSuffix(localRev, remoteRev))
}

// FormatShellStatusLine formats the plain-text matus-shell status line.
func FormatShellStatusLine(isNix bool, pkgName, pkgVer, buildVer, localCommit, remoteRev string) string {
	suffix := CommitStatusSuffix(localCommit, remoteRev)
	if isNix {
		rev := DisplayShortCommit(localCommit)
		if rev == "" {
			if buildVer != "" && buildVer != "unstable" {
				rev = buildVer
			} else {
				rev = "unstable"
			}
		}
		return fmt.Sprintf("matus-shell nix %s%s", rev, suffix)
	}
	if pkgName != "" {
		if pkgVer != "" {
			return fmt.Sprintf("matus-shell %s %s%s", pkgName, pkgVer, suffix)
		}
		return fmt.Sprintf("matus-shell %s%s", pkgName, suffix)
	}
	if localCommit == "" {
		return "matus-shell source/local"
	}
	return fmt.Sprintf("matus-shell source/local %s%s", DisplayShortCommit(localCommit), suffix)
}

func resolveLocalCommit(buildCommit string) string {
	if buildCommit != "" {
		return buildCommit
	}
	info, ok := debug.ReadBuildInfo()
	if !ok {
		return ""
	}
	var rev string
	var modified bool
	for _, s := range info.Settings {
		switch s.Key {
		case "vcs.revision":
			rev = strings.TrimSpace(s.Value)
		case "vcs.modified":
			modified = s.Value == "true"
		}
	}
	if rev == "" {
		return ""
	}
	if modified {
		return rev + "-dirty"
	}
	return rev
}

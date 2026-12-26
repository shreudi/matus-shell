package about

import (
	"context"
	"encoding/json"
	"slices"
	"testing"
)

func TestFormatDotsStatusLine(t *testing.T) {
	tests := []struct {
		name   string
		local  string
		remote string
		want   string
	}{
		{name: "offline omits status", local: "3d25a8a1234", remote: "", want: "matus-dots 3d25a8a"},
		{name: "matching commit is up to date", local: "3d25a8a1234", remote: "3d25a8a1234", want: "matus-dots 3d25a8a (up to date)"},
		{name: "different commit is outdated", local: "3d25a8a1234", remote: "9f8e7d65432", want: "matus-dots 3d25a8a (outdated, latest 9f8e7d6)"},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := FormatDotsStatusLine(tc.local, tc.remote); got != tc.want {
				t.Errorf("FormatDotsStatusLine(%q, %q) = %q, want %q", tc.local, tc.remote, got, tc.want)
			}
		})
	}
}

func TestFormatShellStatusLine(t *testing.T) {
	tests := []struct {
		name        string
		isNix       bool
		pkgName     string
		pkgVer      string
		buildVer    string
		localCommit string
		remoteRev   string
		want        string
	}{
		{
			name:        "nix up to date",
			isNix:       true,
			buildVer:    "1fc625a",
			localCommit: "1fc625a987654321",
			remoteRev:   "1fc625a987654321",
			want:        "matus-shell nix 1fc625a (up to date)",
		},
		{
			name:        "nix outdated",
			isNix:       true,
			buildVer:    "1fc625a",
			localCommit: "1fc625a987654321",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell nix 1fc625a (outdated, latest 9f8e7d6)",
		},
		{
			name:        "nix offline",
			isNix:       true,
			buildVer:    "1fc625a",
			localCommit: "1fc625a987654321",
			remoteRev:   "",
			want:        "matus-shell nix 1fc625a",
		},
		{
			name:        "nix unstable no commit",
			isNix:       true,
			buildVer:    "unstable",
			localCommit: "",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell nix unstable",
		},
		{
			name:        "nix dirty up to date",
			isNix:       true,
			buildVer:    "1fc625a-dirty",
			localCommit: "1fc625a987654321-dirty",
			remoteRev:   "1fc625a987654321",
			want:        "matus-shell nix 1fc625a-dirty (up to date)",
		},
		{
			name:        "nix dirty outdated",
			isNix:       true,
			buildVer:    "1fc625a-dirty",
			localCommit: "1fc625a987654321-dirty",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell nix 1fc625a-dirty (outdated, latest 9f8e7d6)",
		},
		{
			name:        "arch up to date",
			isNix:       false,
			pkgName:     "matus-shell-git",
			pkgVer:      "r23.1fc625a-1",
			localCommit: "1fc625a987654321",
			remoteRev:   "1fc625a987654321",
			want:        "matus-shell matus-shell-git r23.1fc625a-1 (up to date)",
		},
		{
			name:        "arch outdated",
			isNix:       false,
			pkgName:     "matus-shell-git",
			pkgVer:      "r23.1fc625a-1",
			localCommit: "1fc625a987654321",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell matus-shell-git r23.1fc625a-1 (outdated, latest 9f8e7d6)",
		},
		{
			name:        "arch offline",
			isNix:       false,
			pkgName:     "matus-shell",
			pkgVer:      "1.0.0-1",
			localCommit: "1fc625a987654321",
			remoteRev:   "",
			want:        "matus-shell matus-shell 1.0.0-1",
		},
		{
			name:        "arch no commit",
			isNix:       false,
			pkgName:     "matus-shell",
			pkgVer:      "1.0.0-1",
			localCommit: "",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell matus-shell 1.0.0-1",
		},
		{
			name:        "source up to date",
			isNix:       false,
			localCommit: "1fc625a987654321",
			remoteRev:   "1fc625a987654321",
			want:        "matus-shell source/local 1fc625a (up to date)",
		},
		{
			name:        "source outdated",
			isNix:       false,
			localCommit: "1fc625a987654321",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell source/local 1fc625a (outdated, latest 9f8e7d6)",
		},
		{
			name:        "source dirty up to date",
			isNix:       false,
			localCommit: "1fc625a987654321-dirty",
			remoteRev:   "1fc625a987654321",
			want:        "matus-shell source/local 1fc625a-dirty (up to date)",
		},
		{
			name:        "source offline",
			isNix:       false,
			localCommit: "1fc625a987654321",
			remoteRev:   "",
			want:        "matus-shell source/local 1fc625a",
		},
		{
			name:        "source no vcs info",
			isNix:       false,
			localCommit: "",
			remoteRev:   "9f8e7d6543210abc",
			want:        "matus-shell source/local",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := FormatShellStatusLine(tc.isNix, tc.pkgName, tc.pkgVer, tc.buildVer, tc.localCommit, tc.remoteRev)
			if got != tc.want {
				t.Errorf("FormatShellStatusLine() = %q; want %q", got, tc.want)
			}
		})
	}
}

func TestCommitStatus(t *testing.T) {
	tests := []struct {
		name   string
		local  string
		remote string
		want   string
	}{
		{name: "no remote", local: "abcdef123456", remote: "", want: "unknown"},
		{name: "no local", local: "", remote: "abcdef123456", want: "unknown"},
		{name: "unstable local", local: "unstable", remote: "abcdef123456", want: "unknown"},
		{name: "exact match", local: "abcdef123456", remote: "abcdef123456", want: "up_to_date"},
		{name: "short prefix match", local: "abcdef1", remote: "abcdef123456", want: "up_to_date"},
		{name: "dirty match", local: "abcdef123456-dirty", remote: "abcdef123456", want: "up_to_date"},
		{name: "outdated", local: "abcdef123456", remote: "123456abcdef", want: "outdated"},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := CommitStatus(tc.local, tc.remote); got != tc.want {
				t.Errorf("CommitStatus(%q, %q) = %q, want %q", tc.local, tc.remote, got, tc.want)
			}
		})
	}
}

func TestCleanDMIValueAndFormatDevice(t *testing.T) {
	tests := []struct {
		name        string
		productName string
		sysVendor   string
		boardVendor string
		boardName   string
		want        string
	}{
		{
			name:        "product and vendor",
			productName: "MS-7D41",
			sysVendor:   "Micro-Star International Co., Ltd.",
			boardVendor: "Micro-Star International Co., Ltd.",
			boardName:   "MAG B660 TOMAHAWK WIFI DDR4",
			want:        "Micro-Star International Co., Ltd. MS-7D41",
		},
		{
			name:        "product includes vendor prefix",
			productName: "LENOVO 21CB000BUS",
			sysVendor:   "Lenovo",
			want:        "LENOVO 21CB000BUS",
		},
		{
			name:        "skip OEM placeholders and fall back to board",
			productName: "To Be Filled By O.E.M.",
			sysVendor:   "Default string",
			boardVendor: "ASRock",
			boardName:   "B650E PG-ITX WiFi",
			want:        "ASRock B650E PG-ITX WiFi",
		},
		{
			name:        "all placeholders return empty",
			productName: "System Product Name",
			sysVendor:   "System manufacturer",
			boardVendor: "Unknown",
			boardName:   "Not Specified",
			want:        "",
		},
		{
			name:        "only board name valid",
			productName: "Default string",
			boardName:   "ThinkPad X1 Carbon",
			want:        "ThinkPad X1 Carbon",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := FormatDevice(tc.productName, tc.sysVendor, tc.boardVendor, tc.boardName); got != tc.want {
				t.Errorf("FormatDevice() = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestParseCPUInfo(t *testing.T) {
	tests := []struct {
		name    string
		content string
		want    string
	}{
		{
			name: "multi-thread intel",
			content: `processor	: 0
model name	: 12th Gen Intel(R) Core(TM) i7-12700KF
processor	: 1
model name	: 12th Gen Intel(R) Core(TM) i7-12700KF
`,
			want: "12th Gen Intel(R) Core(TM) i7-12700KF (2 threads)",
		},
		{
			name: "single thread collapses whitespace",
			content: `processor	: 0
model name	: AMD   Ryzen 9 7950X
`,
			want: "AMD Ryzen 9 7950X (1 thread)",
		},
		{
			name:    "empty",
			content: "",
			want:    "",
		},
		{
			name: "arm fallback model",
			content: `processor	: 0
Model		: Raspberry Pi 5 Model B Rev 1.0
processor	: 1
processor	: 2
processor	: 3
`,
			want: "Raspberry Pi 5 Model B Rev 1.0 (4 threads)",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := ParseCPUInfo(tc.content); got != tc.want {
				t.Errorf("ParseCPUInfo() = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestParseLspciGPUs(t *testing.T) {
	tests := []struct {
		name   string
		output string
		want   []string
	}{
		{
			name: "nvidia amd intel controllers",
			output: `00:00.0 Host bridge: Intel Corporation Device 4668 (rev 02)
01:00.0 VGA compatible controller: NVIDIA Corporation GA104 [GeForce RTX 3070] (rev a1)
03:00.0 Display controller: Advanced Micro Devices, Inc. [AMD/ATI] Navi 21 [Radeon RX 6800/6800 XT / 6900 XT] (rev c1)
00:02.0 3D controller: Intel Corporation AlderLake-S GT1 [UHD Graphics 770] (rev 0c)
`,
			want: []string{
				"NVIDIA GeForce RTX 3070",
				"AMD Radeon RX 6800/6800 XT / 6900 XT",
				"Intel UHD Graphics 770",
			},
		},
		{
			name:   "no brackets fallback",
			output: `00:02.0 VGA compatible controller: Intel Corporation Device 4680 (rev 0c)`,
			want:   []string{"Intel Device 4680"},
		},
		{
			name:   "bracket already contains vendor",
			output: `03:00.0 VGA compatible controller: Intel Corporation DG2 [Intel Arc A770] (rev 08)`,
			want:   []string{"Intel Arc A770"},
		},
		{
			name:   "no gpu lines returns empty non-nil slice",
			output: `00:00.0 Host bridge: Intel Corporation Device 4668`,
			want:   []string{},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := ParseLspciGPUs(tc.output)
			if got == nil {
				t.Fatal("ParseLspciGPUs returned nil, want non-nil slice")
			}
			if !slices.Equal(got, tc.want) {
				t.Errorf("ParseLspciGPUs() = %#v, want %#v", got, tc.want)
			}
		})
	}
}

func TestParseMeminfoAndFormatMemory(t *testing.T) {
	content := "MemTotal:       33554432 kB\nMemFree:        12345678 kB\n"
	kib := ParseMeminfoTotalKiB(content)
	if kib != 33554432 {
		t.Fatalf("ParseMeminfoTotalKiB() = %d, want 33554432", kib)
	}
	mb, formatted := FormatMemory(kib)
	if mb != 32768 || formatted != "32.0 GiB" {
		t.Errorf("FormatMemory() = (%d, %q), want (32768, %q)", mb, formatted, "32.0 GiB")
	}
	if mb0, fmt0 := FormatMemory(0); mb0 != 0 || fmt0 != "" {
		t.Errorf("FormatMemory(0) = (%d, %q), want (0, \"\")", mb0, fmt0)
	}
}

func TestFormatStorage(t *testing.T) {
	const gib = 1024 * 1024 * 1024
	used, total, formatted := FormatStorage(1000*gib, 755*gib)
	if used != 245.0 || total != 1000.0 || formatted != "245.0 / 1000.0 GiB" {
		t.Errorf("FormatStorage() = (%.1f, %.1f, %q), want (245.0, 1000.0, %q)", used, total, formatted, "245.0 / 1000.0 GiB")
	}
	if u, tot, f := FormatStorage(0, 0); u != 0 || tot != 0 || f != "" {
		t.Errorf("FormatStorage(0, 0) = (%.1f, %.1f, %q), want zero values", u, tot, f)
	}
}

func TestInfoJSONContract(t *testing.T) {
	info := Info{
		CheckedRemote: true,
		CheckedAt:     "2026-12-26T14:43:31Z",
		System: SystemInfo{
			Hostname:      "matus-box",
			Device:        "ThinkPad X1",
			Distro:        "CachyOS",
			DistroID:      "cachyos",
			DistroHomeURL: "https://cachyos.org/",
			DistroDocsURL: "https://wiki.cachyos.org/",
			DistroBugsURL: "https://github.com/cachyos",
			Kernel:        "6.14.0",
			Firmware:      "1.23",
		},
		Hardware: HardwareInfo{
			CPU:              "AMD Ryzen 9 7950X (32 threads)",
			GPUs:             []string{},
			MemoryTotalMB:    32768,
			MemoryFormatted:  "32.0 GiB",
			StorageUsedGB:    245.2,
			StorageTotalGB:   1000.0,
			StorageFormatted: "245.2 / 1000.0 GiB",
		},
		Software: SoftwareInfo{
			MatusVersion: "1.0.0",
			Shell: ShellInfo{
				InstallMethod:  "pacman",
				PackageName:    "matus-shell-git",
				PackageVersion: "r23.1fc625a-1",
				LocalCommit:    "1fc625a",
				RemoteCommit:   "1fc625a",
				Dirty:          false,
				Status:         "up_to_date",
				DisplayLine:    "matus-shell matus-shell-git r23.1fc625a-1 (up to date)",
			},
			Dots: DotsInfo{
				Found:        true,
				LocalCommit:  "3d25a8a",
				RemoteCommit: "3d25a8a",
				Status:       "up_to_date",
				DisplayLine:  "matus-dots 3d25a8a (up to date)",
			},
			Dependencies: []DependencyInfo{
				{Name: "Quickshell", Binary: "qs", Version: "Quickshell 0.3.2"},
			},
		},
	}

	raw, err := json.Marshal(info)
	if err != nil {
		t.Fatalf("json.Marshal failed: %v", err)
	}

	var decoded map[string]any
	if err := json.Unmarshal(raw, &decoded); err != nil {
		t.Fatalf("json.Unmarshal failed: %v", err)
	}

	for _, key := range []string{"checkedRemote", "checkedAt", "system", "hardware", "software"} {
		if _, ok := decoded[key]; !ok {
			t.Errorf("missing top-level key %q in %s", key, string(raw))
		}
	}

	sys := decoded["system"].(map[string]any)
	for _, key := range []string{"hostname", "device", "distro", "distroId", "distroHomeUrl", "distroDocsUrl", "distroBugsUrl", "kernel", "firmware"} {
		if _, ok := sys[key]; !ok {
			t.Errorf("missing system.%s", key)
		}
	}

	hw := decoded["hardware"].(map[string]any)
	for _, key := range []string{"cpu", "gpus", "memoryTotalMb", "memoryFormatted", "storageUsedGb", "storageTotalGb", "storageFormatted"} {
		if _, ok := hw[key]; !ok {
			t.Errorf("missing hardware.%s", key)
		}
	}
	if _, ok := hw["gpus"].([]any); !ok {
		t.Errorf("hardware.gpus should serialize as JSON array, got %T", hw["gpus"])
	}

	sw := decoded["software"].(map[string]any)
	for _, key := range []string{"matusVersion", "shell", "dots", "dependencies"} {
		if _, ok := sw[key]; !ok {
			t.Errorf("missing software.%s", key)
		}
	}
	shell := sw["shell"].(map[string]any)
	for _, key := range []string{"installMethod", "packageName", "packageVersion", "localCommit", "remoteCommit", "dirty", "status", "displayLine"} {
		if _, ok := shell[key]; !ok {
			t.Errorf("missing software.shell.%s", key)
		}
	}
	dots := sw["dots"].(map[string]any)
	for _, key := range []string{"found", "localCommit", "remoteCommit", "status", "displayLine"} {
		if _, ok := dots[key]; !ok {
			t.Errorf("missing software.dots.%s", key)
		}
	}
}

func TestCollectLocalOnlySkipsRemote(t *testing.T) {
	info := Collect(context.Background(), Config{
		Version:           "1.2.3",
		Commit:            "1fc625a987654321",
		InstallMethod:     "source",
		MatusShellRepoURL: "http://127.0.0.1:1/unreachable.git",
	}, false)

	if info.CheckedRemote {
		t.Errorf("expected CheckedRemote=false")
	}
	if info.CheckedAt != "" {
		t.Errorf("expected empty CheckedAt when checkRemote=false, got %q", info.CheckedAt)
	}
	if info.Software.MatusVersion != "1.2.3" {
		t.Errorf("MatusVersion = %q, want 1.2.3", info.Software.MatusVersion)
	}
	if info.Software.Shell.Status != "unknown" {
		t.Errorf("Shell.Status = %q, want unknown", info.Software.Shell.Status)
	}
	if info.Hardware.GPUs == nil {
		t.Errorf("Hardware.GPUs must never be nil")
	}
	if len(info.Software.Dependencies) != 4 {
		t.Errorf("expected 4 dependencies, got %d", len(info.Software.Dependencies))
	}
}

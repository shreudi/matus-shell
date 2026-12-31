package supervisor

import (
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
)

type procInfo struct {
	comm  string
	state string
	ppid  int
	sid   int
	argv  []string
}

// parseProcStat extracts state/ppid/session from /proc/<pid>/stat contents.
// comm may contain spaces and parens, so fields are taken after the last ')'.
func parseProcStat(s string) (state string, ppid, sid int) {
	i := strings.LastIndex(s, ")")
	if i < 0 {
		return "", 0, 0
	}
	f := strings.Fields(s[i+1:])
	if len(f) < 4 {
		return "", 0, 0
	}
	ppid, _ = strconv.Atoi(f[1])
	sid, _ = strconv.Atoi(f[3])
	return f[0], ppid, sid
}

// readProcTableFrom snapshots a procfs root (normally "/proc"): pid -> procInfo
// for every readable process.
func readProcTableFrom(procRoot string) map[int]*procInfo {
	entries, err := os.ReadDir(procRoot)
	if err != nil {
		return nil
	}
	table := map[int]*procInfo{}
	for _, e := range entries {
		pid, err := strconv.Atoi(e.Name())
		if err != nil {
			continue
		}
		info := &procInfo{}
		pidDir := filepath.Join(procRoot, e.Name())
		if data, err := os.ReadFile(filepath.Join(pidDir, "stat")); err == nil {
			info.state, info.ppid, info.sid = parseProcStat(string(data))
		}
		if data, err := os.ReadFile(filepath.Join(pidDir, "comm")); err == nil {
			info.comm = strings.TrimSpace(string(data))
		}
		if data, err := os.ReadFile(filepath.Join(pidDir, "cmdline")); err == nil {
			for _, a := range strings.Split(string(data), "\x00") {
				if a != "" {
					info.argv = append(info.argv, a)
				}
			}
		}
		table[pid] = info
	}
	return table
}

// isMatusProcessFrom reports whether pid in procRoot is a matus process.
func isMatusProcessFrom(procRoot string, pid int) bool {
	if pid <= 0 {
		return false
	}
	pidDir := filepath.Join(procRoot, strconv.Itoa(pid))
	if comm, err := os.ReadFile(filepath.Join(pidDir, "comm")); err == nil {
		name := strings.TrimSpace(string(comm))
		if name == "matus" || name == "main" {
			return true
		}
	}
	if cmdline, err := os.ReadFile(filepath.Join(pidDir, "cmdline")); err == nil {
		first := strings.Split(string(cmdline), "\x00")[0]
		if filepath.Base(first) == "matus" || strings.Contains(first, "matus") {
			return true
		}
	}
	return false
}

// descendantsOf returns every descendant of root, skipping subtrees rooted
// at session leaders (sid == pid) — e.g. the detached gpu-screen-recorder,
// which must survive daemon/shell death by design.
func descendantsOf(root int, table map[int]*procInfo) []int {
	children := map[int][]int{}
	for pid, info := range table {
		children[info.ppid] = append(children[info.ppid], pid)
	}
	var out []int
	var walk func(pid int)
	walk = func(pid int) {
		for _, child := range children[pid] {
			if table[child].sid == child {
				continue
			}
			out = append(out, child)
			walk(child)
		}
	}
	walk(root)
	return out
}

func isDaemonArgv(argv []string) bool {
	if len(argv) < 2 || argv[1] != "run" {
		return false
	}
	base := filepath.Base(argv[0])
	return base == "matus"
}

func isSkwdProcessName(name string) bool {
	switch name {
	case "skwd-walld", "skwd-paper", "skwd-paper-v2", "skwd-wall-vk", "skwd-wall-still", "skwd-wall-draw":
		return true
	}
	return false
}

// isLeftover reports whether a parentless (ppid == 1) process carries an
// unambiguous matus-unit signature: an orphaned Quickshell for matushell,
// skwd-walld/paper/renderers, or a wl-paste watcher invoking matus clipnotify.
func isLeftover(info *procInfo) bool {
	if info.ppid != 1 || len(info.argv) == 0 {
		return false
	}
	base := filepath.Base(info.argv[0])
	switch {
	case isSkwdProcessName(info.comm) || isSkwdProcessName(base):
		return true
	case base == "wl-paste" && slices.Contains(info.argv, "clipnotify"):
		return true
	case (base == "qs" || info.comm == "qs") && isMatusQSArgv(info.argv):
		return true
	}
	return false
}

func isMatusQSArgv(argv []string) bool {
	if strings.Contains(strings.Join(argv, " "), "matushell") {
		return true
	}
	for i := 0; i < len(argv); i++ {
		arg := argv[i]
		if (arg == "-c" || arg == "--config") && i+1 < len(argv) && argv[i+1] == "matus" {
			return true
		}
		if arg == "--config=matus" {
			return true
		}
		if (arg == "-p" || arg == "--path") && i+1 < len(argv) {
			p := argv[i+1]
			if strings.Contains(p, "/matus/shell.qml") || strings.Contains(p, "/matus-shell/") {
				return true
			}
		}
	}
	return false
}

func socketFromArgv(argv []string) string {
	for i, a := range argv {
		if (a == "-s" || a == "--socket") && i+1 < len(argv) {
			return argv[i+1]
		}
		if strings.HasPrefix(a, "--socket=") {
			return strings.TrimPrefix(a, "--socket=")
		}
	}
	return ""
}

// liveSurvivors filters survivors against a fresh proc table: pids that
// exited, turned zombie, or were recycled (comm changed) since enumeration
// count as gone and must never be signalled.
func liveSurvivors(survivors []int, unit, table map[int]*procInfo) []int {
	var out []int
	for _, pid := range survivors {
		snap, ok := unit[pid]
		if !ok {
			continue
		}
		if info, ok := table[pid]; ok && info.state != "Z" && info.comm == snap.comm {
			out = append(out, pid)
		}
	}
	return out
}

func qsTargetFromArgv(argv []string) []string {
	for i := 0; i < len(argv)-1; i++ {
		if (argv[i] == "-p" || argv[i] == "-c") && argv[i+1] != "" {
			return []string{argv[i], argv[i+1]}
		}
	}
	return nil
}

func parsePidData(data []byte) int {
	pid := 0
	if _, err := fmt.Sscanf(strings.TrimSpace(string(data)), "%d", &pid); err != nil || pid <= 0 {
		return 0
	}
	return pid
}

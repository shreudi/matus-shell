package supervisor

import (
	"os"
	"path/filepath"
	"slices"
	"testing"
)

func TestParseProcStat(t *testing.T) {
	tests := []struct {
		name  string
		in    string
		state string
		ppid  int
		sid   int
	}{
		{"normal process", "123 (matus) S 100 123 100 0", "S", 100, 100},
		{"zombie process", "456 (wl-paste) Z 1 456 456 0", "Z", 1, 456},
		{"nested parens and spaces in comm", "789 (weird (name)) R 1 789 1 0", "R", 1, 1},
		{"malformed input", "garbage", "", 0, 0},
		{"truncated fields after paren", "10 (x) S 1", "", 0, 0},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			state, ppid, sid := parseProcStat(tc.in)
			if state != tc.state || ppid != tc.ppid || sid != tc.sid {
				t.Errorf("parseProcStat(%q) = (%q, %d, %d); want (%q, %d, %d)",
					tc.in, state, ppid, sid, tc.state, tc.ppid, tc.sid)
			}
		})
	}
}

func TestReadProcTableFromAndIsMatusProcessFrom(t *testing.T) {
	root := t.TempDir()
	writeProc := func(pid, comm, stat, cmdline string) {
		dir := filepath.Join(root, pid)
		if err := os.MkdirAll(dir, 0755); err != nil {
			t.Fatalf("mkdir %s: %v", dir, err)
		}
		if err := os.WriteFile(filepath.Join(dir, "comm"), []byte(comm+"\n"), 0644); err != nil {
			t.Fatalf("write comm: %v", err)
		}
		if err := os.WriteFile(filepath.Join(dir, "stat"), []byte(stat), 0644); err != nil {
			t.Fatalf("write stat: %v", err)
		}
		if err := os.WriteFile(filepath.Join(dir, "cmdline"), []byte(cmdline), 0644); err != nil {
			t.Fatalf("write cmdline: %v", err)
		}
	}

	writeProc("100", "matus", "100 (matus) S 1 100 100 0", "/usr/bin/matus\x00run\x00-v\x00")
	writeProc("200", "qs", "200 (qs) S 100 100 100 0", "qs\x00-c\x00matushell\x00")
	// Non-numeric entry should be ignored.
	if err := os.MkdirAll(filepath.Join(root, "self"), 0755); err != nil {
		t.Fatalf("mkdir self: %v", err)
	}

	table := readProcTableFrom(root)
	if len(table) != 2 {
		t.Fatalf("readProcTableFrom() returned %d entries; want 2", len(table))
	}
	if got := table[100]; got == nil || got.comm != "matus" || got.ppid != 1 || got.sid != 100 || !slices.Equal(got.argv, []string{"/usr/bin/matus", "run", "-v"}) {
		t.Errorf("table[100] = %+v; unexpected", got)
	}
	if !isMatusProcessFrom(root, 100) {
		t.Errorf("isMatusProcessFrom(100) = false; want true")
	}
	if isMatusProcessFrom(root, 200) {
		t.Errorf("isMatusProcessFrom(200) = true; want false")
	}
	if isMatusProcessFrom(root, 0) || isMatusProcessFrom(root, -1) || isMatusProcessFrom(root, 999) {
		t.Errorf("isMatusProcessFrom invalid/missing pid should be false")
	}
}

func TestDescendantsOfSkipsSessionLeaders(t *testing.T) {
	// daemon 100 (session 100) -> qs 110 -> child 122
	// daemon 100 -> recorder 120 (own session 120, immune) -> gsr 121
	table := map[int]*procInfo{
		100: {ppid: 1, sid: 100},
		110: {ppid: 100, sid: 100},
		120: {ppid: 100, sid: 120},
		121: {ppid: 120, sid: 120},
		122: {ppid: 110, sid: 100},
	}
	got := descendantsOf(100, table)
	slices.Sort(got)
	want := []int{110, 122}
	if !slices.Equal(got, want) {
		t.Errorf("descendantsOf(100) = %v; want %v (session leader subtree skipped)", got, want)
	}
}

func TestIsDaemonArgv(t *testing.T) {
	tests := []struct {
		argv []string
		want bool
	}{
		{[]string{"/usr/bin/matus", "run", "-d"}, true},
		{[]string{"matus", "run", "--no-qs"}, true},
		{[]string{"main", "run"}, false},
		{[]string{"/usr/bin/matus-dev", "run"}, false},
		{[]string{"xmatus", "run"}, false},
		{[]string{"matus", "screenshot"}, false},
		{[]string{"matus", "kill"}, false},
		{[]string{"qs", "run"}, false},
		{nil, false},
	}
	for _, tc := range tests {
		if got := isDaemonArgv(tc.argv); got != tc.want {
			t.Errorf("isDaemonArgv(%v) = %v; want %v", tc.argv, got, tc.want)
		}
	}
}

func TestIsLeftover(t *testing.T) {
	tests := []struct {
		name string
		info *procInfo
		want bool
	}{
		{"orphaned wl-paste clipnotify", &procInfo{comm: "wl-paste", ppid: 1, argv: []string{"wl-paste", "--watch", "matus", "clipnotify"}}, true},
		{"parented wl-paste clipnotify", &procInfo{comm: "wl-paste", ppid: 4242, argv: []string{"wl-paste", "--watch", "matus", "clipnotify"}}, false},
		{"unrelated wl-paste", &procInfo{comm: "wl-paste", ppid: 1, argv: []string{"wl-paste", "--type", "image"}}, false},
		{"orphaned skwd-walld", &procInfo{comm: "skwd-walld", ppid: 1, argv: []string{"skwd-walld"}}, true},
		{"orphaned skwd-paper", &procInfo{comm: "skwd-paper", ppid: 1, argv: []string{"/usr/bin/skwd-paper"}}, true},
		{"orphaned skwd-paper-v2", &procInfo{comm: "skwd-paper-v2", ppid: 1, argv: []string{"/usr/bin/skwd-paper-v2", "serve"}}, true},
		{"orphaned skwd-wall-vk", &procInfo{comm: "skwd-wall-vk", ppid: 1, argv: []string{"/usr/bin/skwd-wall-vk", "DP-1", "video.mp4"}}, true},
		{"orphaned skwd-wall-still", &procInfo{comm: "skwd-wall-still", ppid: 1, argv: []string{"/usr/bin/skwd-wall-still", "DP-1", "img.png"}}, true},
		{"orphaned skwd-wall-draw", &procInfo{comm: "skwd-wall-draw", ppid: 1, argv: []string{"/usr/bin/skwd-wall-draw"}}, true},
		{"orphaned matushell qs", &procInfo{comm: "qs", ppid: 1, argv: []string{"qs", "-p", "/home/u/.config/quickshell/matushell/quickshell/shell.qml"}}, true},
		{"orphaned packaged qs -c matus", &procInfo{comm: "qs", ppid: 1, argv: []string{"qs", "-c", "matus"}}, true},
		{"orphaned packaged qs --config matus", &procInfo{comm: "qs", ppid: 1, argv: []string{"qs", "--config", "matus"}}, true},
		{"orphaned packaged qs --config=matus", &procInfo{comm: "qs", ppid: 1, argv: []string{"qs", "--config=matus"}}, true},
		{"orphaned dev qs -p matus-shell", &procInfo{comm: "qs", ppid: 1, argv: []string{"qs", "-p", "/home/u/Projects/matus-shell/quickshell/shell.qml"}}, true},
		{"other qs config", &procInfo{comm: "qs", ppid: 1, argv: []string{"qs", "-c", "other"}}, false},
		{"daemon is not leftover", &procInfo{comm: "matus", ppid: 1, argv: []string{"matus", "run"}}, false},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := isLeftover(tc.info); got != tc.want {
				t.Errorf("isLeftover(%+v) = %v; want %v", tc.info, got, tc.want)
			}
		})
	}
}

func TestSocketFromArgv(t *testing.T) {
	tests := []struct {
		argv []string
		want string
	}{
		{[]string{"matus", "run", "-s", "/tmp/t.sock"}, "/tmp/t.sock"},
		{[]string{"matus", "run", "--socket", "/tmp/t2.sock"}, "/tmp/t2.sock"},
		{[]string{"matus", "run", "--socket=/tmp/t3.sock"}, "/tmp/t3.sock"},
		{[]string{"matus", "run", "-d"}, ""},
	}
	for _, tc := range tests {
		if got := socketFromArgv(tc.argv); got != tc.want {
			t.Errorf("socketFromArgv(%v) = %q; want %q", tc.argv, got, tc.want)
		}
	}
}

func TestLiveSurvivors(t *testing.T) {
	unit := map[int]*procInfo{
		1: {comm: "matus"},
		2: {comm: "qs"},
		3: {comm: "skwd-walld"},
		4: {comm: "wl-paste"},
	}
	// 1 still alive; 2 recycled (comm changed); 3 exited (absent); 4 zombie.
	table := map[int]*procInfo{
		1: {comm: "matus", state: "S"},
		2: {comm: "other", state: "S"},
		4: {comm: "wl-paste", state: "Z"},
	}
	got := liveSurvivors([]int{1, 2, 3, 4, 99}, unit, table)
	if !slices.Equal(got, []int{1}) {
		t.Errorf("liveSurvivors = %v; want [1]", got)
	}
}

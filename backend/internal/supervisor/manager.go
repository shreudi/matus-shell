package supervisor

import (
	"fmt"
	"os"
	"os/signal"
	"path/filepath"
	"slices"
	"sort"
	"strconv"
	"strings"
	"syscall"
	"time"

	"matus/internal/logger"
)

// UnitStatus describes the current runtime state of the matus daemon unit.
type UnitStatus struct {
	Running    bool
	PID        int
	SocketPath string
}

// KillResult summarizes what Manager.Kill stopped or cleaned up.
type KillResult struct {
	WasRunning      bool
	StalePID        int
	DaemonsStopped  []int
	KilledSurvivors []string
}

// RunOptions configures Manager.Run.
type RunOptions struct {
	Version    string
	Verbose    bool
	Quiet      bool
	LogTimes   bool
	Detach     bool
	NoQS       bool
	Dev        bool
	SocketPath string
	RawArgs    []string
	QSArgs     []string
}

// RunResult summarizes the outcome of Manager.Run.
type RunResult struct {
	Detached bool
	PID      int
	LogPath  string
}

// RestartOptions configures Manager.Restart.
type RestartOptions struct {
	Version       string
	Force         bool
	ExplicitFlags []string
	QSArgs        []string
	HasExplicitQS bool
	SocketPath    string
}

// RestartResult combines the kill and detached-start results of Manager.Restart.
type RestartResult struct {
	Kill *KillResult
	Run  *RunResult
}

// ServicesStarter boots the daemon socket server and subsystems, returning a
// cleanup function invoked on shutdown.
type ServicesStarter func(socketPath string) (cleanup func(), err error)

// Manager owns the matus daemon unit lifecycle: PID/socket discovery, /proc
// process-tree inspection, graceful/forced teardown, restart arg preservation,
// detachment with log rotation, and Quickshell child supervision.
type Manager struct {
	sys               sysAdapter
	pidPath           string
	logPath           string
	defaultSocketPath string
	graceTimeout      time.Duration
	killWaitTimeout   time.Duration
	pollInterval      time.Duration
}

// NewManager creates a Manager wired to the real OS environment.
func NewManager() *Manager {
	return &Manager{
		sys:               defaultSysAdapter(),
		pidPath:           PidPath(),
		logPath:           LogPath(),
		defaultSocketPath: DefaultSocketPath(),
		graceTimeout:      3 * time.Second,
		killWaitTimeout:   2 * time.Second,
		pollInterval:      100 * time.Millisecond,
	}
}

// Status reports whether the matus daemon recorded in the PID file is alive.
func (m *Manager) Status() UnitStatus {
	return m.statusFrom(nil)
}

func (m *Manager) statusFrom(table map[int]*procInfo) UnitStatus {
	status := UnitStatus{
		SocketPath: m.defaultSocketPath,
	}
	data, err := m.sys.readFile(m.pidPath)
	if err != nil {
		return status
	}
	pid := parsePidData(data)
	if pid <= 0 {
		return status
	}
	if err := m.sys.signalProcess(pid, syscall.Signal(0)); err == nil && m.sys.isMatusProcess(pid) {
		status.Running = true
		status.PID = pid
		if table == nil {
			table = m.sys.readProcTable()
		}
		if info, ok := table[pid]; ok {
			if sock := socketFromArgv(info.argv); sock != "" {
				status.SocketPath = sock
			}
		}
	}
	return status
}

func (m *Manager) envShellTargetArgs() ([]string, bool) {
	if envDir := strings.TrimSpace(m.sys.getenv("MATUS_SHELL_DIR")); envDir != "" {
		shellPath := envDir
		if !strings.HasSuffix(shellPath, ".qml") {
			shellPath = filepath.Join(shellPath, "shell.qml")
		}
		return []string{"-p", shellPath}, true
	}
	return nil, false
}

// QSTargetArgs returns the Quickshell flags identifying the matus shell
// instance: first MATUS_SHELL_DIR, then matching the active daemon's -p/-c
// flags from /proc, then -c matus (resolving ~/.config/quickshell/matus or
// /etc/xdg/quickshell/matus), then a local ./quickshell/shell.qml checkout.
func (m *Manager) QSTargetArgs() []string {
	if target, ok := m.envShellTargetArgs(); ok {
		return target
	}
	table := m.sys.readProcTable()
	if st := m.statusFrom(table); st.Running {
		if info, ok := table[st.PID]; ok {
			if target := qsTargetFromArgv(info.argv); len(target) == 2 {
				return target
			}
		}
		if target := qsTargetFromDaemonChildren(st.PID, table); len(target) == 2 {
			return target
		}
	}
	if target, ok := m.installedMatusTargetArgs(); ok {
		return target
	}
	if cwd, err := m.sys.getwd(); err == nil {
		shellPath := filepath.Join(cwd, "quickshell", "shell.qml")
		if _, err := m.sys.statFile(shellPath); err == nil {
			return []string{"-p", shellPath}
		}
	}
	return []string{"-c", "matus"}
}

// Quickshell ignores named config dirs when a sibling shell.qml exists;
// a shadowed matus config must then be launched by path instead of -c matus.
func (m *Manager) installedMatusTargetArgs() ([]string, bool) {
	dirs := make([]string, 0, 2)
	if configDir, err := m.sys.userConfigDir(); err == nil {
		dirs = append(dirs, filepath.Join(configDir, "quickshell", "matus"))
	}
	dirs = append(dirs, "/etc/xdg/quickshell/matus")
	for _, dir := range dirs {
		shellPath := filepath.Join(dir, "shell.qml")
		if _, err := m.sys.statFile(shellPath); err != nil {
			continue
		}
		if _, err := m.sys.statFile(filepath.Join(filepath.Dir(dir), "shell.qml")); err == nil {
			return []string{"-p", shellPath}, true
		}
		return []string{"-c", "matus"}, true
	}
	return nil, false
}

func (m *Manager) devShellTargetArgs() ([]string, error) {
	if target, ok := m.envShellTargetArgs(); ok {
		return target, nil
	}
	cwd, err := m.sys.getwd()
	if err != nil {
		return nil, err
	}
	shellPath := filepath.Join(cwd, "quickshell", "shell.qml")
	if _, err := m.sys.statFile(shellPath); err != nil {
		return nil, fmt.Errorf("--dev requires ./quickshell/shell.qml or MATUS_SHELL_DIR")
	}
	return []string{"-p", shellPath}, nil
}

// Kill stops the whole matus unit: every `matus run` daemon (found by /proc
// scan, pidfile as hint), its descendants, and parentless leftovers from
// previous instances. SIGTERM is sent to the daemon(s) first, followed by a
// grace period, then SIGKILL to any survivors. Session leaders (e.g. detached
// gpu-screen-recorder) are never touched.
func (m *Manager) Kill(force bool) (*KillResult, error) {
	table := m.sys.readProcTable()
	selfPID := m.sys.getpid()
	unit := map[int]*procInfo{}
	add := func(pid int) {
		if pid != selfPID {
			if info, ok := table[pid]; ok {
				unit[pid] = info
			}
		}
	}

	var daemons []int
	for pid, info := range table {
		if isDaemonArgv(info.argv) {
			daemons = append(daemons, pid)
		}
	}

	pidfilePid := 0
	if data, err := m.sys.readFile(m.pidPath); err == nil {
		pidfilePid = parsePidData(data)
	}
	if pidfilePid > 0 && m.sys.isMatusProcess(pidfilePid) && !slices.Contains(daemons, pidfilePid) {
		daemons = append(daemons, pidfilePid)
	}
	sort.Ints(daemons)

	for _, d := range daemons {
		add(d)
		for _, p := range descendantsOf(d, table) {
			add(p)
		}
	}
	for pid, info := range table {
		if _, inUnit := unit[pid]; inUnit || info.sid == pid {
			continue
		}
		if isLeftover(info) {
			add(pid)
			for _, p := range descendantsOf(pid, table) {
				add(p)
			}
		}
	}

	res := &KillResult{}
	if len(unit) == 0 {
		_ = m.sys.removeFile(m.pidPath)
		_ = m.sys.removeFile(m.defaultSocketPath)
		res.StalePID = pidfilePid
		return res, nil
	}
	res.WasRunning = true

	unitPIDs := make([]int, 0, len(unit))
	for pid := range unit {
		unitPIDs = append(unitPIDs, pid)
	}
	sort.Ints(unitPIDs)

	// alive lists unit pids still running; zombies and pids whose comm no
	// longer matches the snapshot (recycled) count as gone.
	alive := func() []int {
		return liveSurvivors(unitPIDs, unit, m.sys.readProcTable())
	}
	waitGone := func(d time.Duration) {
		deadline := m.sys.now().Add(d)
		for m.sys.now().Before(deadline) && len(alive()) > 0 {
			m.sys.sleep(m.pollInterval)
		}
	}

	if !force {
		for _, d := range daemons {
			_ = m.sys.signalProcess(d, syscall.SIGTERM)
		}
		waitGone(m.graceTimeout)
	}

	if survivors := alive(); len(survivors) > 0 {
		t := m.sys.readProcTable()
		for _, pid := range liveSurvivors(survivors, unit, t) {
			info := t[pid]
			_ = m.sys.signalProcess(pid, syscall.SIGKILL)
			if info.comm == "skwd-walld" {
				_ = m.sys.signalProcess(-pid, syscall.SIGKILL) // renderer shares walld's pgid
			}
			res.KilledSurvivors = append(res.KilledSurvivors, fmt.Sprintf("%s (%d)", info.comm, pid))
		}
		waitGone(m.killWaitTimeout)
	}

	remaining := alive()
	daemonGone := func(pid int) bool { return !slices.Contains(remaining, pid) }

	if len(remaining) == 0 {
		_ = m.sys.removeFile(m.pidPath)
		_ = m.sys.removeFile(m.defaultSocketPath)
		for _, d := range daemons {
			if unit[d] != nil {
				if s := socketFromArgv(unit[d].argv); s != "" {
					_ = m.sys.removeFile(s)
				}
			}
		}
	}

	for _, d := range daemons {
		if daemonGone(d) {
			res.DaemonsStopped = append(res.DaemonsStopped, d)
		}
	}

	if len(remaining) > 0 {
		var names []string
		for _, pid := range remaining {
			names = append(names, fmt.Sprintf("%s (%d)", unit[pid].comm, pid))
		}
		return res, fmt.Errorf("still running: %s", strings.Join(names, ", "))
	}
	return res, nil
}

// Run starts the daemon either in detached background mode or in the foreground.
// In foreground mode it configures logging, writes/cleans the PID file, invokes
// startServices, and supervises Quickshell (or blocks on OS signals if NoQS).
func (m *Manager) Run(opts RunOptions, startServices ServicesStarter) (*RunResult, error) {
	if st := m.Status(); st.Running && st.PID != m.sys.getpid() {
		return nil, fmt.Errorf("matus daemon is already running (PID %d)", st.PID)
	}

	if opts.SocketPath == "" {
		opts.SocketPath = m.defaultSocketPath
	}

	// Handle background detachment (-d / --detach).
	if opts.Detach && m.sys.getenv("MATUS_DETACHED") != "1" {
		return m.detachRun(opts.RawArgs)
	}

	// Configure logger level and destination.
	if m.sys.getenv("MATUS_DETACHED") == "1" {
		if logFile, err := m.sys.openLogAppend(m.logPath); err == nil {
			logger.SetOutput(logFile)
		}
	}

	if opts.Quiet {
		logger.SetLevel(logger.LevelQuiet)
	} else if opts.Verbose {
		logger.SetLevel(logger.LevelDebug)
	} else {
		logger.SetLevel(logger.LevelInfo)
	}
	logger.SetLogTimes(opts.LogTimes)

	// Save PID file.
	_ = m.sys.writeFile(m.pidPath, []byte(strconv.Itoa(m.sys.getpid())), 0644)
	defer func() {
		_ = m.sys.removeFile(m.pidPath)
	}()

	// If no explicit config or path flag is supplied, default to the entry shell.qml.
	qsArgs := append([]string(nil), opts.QSArgs...)
	hasExplicitTarget := false
	for _, arg := range qsArgs {
		if arg == "-c" || arg == "--config" || arg == "-p" || arg == "--path" {
			hasExplicitTarget = true
			break
		}
	}
	if !hasExplicitTarget {
		if opts.Dev {
			devTarget, err := m.devShellTargetArgs()
			if err != nil {
				return nil, err
			}
			qsArgs = append(devTarget, qsArgs...)
		} else {
			qsArgs = append(m.QSTargetArgs(), qsArgs...)
		}
	}

	logger.Debugf("Main", "Initializing matus daemon %s (socket: %s, qs-args: %v)", opts.Version, opts.SocketPath, qsArgs)

	cleanup, err := startServices(opts.SocketPath)
	if err != nil {
		return nil, err
	}
	if cleanup != nil {
		defer cleanup()
	}

	// Setup graceful shutdown for daemon.
	sigChan := make(chan os.Signal, 1)
	signal.Notify(sigChan, os.Interrupt, syscall.SIGTERM, syscall.SIGHUP)
	defer signal.Stop(sigChan)

	if opts.NoQS {
		logger.Infof("Main", "Daemon running in standalone mode (PID %d)", m.sys.getpid())
		sig := <-sigChan
		logger.Infof("Main", "Received signal %v, exiting...", sig)
		return &RunResult{PID: m.sys.getpid(), LogPath: m.logPath}, nil
	}

	// Launch Quickshell supervisor.
	sup := New(opts.Verbose, qsArgs)
	if err := sup.Run(); err != nil {
		logger.Errorf("Main", "Supervisor finished with error: %v", err)
	}
	return &RunResult{PID: m.sys.getpid(), LogPath: m.logPath}, nil
}

func (m *Manager) detachRun(rawArgs []string) (*RunResult, error) {
	exe, err := m.sys.executable()
	if err != nil {
		exe = os.Args[0]
	}

	childArgs := buildDetachedRunArgs(rawArgs)

	// Rotate previous log file so current session starts clean while preserving history.
	if info, err := m.sys.statFile(m.logPath); err == nil && info.Size() > 0 {
		_ = m.sys.renameFile(m.logPath, m.logPath+".old")
	}

	pid, err := m.sys.startDetached(exe, childArgs, m.logPath)
	if err != nil {
		return nil, err
	}

	_ = m.sys.writeFile(m.pidPath, []byte(strconv.Itoa(pid)), 0644)
	return &RunResult{
		Detached: true,
		PID:      pid,
		LogPath:  m.logPath,
	}, nil
}

// Restart snapshots the running daemon's argv, stops the unit, and launches a
// fresh detached session preserving previous flags/target when not overridden.
func (m *Manager) Restart(opts RestartOptions, _ ServicesStarter) (*RestartResult, error) {
	table := m.sys.readProcTable()
	prevPID, prevArgv := m.findRunningDaemon(table)
	var prevChildTarget []string
	if prevPID > 0 {
		prevChildTarget = qsTargetFromDaemonChildren(prevPID, table)
	}

	killRes, err := m.Kill(opts.Force)
	if err != nil {
		return &RestartResult{Kill: killRes}, err
	}

	runArgs := buildRestartRunArgsWithChildTarget(opts.ExplicitFlags, opts.QSArgs, opts.HasExplicitQS, prevArgv, prevChildTarget)
	runRes, err := m.detachRun(runArgs)
	if err != nil {
		return &RestartResult{Kill: killRes}, err
	}

	return &RestartResult{
		Kill: killRes,
		Run:  runRes,
	}, nil
}

// splitRunArgs splits daemon args around "--", stripping -d/--detach from the
// daemon flags while preserving everything after "--" verbatim.
func splitRunArgs(args []string) (runFlags []string, qsArgs []string, hasDoubleDash bool) {
	for _, a := range args {
		if hasDoubleDash {
			qsArgs = append(qsArgs, a)
			continue
		}
		if a == "--" {
			hasDoubleDash = true
			continue
		}
		if a == "-d" || a == "--detach" {
			continue
		}
		runFlags = append(runFlags, a)
	}
	return runFlags, qsArgs, hasDoubleDash
}

// buildDetachedRunArgs constructs the argv for the detached child `matus run`
// process from run's args, stripping -d/--detach before "--" while keeping
// everything after "--" verbatim.
func buildDetachedRunArgs(args []string) []string {
	runFlags, qsArgs, hasDoubleDash := splitRunArgs(args)
	childArgs := make([]string, 0, 1+len(runFlags)+1+len(qsArgs))
	childArgs = append(childArgs, "run")
	childArgs = append(childArgs, runFlags...)
	if hasDoubleDash {
		childArgs = append(childArgs, "--")
		childArgs = append(childArgs, qsArgs...)
	}
	return childArgs
}

// extractRunArgs splits a previously running `matus run ...` argv into its
// daemon flags (minus -d/--detach) and pass-through Quickshell args after "--".
func extractRunArgs(argv []string) (runFlags []string, qsArgs []string) {
	if !isDaemonArgv(argv) {
		return nil, nil
	}
	runFlags, qsArgs, _ = splitRunArgs(argv[2:])
	return runFlags, qsArgs
}

// findRunningDaemon returns the PID and argv of the currently active `matus run`
// daemon (preferring the pidfile PID when alive, otherwise the lowest PID
// matching isDaemonArgv).
func (m *Manager) findRunningDaemon(table map[int]*procInfo) (int, []string) {
	if st := m.statusFrom(table); st.Running {
		if info, ok := table[st.PID]; ok && isDaemonArgv(info.argv) {
			return st.PID, info.argv
		}
	}
	selfPID := m.sys.getpid()
	var daemons []int
	for pid, info := range table {
		if pid != selfPID && isDaemonArgv(info.argv) {
			daemons = append(daemons, pid)
		}
	}
	if len(daemons) == 0 {
		return 0, nil
	}
	sort.Ints(daemons)
	return daemons[0], table[daemons[0]].argv
}

func qsTargetFromDaemonChildren(daemonPID int, table map[int]*procInfo) []string {
	var pids []int
	for pid, info := range table {
		if info.ppid != daemonPID || len(info.argv) == 0 {
			continue
		}
		base := filepath.Base(info.argv[0])
		if base == "qs" || info.comm == "qs" {
			pids = append(pids, pid)
		}
	}
	sort.Ints(pids)
	for _, pid := range pids {
		if target := qsTargetFromArgv(table[pid].argv); len(target) == 2 {
			return target
		}
	}
	return nil
}

// buildRestartRunArgs merges explicit restart flags/qs-args with the previous
// daemon's argv (if any) and always includes "-d" for detached startup.
func buildRestartRunArgs(explicitFlags, explicitQsArgs []string, hasExplicitQs bool, prevArgv []string) []string {
	return buildRestartRunArgsWithChildTarget(explicitFlags, explicitQsArgs, hasExplicitQs, prevArgv, nil)
}

func buildRestartRunArgsWithChildTarget(explicitFlags, explicitQsArgs []string, hasExplicitQs bool, prevArgv, prevChildTarget []string) []string {
	prevFlags, prevQs := extractRunArgs(prevArgv)

	// If the previous daemon was started with --dev, preserve its resolved
	// child qs target (-p <path>) instead of re-resolving --dev against the
	// caller's cwd (which may be $HOME or a keybind environment).
	if len(prevChildTarget) == 2 && slices.Contains(prevFlags, "--dev") {
		filtered := make([]string, 0, len(prevFlags))
		for _, f := range prevFlags {
			if f != "--dev" {
				filtered = append(filtered, f)
			}
		}
		prevFlags = filtered
		if len(prevQs) == 0 && !slices.Contains(explicitFlags, "--dev") {
			prevQs = prevChildTarget
		}
	}

	flags := explicitFlags
	if len(flags) == 0 {
		flags = prevFlags
	}
	qs := explicitQsArgs
	if !hasExplicitQs {
		qs = prevQs
	}

	out := make([]string, 0, 1+len(flags)+1+len(qs))
	out = append(out, "-d")
	out = append(out, flags...)
	if len(qs) > 0 {
		out = append(out, "--")
		out = append(out, qs...)
	}
	return out
}

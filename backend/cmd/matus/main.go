package main

import (
	"bufio"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"runtime/debug"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"

	"matus/internal/cava"
	"matus/internal/cli/doctor"
	"matus/internal/cli/dots"
	"matus/internal/cli/hostenv"
	"matus/internal/cli/setup"
	"matus/internal/clipboard"
	"matus/internal/display"
	"matus/internal/hyprland"
	"matus/internal/keyboard"
	"matus/internal/logger"
	"matus/internal/lyrics"
	"matus/internal/matugen"
	"matus/internal/metrics"
	"matus/internal/mpris"
	"matus/internal/nightlight"
	"matus/internal/power"
	"matus/internal/recorder"
	"matus/internal/screenshot"
	"matus/internal/server"
	"matus/internal/skwd"
	"matus/internal/supervisor"
	"matus/internal/weather"
)

var (
	version       = "1.0.0"
	installMethod = ""
	commit        = ""
)

const matusShellRepoURL = "https://github.com/shreudi/matus-shell.git"

func printDetachedStart(res *supervisor.RunResult) {
	if res != nil && res.Detached {
		fmt.Printf("matus daemon started in background (PID %d)\nLogs: %s\n", res.PID, res.LogPath)
	}
}

func printKillResult(res *supervisor.KillResult) {
	if res == nil {
		return
	}
	if !res.WasRunning {
		if res.StalePID > 0 {
			fmt.Printf("matus daemon (PID %d) was not running; cleaned up stale state\n", res.StalePID)
		} else {
			fmt.Println("matus is not running")
		}
		return
	}
	for _, d := range res.DaemonsStopped {
		fmt.Printf("matus daemon (PID %d) stopped\n", d)
	}
	if len(res.KilledSurvivors) > 0 {
		fmt.Printf("sent SIGKILL to survivors: %s\n", strings.Join(res.KilledSurvivors, ", "))
	}
}

func resolveWallpaperPath(path string) string {
	trimmed := strings.TrimSpace(path)
	if strings.HasPrefix(trimmed, "we:") {
		return trimmed
	}
	if strings.HasPrefix(trimmed, "~/") || trimmed == "~" {
		home, err := os.UserHomeDir()
		if err == nil {
			trimmed = filepath.Join(home, trimmed[1:])
		}
	}
	if abs, err := filepath.Abs(trimmed); err == nil {
		return abs
	}
	return trimmed
}

func depVersion(bin string, args ...string) string {
	out, err := exec.Command(bin, args...).Output()
	if err != nil {
		return bin + " not found"
	}
	f := strings.Fields(strings.SplitN(string(out), "\n", 2)[0])
	if len(f) < 2 {
		return strings.TrimSpace(string(out))
	}
	return f[0] + " " + f[1]
}

func runtimeInfo() doctor.RuntimeInfo {
	mgr := supervisor.NewManager()
	st := mgr.Status()
	return doctor.RuntimeInfo{
		QSTargetArgs: mgr.QSTargetArgs(),
		Running:      st.Running,
		PID:          st.PID,
		SocketPath:   st.SocketPath,
	}
}

func handleDoctor(args []string) {
	if code := doctor.Execute(args, doctor.Options{
		Version:     version,
		RuntimeInfo: runtimeInfo,
	}); code != 0 {
		os.Exit(code)
	}
}

func handleSetup(args []string) {
	if code := setup.RunSetup(args, setupOptions()); code != 0 {
		os.Exit(code)
	}
}

func handleUpdate(args []string) {
	if code := setup.RunUpdate(args, setupOptions()); code != 0 {
		os.Exit(code)
	}
}

func setupOptions() setup.Options {
	return setup.Options{
		Version:       version,
		IsNixInstall:  isNixInstall(),
		RestartDaemon: func() { handleRestart(nil) },
		DaemonRunning: func() bool { return supervisor.NewManager().Status().Running },
		RuntimeInfo:   runtimeInfo,
	}
}

func handleVersion(args []string) {
	if len(args) > 0 {
		usageError("version", "unknown argument %q", args[0])
	}
	printVersion()
}

func handleClipnotify(args []string) {
	if len(args) > 0 {
		usageError("clipnotify", "unknown argument %q", args[0])
	}
	clipboard.HandleClipNotify()
}

func shortRev(rev string) string {
	if len(rev) > 7 {
		return rev[:7]
	}
	return rev
}

func formatDotsStatusLine(localRev, remoteRev string) string {
	return fmt.Sprintf("matus-dots %s%s", shortRev(localRev), commitStatusSuffix(localRev, remoteRev))
}

func formatDotsVersion() string {
	dir, _, err := dots.ResolveDotsDir("", false)
	var localRev string
	if err == nil {
		localRev = dots.GitHeadRev(dir)
	}
	if localRev == "" {
		localRev = dots.LoadState().LastRev
	}
	if localRev == "" {
		return "matus-dots not found"
	}
	remoteRev := dots.GitRemoteHeadRev(dir, dots.DefaultRepoURL, 3*time.Second)
	return formatDotsStatusLine(localRev, remoteRev)
}

func isNixInstall() bool {
	exe, _ := os.Executable()
	return hostenv.IsNixInstall(installMethod, exe)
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

func displayShortCommit(rev string) string {
	if rev == "" {
		return ""
	}
	if strings.HasSuffix(rev, "-dirty") {
		base := strings.TrimSuffix(rev, "-dirty")
		return shortRev(base) + "-dirty"
	}
	return shortRev(rev)
}

func commitStatusSuffix(localCommit, remoteRev string) string {
	if remoteRev == "" {
		return ""
	}
	cleanLocal := strings.TrimSuffix(localCommit, "-dirty")
	if cleanLocal == "" || cleanLocal == "unstable" {
		return ""
	}
	localShort := shortRev(cleanLocal)
	remoteShort := shortRev(remoteRev)
	if localShort == remoteShort || strings.HasPrefix(remoteRev, cleanLocal) || strings.HasPrefix(cleanLocal, remoteRev) {
		return " (up to date)"
	}
	return fmt.Sprintf(" (outdated, latest %s)", remoteShort)
}

func formatShellStatusLine(isNix bool, pkgName, pkgVer, buildVer, localCommit, remoteRev string) string {
	suffix := commitStatusSuffix(localCommit, remoteRev)
	if isNix {
		rev := displayShortCommit(localCommit)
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
	return fmt.Sprintf("matus-shell source/local %s%s", displayShortCommit(localCommit), suffix)
}

func formatShellVersion() string {
	isNix := isNixInstall()
	var pkgName, pkgVer string
	if !isNix {
		pkgName, pkgVer = hostenv.Detect().MatusPackage()
	}
	localCommit := resolveLocalCommit(commit)
	var remoteRev string
	cleanLocal := strings.TrimSuffix(localCommit, "-dirty")
	if cleanLocal != "" && cleanLocal != "unstable" {
		remoteRev = dots.GitRemoteHeadRev("", matusShellRepoURL, 3*time.Second)
	}
	return formatShellStatusLine(isNix, pkgName, pkgVer, version, localCommit, remoteRev)
}

func printVersion() {
	var (
		shellLine string
		dotsLine  string
		wg        sync.WaitGroup
	)
	wg.Add(2)
	go func() {
		defer wg.Done()
		shellLine = formatShellVersion()
	}()
	go func() {
		defer wg.Done()
		dotsLine = formatDotsVersion()
	}()
	wg.Wait()

	fmt.Printf("matus %s\n", version)
	fmt.Println(shellLine)
	fmt.Println(dotsLine)
	fmt.Println(depVersion("qs", "--version"))
	fmt.Println(depVersion("hyprctl", "version"))
	fmt.Println(depVersion("matugen", "--version"))
	fmt.Println(depVersion("skwd-walld", "--version"))
}

type command struct {
	name  string
	group string // root-help section; short == "" hides the command from root help
	short string
	help  string
	run   func([]string)
}

const runHelp = `Usage:
  matus run [options] [-- qs-args...]

Start daemon socket server and supervise Quickshell. Arguments after
-- are passed verbatim to Quickshell.

Options:
  -d, --detach        Run daemon and Quickshell in the background (detached session)
  -v, --verbose       Enable verbose diagnostic logging
  -q, --quiet         Quiet mode (log errors only)
      --log-times     Include microsecond timestamps in log output
  -s, --socket <path> Custom Unix socket path (or --socket=<path>;
                        default: $XDG_RUNTIME_DIR/matus.sock)
      --no-qs         Run daemon server only without launching Quickshell
`

const killHelp = `Usage:
  matus kill [options]

Stop the whole matus unit: daemon(s), Quickshell, and their subprocesses
(including orphans left by previous instances). Sends SIGTERM to the
daemon(s), waits up to 3s, then SIGKILLs any survivors. Detached
recordings are not touched.

Options:
  -f, --force         Skip the grace period and SIGKILL immediately
`

const restartHelp = `Usage:
  matus restart [options] [-- qs-args...]

Stop the running matus unit (daemon, Quickshell, and subprocesses) and
start a fresh detached session (equivalent to 'matus kill && matus run -d').

If no run options or Quickshell args are passed, the previous daemon's
flags and Quickshell target are preserved.

Options:
  -f, --force         Skip the kill grace period and SIGKILL immediately
  -v, --verbose       Enable verbose diagnostic logging
  -q, --quiet         Quiet mode (log errors only)
      --log-times     Include microsecond timestamps in log output
  -s, --socket <path> Custom Unix socket path (or --socket=<path>;
                        default: $XDG_RUNTIME_DIR/matus.sock)
      --no-qs         Run daemon server only without launching Quickshell
`

const doctorHelp = `Usage:
  matus doctor [options]

Check Arch Linux dependencies, fonts, compiled shaders, permissions,
Wayland/Hyprland session environment, and daemon runtime health.

Options:
      --json          Output check results as JSON
      --no-color      Disable ANSI color output
`

const logsHelp = `Usage:
  matus logs [options]

View or stream matus daemon log output.

Options:
  -f, --follow        Stream new log lines continuously (tail -f)
  -n, --lines <num>   Number of recent log lines to display (default: 50)
  -o, --old           View logs from the previous daemon session (matus.log.old)
  -c, --clear         Truncate and clear the log file
  -p, --path          Print absolute path to the log file
`

const screenshotHelp = `Usage:
  matus screenshot [-r|--region]

Capture a screenshot. Uses the shell AreaPicker when Matushell is active,
or falls back to slurp + native Wayland screencopy when inactive.

Options:
  -r, --region    Select a region (AreaPicker when active, slurp when inactive)
`

const recordHelp = `Usage:
  matus record [options|command]

Control screen recording via gpu-screen-recorder. Uses the shell AreaPicker
when Matushell is active, or falls back to slurp + detached gpu-screen-recorder
with settings from config.json when inactive.

Commands:
  (no args)       Toggle fullscreen recording on the focused monitor
  -r, --region    Select a region to record (toggles off if already recording)
  stop            Stop active recording
  pause           Toggle pause on active recording
  status          Print current recording status
`

const shellHelp = `Usage:
  matus shell                              List registered IPC targets and methods
  matus shell <target> <method> [args...]  Invoke an IPC method directly

Targets:
  wallpaper   set <path>, apply <path>, current, random, preview <path>,
              stop-preview, pause, resume, toggle-pause, toggle,
              enable, disable, status
  theme       get-mode, set-mode <dark|light|smart>, toggle,
              get-scheme-type, set-scheme-type <type>, get-scheme-types,
              recolor, status
  dnd         enable, disable, toggle, status
  gamemode    enable, disable, toggle, status
  keepawake   enable, disable, toggle, status
  cava        enable, disable, toggle, status
  lock        lock, status
  nightlight  enable, disable, toggle, set-enabled, status
  overview    toggle, open, close
  screenshot  fullscreen, region
  record      fullscreen, region, stop, pause, status
`

const versionHelp = `Usage:
  matus version

Print the matus version and the versions of its hard dependencies
(qs, hyprctl, matugen, skwd-walld).
`

const helpHelp = `Usage:
  matus help [command]

Print root help, or help for a command.
`

const skwdHelp = `Usage:
  matus skwd [command] [args...]

Control and inspect the skwd-walld wallpaper daemon via the matus daemon.

Commands:
  status                   Query walld supervision, socket connection, and output status
  pause                    Pause animated wallpaper playback on all outputs
  resume                   Resume animated wallpaper playback on all outputs
  apply <path> [-o OUT]    Apply wallpaper (still/GIF/video) to an output (default: all)
  stop                     Unload skwd-walld entirely (frees renderer VRAM; respawns suppressed)
  start                    Respawn skwd-walld after a stop (reconciliation re-applies the wallpaper)
`

const clipnotifyHelp = `Usage:
  matus clipnotify

Internal hook run by 'wl-paste --watch' for clipboard notifications.
Not an interactive command.
`

func commandList() []command {
	return []command{
		{name: "run", group: "Daemon", short: "Start daemon and supervise Quickshell", help: runHelp, run: handleRun},
		{name: "restart", group: "Daemon", short: "Stop and restart daemon and Quickshell in background", help: restartHelp, run: handleRestart},
		{name: "kill", group: "Daemon", short: "Stop daemon and Quickshell", help: killHelp, run: handleKill},
		{name: "doctor", group: "Daemon", short: "Check Arch dependencies, fonts, shaders, and runtime health", help: doctorHelp, run: handleDoctor},
		{name: "setup", group: "Setup", short: "Interactively install optional Matushell dotfiles (TUI)", help: setup.SetupHelp, run: handleSetup},
		{name: "update", group: "Setup", short: "Update system (matus-shell-git / matus-shell) and optionally update dotfiles (TUI)", help: setup.UpdateHelp, run: handleUpdate},
		{name: "logs", group: "Daemon", short: "View or follow daemon logs", help: logsHelp, run: handleLogs},
		{name: "screenshot", group: "Capture", short: "Capture fullscreen or region screenshot", help: screenshotHelp, run: handleScreenshot},
		{name: "record", group: "Capture", short: "Start, stop, pause, or inspect screen recording", help: recordHelp, run: handleRecord},
		{name: "shell", group: "Shell", short: "Invoke a shell IPC target: matus shell <target> <method> [args...]", help: shellHelp, run: handleShell},
		{name: "version", short: "Print version", help: versionHelp, run: handleVersion},
		{name: "help", short: "Help for matus or a command", help: helpHelp, run: runHelpCommand},
		{name: "skwd", help: skwdHelp, run: handleSkwd},
		{name: "clipnotify", help: clipnotifyHelp, run: handleClipnotify},
	}
}

func findCommand(name string) *command {
	list := commandList()
	for i := range list {
		if list[i].name == name {
			return &list[i]
		}
	}
	return nil
}

func printUsage() {
	fmt.Printf("matus %s — Matushell Go Daemon & CLI\n\nUsage:\n  matus <command> [args...]\n", version)
	for _, group := range []string{"Daemon", "Setup", "Capture", "Shell", ""} {
		var entries []command
		for _, cmd := range commandList() {
			if cmd.group == group && cmd.short != "" {
				entries = append(entries, cmd)
			}
		}
		if len(entries) == 0 {
			continue
		}
		if group != "" {
			fmt.Printf("\n%s:\n", group)
		}
		for _, cmd := range entries {
			fmt.Printf("  %-12s %s\n", cmd.name, cmd.short)
		}
	}
}

func printHelp(topic string) {
	if cmd := findCommand(topic); cmd != nil {
		fmt.Print(cmd.help)
		return
	}
	printUsage()
}

func runHelpCommand(args []string) {
	if len(args) > 1 {
		usageError("help", "usage: matus help [command]")
	}
	if len(args) == 1 {
		if findCommand(args[0]) == nil {
			unknownCommand(args[0])
		}
		printHelp(args[0])
		return
	}
	printUsage()
}

func isHelpFlag(arg string) bool {
	return arg == "-h" || arg == "--help" || arg == "help"
}

// usageError reports a command-line usage mistake and exits 2.
func usageError(command, format string, args ...any) {
	fmt.Fprintf(os.Stderr, "matus %s: %s\nRun 'matus %s --help' for usage.\n", command, fmt.Sprintf(format, args...), command)
	os.Exit(2)
}

func unknownCommand(arg string) {
	fmt.Fprintf(os.Stderr, "matus: unknown command %q\n", arg)
	if suggestion := closestCommand(arg); suggestion != "" {
		fmt.Fprintf(os.Stderr, "\nDid you mean %q?\n", suggestion)
	}
	fmt.Fprintln(os.Stderr, "\nRun 'matus --help' for usage.")
	os.Exit(2)
}

func closestCommand(arg string) string {
	best := ""
	bestDist := 3 // distances >= 3 never suggest
	for _, cmd := range commandList() {
		d := levenshtein(arg, cmd.name)
		if strings.HasPrefix(cmd.name, arg) || strings.HasPrefix(arg, cmd.name) {
			d = min(d, 1)
		}
		if d < bestDist {
			best, bestDist = cmd.name, d
		}
	}
	return best
}

func levenshtein(a, b string) int {
	prev := make([]int, len(b)+1)
	for j := range prev {
		prev[j] = j
	}
	for i := 1; i <= len(a); i++ {
		cur := make([]int, len(b)+1)
		cur[0] = i
		for j := 1; j <= len(b); j++ {
			cost := 1
			if a[i-1] == b[j-1] {
				cost = 0
			}
			cur[j] = min(prev[j]+1, min(cur[j-1]+1, prev[j-1]+cost))
		}
		prev = cur
	}
	return prev[len(b)]
}

// kebabToCamel converts a kebab-case IPC method name to the camelCase
// identifier Quickshell handlers register (stop-preview -> stopPreview).
// Names without hyphens pass through unchanged.
func kebabToCamel(s string) string {
	if !strings.Contains(s, "-") {
		return s
	}
	parts := strings.Split(s, "-")
	var b strings.Builder
	b.WriteString(parts[0])
	for _, p := range parts[1:] {
		if p == "" {
			continue
		}
		b.WriteString(strings.ToUpper(p[:1]) + p[1:])
	}
	return b.String()
}

func main() {
	if len(os.Args) < 2 {
		printUsage()
		return
	}

	arg := os.Args[1]
	switch arg {
	case "-h", "--help":
		if len(os.Args) > 3 {
			usageError("help", "usage: matus --help [command]")
		}
		if len(os.Args) > 2 {
			if findCommand(os.Args[2]) == nil {
				unknownCommand(os.Args[2])
			}
			printHelp(os.Args[2])
		} else {
			printUsage()
		}
		return
	case "-v", "--version":
		if len(os.Args) > 2 {
			usageError("version", "unknown argument %q", os.Args[2])
		}
		printVersion()
		return
	}

	cmd := findCommand(arg)
	if cmd == nil {
		unknownCommand(arg)
	}

	args := os.Args[2:]
	if len(args) > 0 && isHelpFlag(args[0]) {
		fmt.Print(cmd.help)
		return
	}
	cmd.run(args)
}

type runOptions struct {
	verbose       bool
	quiet         bool
	logTimes      bool
	detach        bool
	noQs          bool
	dev           bool
	force         bool
	socketPath    string
	explicitFlags []string
	qsArgs        []string
	hasDoubleDash bool
}

// parseRunFlags parses daemon flags for `matus run` (allowForce=false) and
// `matus restart` (allowForce=true) up to "--"; everything after "--" is
// preserved verbatim in qsArgs.
func parseRunFlags(args []string, allowForce bool) (runOptions, error) {
	opts := runOptions{
		socketPath: supervisor.DefaultSocketPath(),
	}

	for i := 0; i < len(args); i++ {
		arg := args[i]
		switch {
		case arg == "--":
			opts.hasDoubleDash = true
			opts.qsArgs = append(opts.qsArgs, args[i+1:]...)
			return opts, nil
		case allowForce && (arg == "-f" || arg == "--force"):
			opts.force = true
		case arg == "-v" || arg == "--verbose":
			opts.verbose = true
			opts.explicitFlags = append(opts.explicitFlags, arg)
		case arg == "-q" || arg == "--quiet":
			opts.quiet = true
			opts.explicitFlags = append(opts.explicitFlags, arg)
		case arg == "--log-times":
			opts.logTimes = true
			opts.explicitFlags = append(opts.explicitFlags, arg)
		case arg == "-d" || arg == "--detach":
			opts.detach = true
		case arg == "--no-qs":
			opts.noQs = true
			opts.explicitFlags = append(opts.explicitFlags, arg)
		case arg == "--dev":
			opts.dev = true
			opts.explicitFlags = append(opts.explicitFlags, arg)
		case arg == "-s" || arg == "--socket":
			if i+1 >= len(args) || args[i+1] == "" {
				return opts, fmt.Errorf("%s requires a path", arg)
			}
			opts.socketPath = args[i+1]
			opts.explicitFlags = append(opts.explicitFlags, arg, args[i+1])
			i++
		case strings.HasPrefix(arg, "--socket="):
			opts.socketPath = strings.TrimPrefix(arg, "--socket=")
			if opts.socketPath == "" {
				return opts, fmt.Errorf("--socket requires a path")
			}
			opts.explicitFlags = append(opts.explicitFlags, arg)
		default:
			return opts, fmt.Errorf("unknown flag %q (Quickshell args go after --)", arg)
		}
	}

	return opts, nil
}

func startDaemonServices(socketPath string) (func(), error) {
	srv := server.New(socketPath)
	if err := srv.Start(); err != nil {
		logger.Errorf("Main", "Failed to start socket server: %v", err)
		return nil, err
	}

	metricsCollector := metrics.New(srv, 2000*time.Millisecond)
	metricsCollector.Start()

	skwdService := skwd.New(srv)
	matugenService := matugen.New(srv, skwdService.ResolveImage)
	weatherService := weather.New(srv)
	lyricsService := lyrics.New(srv)
	mprisService := mpris.New(srv)
	displayService := display.New(srv)
	powerService := power.New(srv)
	nightlightService := nightlight.New(srv)
	recorderService := recorder.New(srv)
	cavaService := cava.New(srv)
	clipboardService := clipboard.New(srv)
	keyboardService := keyboard.New(srv)
	screenshotService := screenshot.New(srv)
	hyprlandService := hyprland.New(srv)

	cleanup := func() {
		hyprlandService.Close()
		screenshotService.Close()
		keyboardService.Close()
		clipboardService.Close()
		cavaService.Close()
		recorderService.Close()
		nightlightService.Close()
		powerService.Close()
		displayService.Close()
		mprisService.Close()
		lyricsService.Close()
		weatherService.Close()
		matugenService.Close()
		skwdService.Close()
		metricsCollector.Stop()
		_ = srv.Close()
	}
	return cleanup, nil
}

func handleRun(args []string) {
	opts, err := parseRunFlags(args, false)
	if err != nil {
		usageError("run", "%s", err)
	}

	mgr := supervisor.NewManager()
	res, err := mgr.Run(supervisor.RunOptions{
		Version:    version,
		Verbose:    opts.verbose,
		Quiet:      opts.quiet,
		LogTimes:   opts.logTimes,
		Detach:     opts.detach,
		NoQS:       opts.noQs,
		Dev:        opts.dev,
		SocketPath: opts.socketPath,
		RawArgs:    args,
		QSArgs:     opts.qsArgs,
	}, startDaemonServices)
	if err != nil {
		fmt.Fprintf(os.Stderr, "%v\n", err)
		os.Exit(1)
	}
	printDetachedStart(res)
}

func handleLogs(args []string) {

	logPath := supervisor.LogPath()
	var follow bool
	var clear bool
	var showPath bool
	var showOld bool
	linesCount := 50

	for i := 0; i < len(args); i++ {
		arg := args[i]
		switch arg {
		case "-f", "--follow":
			follow = true
		case "-c", "--clear":
			clear = true
		case "-o", "--old":
			showOld = true
		case "-p", "--path":
			showPath = true
		case "-n", "--lines":
			if i+1 >= len(args) {
				usageError("logs", "%s requires a number", arg)
			}
			n, err := strconv.Atoi(args[i+1])
			if err != nil || n <= 0 {
				usageError("logs", "invalid lines count %q", args[i+1])
			}
			linesCount = n
			i++
		default:
			usageError("logs", "unknown flag %q", arg)
		}
	}

	if showOld {
		logPath = logPath + ".old"
	}

	if showPath {
		fmt.Println(logPath)
		return
	}

	if clear {
		if err := os.Truncate(supervisor.LogPath(), 0); err != nil && !os.IsNotExist(err) {
			fmt.Fprintf(os.Stderr, "Error clearing log file: %v\n", err)
			os.Exit(1)
		}
		_ = os.Remove(supervisor.LogPath() + ".old")
		fmt.Println("matus log files cleared")
		return
	}

	if _, err := os.Stat(logPath); os.IsNotExist(err) {
		if showOld {
			fmt.Fprintf(os.Stderr, "No previous session log file found at %s\n", logPath)
		} else {
			fmt.Fprintf(os.Stderr, "No log file found at %s\n", logPath)
		}
		return
	}

	if follow {
		if tailBin, err := exec.LookPath("tail"); err == nil {
			cmd := exec.Command(tailBin, "-n", strconv.Itoa(linesCount), "-f", logPath)
			cmd.Stdout = os.Stdout
			cmd.Stderr = os.Stderr
			cmd.Stdin = os.Stdin
			_ = cmd.Run()
			return
		}

		file, err := os.Open(logPath)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error opening log file: %v\n", err)
			return
		}
		defer file.Close()

		scanner := bufio.NewScanner(file)
		for scanner.Scan() {
			fmt.Println(scanner.Text())
		}
		for {
			for scanner.Scan() {
				fmt.Println(scanner.Text())
			}
			time.Sleep(200 * time.Millisecond)
		}
	} else {
		data, err := os.ReadFile(logPath)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error reading log file: %v\n", err)
			return
		}
		trimmed := strings.TrimRight(string(data), "\n")
		if len(trimmed) == 0 {
			fmt.Println("(log file is empty)")
			return
		}
		allLines := strings.Split(trimmed, "\n")
		start := 0
		if len(allLines) > linesCount {
			start = len(allLines) - linesCount
		}
		for _, l := range allLines[start:] {
			fmt.Println(l)
		}
	}
}

func handleKill(args []string) {
	var force bool
	for _, a := range args {
		switch a {
		case "-f", "--force":
			force = true
		default:
			usageError("kill", "unknown flag %q", a)
		}
	}

	res, err := supervisor.NewManager().Kill(force)
	printKillResult(res)
	if err != nil {
		fmt.Fprintf(os.Stderr, "matus kill: %v\n", err)
		os.Exit(1)
	}
}

func handleRestart(args []string) {
	opts, err := parseRunFlags(args, true)
	if err != nil {
		usageError("restart", "%s", err)
	}

	res, err := supervisor.NewManager().Restart(supervisor.RestartOptions{
		Version:       version,
		Force:         opts.force,
		ExplicitFlags: opts.explicitFlags,
		QSArgs:        opts.qsArgs,
		HasExplicitQS: opts.hasDoubleDash,
		SocketPath:    opts.socketPath,
	}, startDaemonServices)
	if res != nil {
		printKillResult(res.Kill)
	}
	if err != nil {
		fmt.Fprintf(os.Stderr, "matus restart: %v\n", err)
		os.Exit(1)
	}
	if res != nil {
		printDetachedStart(res.Run)
	}
}

func runQuickshellIpc(subcmd string, extraArgs ...string) ([]byte, error) {
	qsBin, err := exec.LookPath("qs")
	if err != nil {
		return nil, fmt.Errorf("qs binary not found in PATH: %w", err)
	}

	cmdArgs := append(supervisor.NewManager().QSTargetArgs(), "ipc", subcmd)
	cmdArgs = append(cmdArgs, extraArgs...)
	cmd := exec.Command(qsBin, cmdArgs...)
	cmd.Stdin = os.Stdin

	out, err := cmd.CombinedOutput()
	if err != nil {
		outStr := string(out)
		if strings.Contains(outStr, "No running instances") {
			return nil, fmt.Errorf("quickshell is not currently running")
		}
		return nil, fmt.Errorf("%s", strings.TrimSpace(outStr))
	}

	trimmed := strings.TrimSpace(string(out))
	if strings.HasPrefix(trimmed, "error:") || strings.Contains(trimmed, "Function not found") || strings.Contains(trimmed, "Target not found") {
		return nil, fmt.Errorf("%s", trimmed)
	}

	return out, nil
}

func execIpcCall(target, method string, extraArgs ...string) error {
	callArgs := append([]string{target, method}, extraArgs...)
	out, err := runQuickshellIpc("call", callArgs...)
	if err != nil {
		fmt.Fprintf(os.Stderr, "Error: %v\n", err)
		return err
	}
	if len(out) > 0 {
		fmt.Print(string(out))
	}
	return nil
}

func handleShell(args []string) {
	if len(args) == 0 {
		out, err := runQuickshellIpc("show")
		if err != nil {
			fmt.Printf("Quickshell is not currently running.\n\n")
			fmt.Print(shellHelp)
			return
		}
		fmt.Print(string(out))
		return
	}

	if len(args) < 2 {
		usageError("shell", "usage: matus shell <target> <method> [args...]")
	}

	if err := execIpcCall(args[0], kebabToCamel(args[1]), args[2:]...); err != nil {
		os.Exit(1)
	}
}

func sendDaemonAction(action string, params map[string]any) ([]byte, error) {
	return sendDaemonActionTimeout(action, params, 5*time.Second)
}

// sendDaemonActionTimeout is sendDaemonAction with an explicit reply deadline.
// skwd_apply waits out walld's cold boot (spawn + waitConnected plus the
// wall.apply call), so its reply can legitimately exceed the default 5s —
// a too-short deadline would print an error while the apply still succeeds.
func sendDaemonActionTimeout(action string, params map[string]any, timeout time.Duration) ([]byte, error) {
	return server.Call(supervisor.DefaultSocketPath(), action, params, timeout)
}

func handleSkwd(args []string) {

	action := "status"
	if len(args) > 0 {
		action = args[0]
	}
	if action != "apply" && len(args) > 1 {
		usageError("skwd", "%s takes no arguments", action)
	}

	switch action {
	case "status":
		resp, err := sendDaemonAction("skwd_status", nil)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error: %v\n", err)
			os.Exit(1)
		}
		var msg server.OutgoingMessage
		_ = json.Unmarshal(resp, &msg)
		pretty, _ := json.MarshalIndent(msg.Data, "", "  ")
		fmt.Println(string(pretty))

	case "pause":
		resp, err := sendDaemonAction("skwd_set_paused", map[string]any{"paused": true})
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error: %v\n", err)
			os.Exit(1)
		}
		fmt.Printf("skwd-walld paused: %s\n", strings.TrimSpace(string(resp)))

	case "resume":
		resp, err := sendDaemonAction("skwd_set_paused", map[string]any{"paused": false})
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error: %v\n", err)
			os.Exit(1)
		}
		fmt.Printf("skwd-walld resumed: %s\n", strings.TrimSpace(string(resp)))

	case "apply":
		if len(args) < 2 {
			usageError("skwd", "usage: matus skwd apply <path> [-o <output>]")
		}
		path := resolveWallpaperPath(args[1])
		output := "*"
		for i := 2; i < len(args); i++ {
			switch {
			case args[i] == "-o" || args[i] == "--output":
				if i+1 >= len(args) {
					usageError("skwd", "%s requires an output name", args[i])
				}
				output = args[i+1]
				i++
			default:
				usageError("skwd", "unknown argument %q", args[i])
			}
		}
		resp, err := sendDaemonActionTimeout("skwd_apply", map[string]any{
			"path":   path,
			"output": output,
		}, 15*time.Second)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error: %v\n", err)
			os.Exit(1)
		}
		fmt.Printf("skwd apply: %s\n", strings.TrimSpace(string(resp)))

	case "stop":
		// Full unload (skwd_shutdown): walld and its renderers are killed and
		// respawns suppressed — unlike the playback pause/resume verbs above,
		// this frees the renderer's VRAM until 'matus skwd start'.
		resp, err := sendDaemonAction("skwd_shutdown", nil)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error: %v\n", err)
			os.Exit(1)
		}
		fmt.Printf("skwd-walld unloaded (VRAM reclaimed): %s\n", strings.TrimSpace(string(resp)))

	case "start":
		resp, err := sendDaemonAction("skwd_resume", nil)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error: %v\n", err)
			os.Exit(1)
		}
		fmt.Printf("skwd-walld respawned: %s\n", strings.TrimSpace(string(resp)))

	default:
		usageError("skwd", "unknown action %q", action)
	}
}

func handleScreenshot(args []string) {
	region := false
	for _, arg := range args {
		switch arg {
		case "-r", "--region":
			region = true
		default:
			usageError("screenshot", "unknown option %q", arg)
		}
	}

	method := "fullscreen"
	if region {
		method = "region"
	}
	if _, err := runQuickshellIpc("call", "screenshot", method); err == nil {
		return
	}

	// Shell is inactive: capture directly via wlr_screencopy (+ slurp for -r).
	var (
		data *screenshot.SnipDoneData
		err  error
	)
	if region {
		x, y, w, h, sErr := screenshot.RunSlurp()
		if sErr != nil {
			if errors.Is(sErr, screenshot.ErrCancelled) {
				return
			}
			fmt.Fprintf(os.Stderr, "Error: %v\n", sErr)
			os.Exit(1)
		}
		data, err = screenshot.CaptureRegionStandalone(x, y, w, h, "")
	} else {
		data, err = screenshot.CaptureFullscreenStandalone("")
	}
	if err != nil {
		fmt.Fprintf(os.Stderr, "Error: %v\n", err)
		os.Exit(1)
	}

	fmt.Println(data.Path)
	if swappyBin, err := exec.LookPath("swappy"); err == nil {
		_ = screenshot.EnsureSwappyConfig("")
		cmd := exec.Command(swappyBin, "-f", data.Path)
		cmd.SysProcAttr = &syscall.SysProcAttr{Setsid: true}
		_ = cmd.Start()
	} else {
		_ = exec.Command("notify-send", "-a", "ScreenSnip", "-i", "file://"+data.Path, "-t", "5000", "Screenshot ready", data.Path).Start()
	}
}

func handleRecord(args []string) {
	region := false
	action := ""
	for _, arg := range args {
		switch arg {
		case "-r", "--region":
			region = true
		case "stop", "pause", "status":
			action = arg
		default:
			usageError("record", "unknown argument %q", arg)
		}
	}

	if action != "" {
		if out, err := runQuickshellIpc("call", "record", action); err == nil {
			if len(out) > 0 {
				fmt.Print(string(out))
			}
			return
		}
		switch action {
		case "stop":
			stopped, err := recorder.StopRunning()
			if err != nil {
				fmt.Fprintf(os.Stderr, "Error stopping recording: %v\n", err)
				os.Exit(1)
			}
			if stopped {
				fmt.Println("stopped")
			} else {
				fmt.Println("idle")
			}
		case "pause":
			toggled, err := recorder.TogglePauseRunning()
			if err != nil {
				fmt.Fprintf(os.Stderr, "Error toggling pause: %v\n", err)
				os.Exit(1)
			}
			if toggled {
				fmt.Println("toggled")
			} else {
				fmt.Println("idle")
			}
		case "status":
			pid, started, outPath := recorder.FindRunning()
			if pid == 0 {
				fmt.Println("idle")
				return
			}
			elapsed := recorder.FormatElapsed(int(time.Since(started).Seconds()))
			if outPath != "" {
				fmt.Printf("recording %s (pid %d) -> %s\n", elapsed, pid, outPath)
			} else {
				fmt.Printf("recording %s (pid %d)\n", elapsed, pid)
			}
		}
		return
	}

	method := "fullscreen"
	if region {
		method = "region"
	}
	if _, err := runQuickshellIpc("call", "record", method); err == nil {
		return
	}

	// Shell is inactive: toggle off if already recording, otherwise launch detached gpu-screen-recorder.
	if pid, _, _ := recorder.FindRunning(); pid != 0 {
		if _, err := recorder.StopRunning(); err != nil {
			fmt.Fprintf(os.Stderr, "Error stopping recording: %v\n", err)
			os.Exit(1)
		}
		fmt.Println("stopped")
		return
	}

	req := recorder.LoadRecordingConfig("")
	if region {
		x, y, w, h, err := screenshot.RunSlurp()
		if err != nil {
			if errors.Is(err, screenshot.ErrCancelled) {
				return
			}
			fmt.Fprintf(os.Stderr, "Error: %v\n", err)
			os.Exit(1)
		}
		evenW := max(2, (w/2)*2)
		evenH := max(2, (h/2)*2)
		req.Mode = "region"
		req.Region = fmt.Sprintf("%dx%d+%d+%d", evenW, evenH, x, y)
	} else {
		req.Mode = "fullscreen"
		if monitors, err := screenshot.QueryHyprlandMonitors(); err == nil {
			req.Monitor = screenshot.FocusedMonitorName(monitors)
		}
	}

	_, outPath, err := recorder.StartDetached(req, "")
	if err != nil {
		fmt.Fprintf(os.Stderr, "Error starting recording: %v\n", err)
		os.Exit(1)
	}
	fmt.Println(outPath)
	_ = exec.Command("notify-send", "-a", "ScreenRecorder", "-t", "4000", "Recording started", filepath.Base(outPath)).Start()
}

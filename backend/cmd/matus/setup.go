package main

import (
	"fmt"
	"os"
	"os/exec"
	"slices"
	"strings"

	"matus/internal/dots"
	"matus/internal/supervisor"
)

const discordInviteURL = "https://discord.gg/cqfYA2FuGh"

const setupHelp = `Usage:
  matus setup [options]

Interactively pick and install optional Matushell dotfiles from matus-dots
into $HOME with automatic timestamped backups. Strictly user-space (no sudo).

Options:
      --all               Install all default dotfile components non-interactively
      --only <ids>        Install specific comma-separated component IDs (e.g. hypr,matugen)
      --with-tapes        Install all dots using 'tapes'
      --no-install-deps   Do not auto-install missing optional dotfile packages
`

const updateHelp = `Usage:
  matus update [options]

Update system (and matus-shell-git / matus-shell) via paru/yay, optionally
pull and selectively update matus-dots, and offer to restart the running matus daemon.

Options:
      --helper <bin>      AUR helper to use (default: auto-detect paru or yay)
      --skip-pkg          Skip AUR package upgrade
      --dots              Update dots without prompting
      --no-dots           Skip dots update
      --no-install-deps   Do not auto-install missing optional dotfile packages
`

func ansiPaint(code, s string) string {
	return ansiPaintStream(os.Stdout, code, s)
}

func ansiPaintErr(code, s string) string {
	return ansiPaintStream(os.Stderr, code, s)
}

func ansiPaintStream(f *os.File, code, s string) string {
	if !shouldUseColor(f) {
		return s
	}
	return code + s + "\033[0m"
}

func resolveDotsWithUI(override string, syncOnline bool) (string, string, error) {
	if isTTY(os.Stdout) {
		return dots.RunSyncTUI(override, syncOnline)
	}
	return dots.ResolveDotsDir(override, syncOnline)
}

func handleSetup(args []string) {
	var (
		all           bool
		onlyCSV       string
		withTapes     bool
		dryRun        bool
		noInstallDeps bool
		dotsDir       string
	)

	for i := 0; i < len(args); i++ {
		arg := args[i]
		switch {
		case arg == "--all":
			all = true
		case arg == "--with-tapes":
			withTapes = true
		case arg == "--dry-run":
			dryRun = true
		case arg == "--no-install-deps":
			noInstallDeps = true
		case arg == "--only":
			if i+1 >= len(args) {
				usageError("setup", "--only requires comma-separated component IDs")
			}
			i++
			onlyCSV = args[i]
		case strings.HasPrefix(arg, "--only="):
			onlyCSV = strings.TrimPrefix(arg, "--only=")
		case arg == "--dots-dir":
			if i+1 >= len(args) {
				usageError("setup", "--dots-dir requires a path")
			}
			i++
			dotsDir = args[i]
		case strings.HasPrefix(arg, "--dots-dir="):
			dotsDir = strings.TrimPrefix(arg, "--dots-dir=")
		default:
			usageError("setup", "unknown flag %q", arg)
		}
	}

	resolvedDir, source, err := resolveDotsWithUI(dotsDir, true)
	if err != nil {
		fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "Error:"), err)
		os.Exit(1)
	}
	fmt.Printf("%s %s %s\n",
		ansiPaint("\033[36m", "◆"),
		ansiPaint("\033[1m", fmt.Sprintf("matus-dots (%s):", source)),
		ansiPaint("\033[2m", resolvedDir),
	)

	if withTapes {
		manifest, err := dots.LoadManifest(resolvedDir)
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s could not load manifest for optional dependency check: %v\n",
				ansiPaintErr("\033[33m", "⚠"),
				err,
			)
		}
		installDeps := true
		if !dryRun && isTTY(os.Stdout) && manifest != nil {
			confirmed, err := dots.RunMissingDepsTUI(resolvedDir, manifest.Components, "Matushell Setup", detectSetupEnv())
			if err != nil {
				fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "TUI error:"), err)
				os.Exit(1)
			}
			installDeps = confirmed
		}
		runTapesInstall(resolvedDir, manifest, dryRun, noInstallDeps, installDeps)
		return
	}

	manifest, err := dots.LoadManifest(resolvedDir)
	if err != nil {
		fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "Error:"), err)
		os.Exit(1)
	}

	var chosen []dots.Component
	switch {
	case onlyCSV != "":
		want := make(map[string]bool)
		for _, id := range strings.Split(onlyCSV, ",") {
			id = strings.TrimSpace(id)
			if id != "" {
				want[id] = true
			}
		}
		for _, c := range manifest.Components {
			if want[c.ID] {
				chosen = append(chosen, c)
				delete(want, c.ID)
			}
		}
		if len(want) > 0 {
			var unknown []string
			for id := range want {
				unknown = append(unknown, id)
			}
			fmt.Fprintf(os.Stderr, "%s unknown component ID(s): %s\n", ansiPaintErr("\033[1;31m", "Error:"), strings.Join(unknown, ", "))
			os.Exit(1)
		}
	case all:
		for _, c := range manifest.Components {
			if c.Default {
				chosen = append(chosen, c)
			}
		}
	default:
		var (
			useTapes  bool
			confirmed bool
		)
		chosen, useTapes, confirmed, err = dots.RunSetupChoiceTUI(resolvedDir, manifest, "Matushell Setup", detectSetupEnv())
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "TUI error:"), err)
			os.Exit(1)
		}
		if !confirmed {
			fmt.Println(ansiPaint("\033[2m", "Setup cancelled."))
			return
		}
		if useTapes {
			runTapesInstall(resolvedDir, manifest, dryRun, noInstallDeps, true)
			return
		}
		if len(chosen) == 0 {
			fmt.Println(ansiPaint("\033[2m", "Setup cancelled."))
			return
		}
	}

	applyAndReport(resolvedDir, chosen, dryRun, noInstallDeps)
}

func runTapesInstall(resolvedDir string, manifest *dots.Manifest, dryRun, noInstallDeps, installDeps bool) {
	if _, err := dots.FindTapesBin(); err != nil {
		if dryRun {
			fmt.Println(ansiPaint("\033[36m", "[dry-run]"), "tapes not found; would install via:", dots.TapesInstallCmd)
		} else {
			fmt.Printf("%s %s\n",
				ansiPaint("\033[36m", "◆"),
				ansiPaint("\033[1m", "tapes not found — installing…"),
			)
			fmt.Printf("  %s %s\n", ansiPaint("\033[2m", "cmd:"), dots.TapesInstallCmd)
			if _, err := dots.InstallTapes(); err != nil {
				fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "Error:"), err)
				os.Exit(1)
			}
		}
	}

	backups, err := dots.ApplyWithTapes(resolvedDir, dryRun)
	for _, backupPath := range backups {
		fmt.Printf("      %s %s\n", ansiPaint("\033[33m", "backup:"), backupPath)
	}
	if err != nil {
		fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "Error:"), err)
		os.Exit(1)
	}
	if dryRun {
		fmt.Println(ansiPaint("\033[36m", "[dry-run]"), "Would run tapes install from", resolvedDir)
	} else {
		fmt.Println(ansiPaint("\033[32m", "✓"), "Installed dots via tapes.")
	}
	if manifest != nil {
		if !dryRun {
			allIDs := make([]string, 0, len(manifest.Components))
			for _, c := range manifest.Components {
				allIDs = append(allIDs, c.ID)
			}
			prev := dots.LoadState()
			_ = dots.SaveState(dots.State{
				LastRev:      dots.GitHeadRev(resolvedDir),
				InstalledIDs: dots.MergeStateIDs(prev.InstalledIDs, allIDs),
			})
		}
		if installDeps {
			handleMissingOptionalDeps(manifest.Components, dryRun, noInstallDeps)
		} else {
			fmt.Println(ansiPaint("\033[2m", "Skipped optional package installation."))
		}
	}
	if !dryRun {
		reloadHyprlandFinal()
		fmt.Printf("\n%s %s\n", ansiPaint("\033[36m", "◆"), ansiPaint("\033[1m", "Running matus doctor…"))
		exitCode := executeDoctor(nil)
		printDiscordInvite()
		if exitCode != 0 {
			os.Exit(exitCode)
		}
	}
}

// buildUpdatePlan builds the non-interactive update plan.
// On non-Arch systems without pacman, package upgrades are auto-skipped,
// but a running daemon is still restarted unless the user passed --skip-pkg.
func buildUpdatePlan(hasPacman, skipPkg, daemonRunning bool, helper, wantDots string) dots.UpdatePlan {
	return dots.UpdatePlan{
		UpgradePackage: hasPacman && !skipPkg && helper != "",
		UpdateDots:     wantDots != "no",
		RestartDaemon:  !skipPkg && daemonRunning,
	}
}

func nonArchUpdateHint(isNix bool) string {
	if isNix {
		return "Nix install detected: skipping package update (run 'nix flake update matus-shell' and rebuild to update matus-shell)."
	}
	return "Non-Arch system detected: skipping package update (run 'git pull && make build' in your clone to update matus-shell)."
}

func handleUpdate(args []string) {
	var (
		helper        string
		skipPkg       bool
		wantDots      string // "", "yes", "no"
		dryRun        bool
		noInstallDeps bool
		dotsDir       string
	)

	for i := 0; i < len(args); i++ {
		arg := args[i]
		switch {
		case arg == "--skip-pkg":
			skipPkg = true
		case arg == "--dots":
			wantDots = "yes"
		case arg == "--no-dots":
			wantDots = "no"
		case arg == "--dry-run":
			dryRun = true
		case arg == "--no-install-deps":
			noInstallDeps = true
		case arg == "--helper":
			if i+1 >= len(args) {
				usageError("update", "--helper requires a binary name")
			}
			i++
			helper = args[i]
		case strings.HasPrefix(arg, "--helper="):
			helper = strings.TrimPrefix(arg, "--helper=")
		case arg == "--dots-dir":
			if i+1 >= len(args) {
				usageError("update", "--dots-dir requires a path")
			}
			i++
			dotsDir = args[i]
		case strings.HasPrefix(arg, "--dots-dir="):
			dotsDir = strings.TrimPrefix(arg, "--dots-dir=")
		default:
			usageError("update", "unknown flag %q", arg)
		}
	}

	_, pacmanErr := exec.LookPath("pacman")
	hasPacman := pacmanErr == nil
	if !hasPacman && !skipPkg {
		fmt.Printf("%s %s\n",
			ansiPaint("\033[36m", "◆"),
			nonArchUpdateHint(isNixInstall()),
		)
	}

	if helper == "" && hasPacman {
		helper = detectAURHelper()
	}
	pkgName := ""
	if hasPacman {
		pkgName = detectMatusPackage()
	}
	daemonRunning := supervisor.NewManager().Status().Running

	var plan dots.UpdatePlan
	if !hasPacman || skipPkg || wantDots != "" {
		plan = buildUpdatePlan(hasPacman, skipPkg, daemonRunning, helper, wantDots)
	} else {
		var confirmed bool
		var err error
		plan, confirmed, err = dots.RunUpdateTUI(dots.UpdateTUIOptions{
			AURHelper:     helper,
			PackageName:   pkgName,
			DaemonRunning: daemonRunning,
		})
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "TUI error:"), err)
			os.Exit(1)
		}
		if !confirmed {
			fmt.Println(ansiPaint("\033[2m", "Update cancelled."))
			return
		}
	}

	if plan.UpgradePackage {
		cmdArgs := buildSystemUpdateArgs(pkgName)
		cmdDisplay := helper + " " + strings.Join(cmdArgs, " ")
		if helper == "" {
			fmt.Fprintln(os.Stderr, ansiPaintErr("\033[33m", "No AUR helper (paru/yay) found on $PATH; skipping package upgrade."))
		} else if dryRun {
			fmt.Printf("%s Would run: %s\n", ansiPaint("\033[36m", "[dry-run]"), cmdDisplay)
		} else {
			msg := fmt.Sprintf("Updating system via %s…", helper)
			if pkgName != "" {
				msg = fmt.Sprintf("Updating system & %s via %s…", pkgName, helper)
			}
			fmt.Printf("%s %s\n", ansiPaint("\033[36m", "◆"), ansiPaint("\033[1m", msg))
			cmd := exec.Command(helper, cmdArgs...)
			cmd.Stdin = os.Stdin
			cmd.Stdout = os.Stdout
			cmd.Stderr = os.Stderr
			if err := cmd.Run(); err != nil {
				fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "Package upgrade failed:"), err)
				os.Exit(1)
			}
		}
	}

	if plan.UpdateDots {
		prevState := dots.LoadState()
		resolvedDir, source, err := resolveDotsWithUI(dotsDir, true)
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "Error resolving dots:"), err)
			os.Exit(1)
		}
		fmt.Printf("%s %s %s\n",
			ansiPaint("\033[36m", "◆"),
			ansiPaint("\033[1m", fmt.Sprintf("matus-dots (%s):", source)),
			ansiPaint("\033[2m", resolvedDir),
		)
		manifest, err := dots.LoadManifest(resolvedDir)
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "Error loading manifest:"), err)
			os.Exit(1)
		}
		changed := dots.ChangedComponentsSince(resolvedDir, prevState.LastRev, manifest)
		preselect := make(map[string]bool)
		if len(changed) > 0 {
			for id := range changed {
				preselect[id] = true
			}
		} else {
			for _, id := range prevState.InstalledIDs {
				preselect[id] = true
			}
		}
		if len(preselect) == 0 {
			preselect = nil
		}

		chosen, confirmed, err := dots.RunSetupTUI(resolvedDir, manifest, preselect, changed, "Matushell Dots Update", detectSetupEnv())
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "TUI error:"), err)
			os.Exit(1)
		}
		if confirmed && len(chosen) > 0 {
			applyAndReport(resolvedDir, chosen, dryRun, noInstallDeps)
		}
	}

	if plan.RestartDaemon && !dryRun {
		fmt.Printf("%s %s\n", ansiPaint("\033[36m", "◆"), ansiPaint("\033[1m", "Restarting matus daemon…"))
		handleRestart(nil)
	}
}

func formatNixOSComponentsSnippet(componentIDs []string) string {
	if len(componentIDs) == 0 {
		return ""
	}
	quoted := make([]string, len(componentIDs))
	for i, id := range componentIDs {
		quoted[i] = fmt.Sprintf(`"%s"`, id)
	}
	return fmt.Sprintf("programs.matus-shell.dots.components = [ %s ];", strings.Join(quoted, " "))
}

func componentIDsFromMissingDeps(missing []dots.MissingDepInfo) []string {
	seen := make(map[string]bool)
	var ids []string
	for _, m := range missing {
		for _, id := range m.ComponentIDs {
			if id != "" && !seen[id] {
				seen[id] = true
				ids = append(ids, id)
			}
		}
	}
	return ids
}

func detectSetupEnv() dots.SetupEnv {
	var env dots.SetupEnv
	if _, err := exec.LookPath("pacman"); err == nil {
		env.HasPacman = true
		env.AURHelper = detectAURHelper()
	}
	if data, err := os.ReadFile("/etc/os-release"); err == nil {
		env.IsNixOS = isNixOSDistro(parseOSRelease(string(data)))
	}
	return env
}

func printMissingOptionalDepsHint(pkgs, compIDs []string, isNixOS bool) {
	fmt.Printf("\n%s\n", ansiPaint("\033[1;33m", "Optional packages for selected dotfiles:"))
	fmt.Printf("  %s %s\n", ansiPaint("\033[33m", "•"), strings.Join(pkgs, ", "))
	if isNixOS {
		fmt.Printf("  %s %s\n", ansiPaint("\033[2m", "nixos:"), formatNixOSComponentsSnippet(compIDs))
		if slices.Contains(compIDs, "matugen") {
			fmt.Printf("  %s programs.dconf.enable = true; # required for live gsettings updates (apply-gtk.sh)\n", ansiPaint("\033[2m", "nixos:"))
		}
	} else {
		fmt.Printf("  %s Install these packages using your distribution's package manager.\n", ansiPaint("\033[2m", "hint:"))
	}
}

func handleMissingOptionalDeps(chosen []dots.Component, dryRun, noInstallDeps bool) {
	missing := dots.MissingOptionalDepOwners(chosen)
	if len(missing) == 0 {
		return
	}
	pkgs := make([]string, 0, len(missing))
	for _, m := range missing {
		pkgs = append(pkgs, m.Package)
	}
	compIDs := componentIDsFromMissingDeps(missing)
	env := detectSetupEnv()

	if dryRun {
		if env.HasPacman {
			helper := env.AURHelper
			if helper == "" {
				helper = "<paru|yay>"
			}
			fmt.Printf("\n%s Would run: %s -S --needed %s\n",
				ansiPaint("\033[36m", "[dry-run]"),
				helper,
				strings.Join(pkgs, " "),
			)
		} else {
			printMissingOptionalDepsHint(pkgs, compIDs, env.IsNixOS)
		}
		return
	}

	if env.HasPacman {
		helper := env.AURHelper
		if noInstallDeps {
			if helper == "" {
				helper = "<paru|yay>"
			}
			fmt.Printf("\n%s\n", ansiPaint("\033[1;33m", "Optional packages for selected dotfiles:"))
			fmt.Printf("  %s %s\n", ansiPaint("\033[33m", "•"), strings.Join(pkgs, ", "))
			fmt.Printf("  %s %s -S --needed %s\n",
				ansiPaint("\033[2m", "install:"),
				helper,
				strings.Join(pkgs, " "),
			)
			return
		}
		if helper == "" {
			fmt.Fprintf(os.Stderr, "\n%s No AUR helper (paru/yay) found on $PATH; install optional dotfile packages manually:\n",
				ansiPaintErr("\033[33m", "⚠"))
			fmt.Fprintf(os.Stderr, "  <paru|yay> -S --needed %s\n", strings.Join(pkgs, " "))
			return
		}
		cmdArgs := append([]string{"-S", "--needed"}, pkgs...)
		fmt.Printf("\n%s %s\n",
			ansiPaint("\033[36m", "◆"),
			ansiPaint("\033[1m", fmt.Sprintf("Installing optional dotfile packages via %s…", helper)),
		)
		cmd := exec.Command(helper, cmdArgs...)
		cmd.Stdin = os.Stdin
		cmd.Stdout = os.Stdout
		cmd.Stderr = os.Stderr
		if err := cmd.Run(); err != nil {
			fmt.Fprintf(os.Stderr, "%s %s -S --needed failed: %v\n",
				ansiPaintErr("\033[33m", "⚠"),
				helper,
				err,
			)
			fmt.Fprintf(os.Stderr, "  %s %s -S --needed %s\n",
				ansiPaintErr("\033[2m", "retry:"),
				helper,
				strings.Join(pkgs, " "),
			)
		}
		return
	}

	printMissingOptionalDepsHint(pkgs, compIDs, env.IsNixOS)
}

func applyAndReport(dotsDir string, chosen []dots.Component, dryRun, noInstallDeps bool) {
	opts := dots.ApplyOptions{
		DryRun:     dryRun,
		BackupRoot: dots.DefaultBackupRoot(),
	}

	var summary dots.ApplySummary
	if isTTY(os.Stdout) {
		var err error
		summary, err = dots.RunApplyTUI(dotsDir, chosen, opts)
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", ansiPaintErr("\033[1;31m", "TUI error:"), err)
			os.Exit(1)
		}
	} else {
		for _, c := range chosen {
			res := dots.ApplyComponent(dotsDir, c, opts)
			summary.Record(res)
			if res.Err != nil {
				fmt.Fprintf(os.Stderr, "  %s %s: %v\n", ansiPaintErr("\033[31m", "✗"), c.Name, res.Err)
				continue
			}
			prefix := ansiPaint("\033[32m", "✓")
			if dryRun {
				prefix = ansiPaint("\033[36m", "[dry-run]")
			}
			fmt.Printf("  %s %s -> %s\n", prefix, c.Name, strings.Join(res.Copied, ", "))
			for _, b := range res.BackedUp {
				fmt.Printf("      %s %s\n", ansiPaint("\033[33m", "backup:"), b)
			}
			for _, s := range res.Skipped {
				fmt.Printf("      %s %s\n", ansiPaint("\033[2m", "skipped:"), s)
			}
		}
	}

	if !dryRun && len(summary.InstalledIDs) > 0 {
		prev := dots.LoadState()
		_ = dots.SaveState(dots.State{
			LastRev:      dots.GitHeadRev(dotsDir),
			InstalledIDs: dots.MergeStateIDs(prev.InstalledIDs, summary.InstalledIDs),
		})
	}

	if len(summary.Hints) > 0 {
		fmt.Printf("\n%s\n", ansiPaint("\033[1;36m", "Notes:"))
		for _, h := range summary.Hints {
			fmt.Printf("  %s %s\n", ansiPaint("\033[36m", "•"), h)
		}
	}

	if summary.HadErr {
		os.Exit(1)
	}

	handleMissingOptionalDeps(chosen, dryRun, noInstallDeps)

	if !dryRun {
		if summary.NeedsHyprReload {
			reloadHyprlandFinal()
		}
		fmt.Printf("\n%s %s\n", ansiPaint("\033[36m", "◆"), ansiPaint("\033[1m", "Running matus doctor…"))
		exitCode := executeDoctor(nil)
		printDiscordInvite()
		if exitCode != 0 {
			os.Exit(exitCode)
		}
	}
}

func printDiscordInvite() {
	fmt.Printf("\n%s %s %s\n",
		ansiPaint("\033[36m", "◆"),
		ansiPaint("\033[1m", "Need help? Join the Discord server (highly recommended):"),
		ansiPaint("\033[4;36m", discordInviteURL),
	)
}

func reloadHyprlandFinal() {
	if os.Getenv("HYPRLAND_INSTANCE_SIGNATURE") == "" {
		return
	}
	fmt.Printf("\n%s %s\n", ansiPaint("\033[36m", "◆"), ansiPaint("\033[1m", "Reloading Hyprland configuration…"))
	if err := dots.ReloadHyprland(); err != nil {
		fmt.Fprintf(os.Stderr, "  %s %v\n", ansiPaintErr("\033[33m", "⚠"), err)
		return
	}
	fmt.Printf("  %s Hyprland reloaded cleanly\n", ansiPaint("\033[32m", "✓"))
}

// detectMatusPackage checks pacman for the installed Matushell package name,
// supporting both stable (matus-shell) and git (matus-shell-git) variants.
func detectMatusPackage() string {
	name, _ := detectMatusPackageInfo()
	return name
}

// detectMatusPackageInfo returns the installed Matushell package name and
// pacman version string, or ("", "") when neither package is installed.
func detectMatusPackageInfo() (name, ver string) {
	pacman, err := exec.LookPath("pacman")
	if err != nil {
		return "", ""
	}
	for _, candidate := range []string{"matus-shell", "matus-shell-git"} {
		out, err := exec.Command(pacman, "-Q", candidate).Output()
		if err != nil {
			continue
		}
		fields := strings.Fields(string(out))
		if len(fields) >= 2 {
			return fields[0], fields[1]
		}
		return candidate, ""
	}
	return "", ""
}

func buildSystemUpdateArgs(pkgName string) []string {
	if pkgName != "" {
		return []string{"-Syu", pkgName}
	}
	return []string{"-Syu"}
}

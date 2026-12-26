package setup

import (
	"fmt"
	"os"
	"os/exec"
	"slices"
	"strings"

	"matus/internal/cli/doctor"
	"matus/internal/cli/dots"
	"matus/internal/cli/hostenv"
	"matus/internal/cli/tui"
)

const discordInviteURL = "https://discord.gg/cqfYA2FuGh"

const SetupHelp = `Usage:
  matus setup [options]

Interactively pick and install optional Matushell dotfiles from matus-dots
into $HOME with automatic timestamped backups. Strictly user-space (no sudo).

Options:
      --all               Install all default dotfile components non-interactively
      --only <ids>        Install specific comma-separated component IDs (e.g. hypr,matugen)
      --with-tapes        Install all dots using 'tapes'
      --no-install-deps   Do not auto-install missing optional dotfile packages
`

// Options supplies host/CLI hooks needed by RunSetup and RunUpdate.
type Options struct {
	Version       string
	IsNixInstall  bool
	RestartDaemon func()
	DaemonRunning func() bool
	RuntimeInfo   func() doctor.RuntimeInfo
}

func (o Options) doctorOptions() doctor.Options {
	return doctor.Options{
		Version:     o.Version,
		RuntimeInfo: o.RuntimeInfo,
	}
}

func setupUsageError(cmd, format string, args ...any) int {
	fmt.Fprintf(os.Stderr, "matus %s: %s\nRun 'matus %s --help' for usage.\n", cmd, fmt.Sprintf(format, args...), cmd)
	return 2
}

func resolveDotsWithUI(override string, syncOnline bool) (string, string, error) {
	if tui.IsTTY(os.Stdout) {
		return RunSyncTUI(override, syncOnline)
	}
	return dots.ResolveDotsDir(override, syncOnline)
}

func RunSetup(args []string, opts Options) int {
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
				return setupUsageError("setup", "--only requires comma-separated component IDs")
			}
			i++
			onlyCSV = args[i]
		case strings.HasPrefix(arg, "--only="):
			onlyCSV = strings.TrimPrefix(arg, "--only=")
		case arg == "--dots-dir":
			if i+1 >= len(args) {
				return setupUsageError("setup", "--dots-dir requires a path")
			}
			i++
			dotsDir = args[i]
		case strings.HasPrefix(arg, "--dots-dir="):
			dotsDir = strings.TrimPrefix(arg, "--dots-dir=")
		default:
			return setupUsageError("setup", "unknown flag %q", arg)
		}
	}

	resolvedDir, source, err := resolveDotsWithUI(dotsDir, true)
	if err != nil {
		fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "Error:"), err)
		return 1
	}
	fmt.Printf("%s %s %s\n",
		tui.Paint("\033[36m", "◆"),
		tui.Paint("\033[1m", fmt.Sprintf("matus-dots (%s):", source)),
		tui.Paint("\033[2m", resolvedDir),
	)

	env := hostenv.Detect()

	if withTapes {
		manifest, err := dots.LoadManifest(resolvedDir)
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s could not load manifest for optional dependency check: %v\n",
				tui.PaintErr("\033[33m", "⚠"),
				err,
			)
		}
		installDeps := true
		if !dryRun && tui.IsTTY(os.Stdout) && manifest != nil {
			confirmed, err := RunMissingDepsTUI(resolvedDir, manifest.Components, "Matushell Setup", env)
			if err != nil {
				fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "TUI error:"), err)
				return 1
			}
			installDeps = confirmed
		}
		return runTapesInstall(resolvedDir, manifest, env, opts, dryRun, noInstallDeps, installDeps)
	}

	manifest, err := dots.LoadManifest(resolvedDir)
	if err != nil {
		fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "Error:"), err)
		return 1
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
			fmt.Fprintf(os.Stderr, "%s unknown component ID(s): %s\n", tui.PaintErr("\033[1;31m", "Error:"), strings.Join(unknown, ", "))
			return 1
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
		chosen, useTapes, confirmed, err = RunSetupChoiceTUI(resolvedDir, manifest, "Matushell Setup", env)
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "TUI error:"), err)
			return 1
		}
		if !confirmed {
			fmt.Println(tui.Paint("\033[2m", "Setup cancelled."))
			return 0
		}
		if useTapes {
			return runTapesInstall(resolvedDir, manifest, env, opts, dryRun, noInstallDeps, true)
		}
		if len(chosen) == 0 {
			fmt.Println(tui.Paint("\033[2m", "Setup cancelled."))
			return 0
		}
	}

	return applyAndReport(resolvedDir, chosen, env, opts, dryRun, noInstallDeps)
}

func runTapesInstall(resolvedDir string, manifest *dots.Manifest, env *hostenv.Snapshot, opts Options, dryRun, noInstallDeps, installDeps bool) int {
	if _, err := dots.FindTapesBin(); err != nil {
		if dryRun {
			fmt.Println(tui.Paint("\033[36m", "[dry-run]"), "tapes not found; would install via:", dots.TapesInstallCmd)
		} else {
			fmt.Printf("%s %s\n",
				tui.Paint("\033[36m", "◆"),
				tui.Paint("\033[1m", "tapes not found — installing…"),
			)
			fmt.Printf("  %s %s\n", tui.Paint("\033[2m", "cmd:"), dots.TapesInstallCmd)
			if _, err := dots.InstallTapes(); err != nil {
				fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "Error:"), err)
				return 1
			}
		}
	}

	backups, err := dots.ApplyWithTapes(resolvedDir, dryRun)
	for _, backupPath := range backups {
		fmt.Printf("      %s %s\n", tui.Paint("\033[33m", "backup:"), backupPath)
	}
	if err != nil {
		fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "Error:"), err)
		return 1
	}
	if dryRun {
		fmt.Println(tui.Paint("\033[36m", "[dry-run]"), "Would run tapes install from", resolvedDir)
	} else {
		fmt.Println(tui.Paint("\033[32m", "✓"), "Installed dots via tapes.")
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
			handleMissingOptionalDeps(manifest.Components, env, dryRun, noInstallDeps)
		} else {
			fmt.Println(tui.Paint("\033[2m", "Skipped optional package installation."))
		}
	}
	if !dryRun {
		reloadHyprlandFinal()
		fmt.Printf("\n%s %s\n", tui.Paint("\033[36m", "◆"), tui.Paint("\033[1m", "Running matus doctor…"))
		exitCode := doctor.Execute(nil, opts.doctorOptions())
		printDiscordInvite()
		if exitCode != 0 {
			return exitCode
		}
	}
	return 0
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

func printMissingOptionalDepsHint(pkgs, compIDs []string, isNixOS bool) {
	fmt.Printf("\n%s\n", tui.Paint("\033[1;33m", "Optional packages for selected dotfiles:"))
	fmt.Printf("  %s %s\n", tui.Paint("\033[33m", "•"), strings.Join(pkgs, ", "))
	if isNixOS {
		fmt.Printf("  %s %s\n", tui.Paint("\033[2m", "nixos:"), hostenv.FormatNixOSComponentsSnippet(compIDs))
		if slices.Contains(compIDs, "matugen") {
			fmt.Printf("  %s programs.dconf.enable = true; # required for live gsettings updates (apply-gtk.sh)\n", tui.Paint("\033[2m", "nixos:"))
		}
	} else {
		fmt.Printf("  %s Install these packages using your distribution's package manager.\n", tui.Paint("\033[2m", "hint:"))
	}
}

func formatOptionalInstallCmd(helper string, pkgs []string) string {
	if helper == "" {
		helper = "<paru|yay>"
	}
	return fmt.Sprintf("%s -S --needed %s", helper, strings.Join(pkgs, " "))
}

func handleMissingOptionalDeps(chosen []dots.Component, env *hostenv.Snapshot, dryRun, noInstallDeps bool) {
	if env == nil {
		env = hostenv.Detect()
	}
	missing := dots.MissingOptionalDepOwners(chosen, env)
	if len(missing) == 0 {
		return
	}
	pkgs := make([]string, 0, len(missing))
	for _, m := range missing {
		pkgs = append(pkgs, m.Package)
	}
	compIDs := componentIDsFromMissingDeps(missing)

	if dryRun {
		if env.HasPacman {
			fmt.Printf("\n%s Would run: %s\n",
				tui.Paint("\033[36m", "[dry-run]"),
				formatOptionalInstallCmd(env.AURHelper, pkgs),
			)
		} else {
			printMissingOptionalDepsHint(pkgs, compIDs, env.IsNixOS)
		}
		return
	}

	if env.HasPacman {
		helper := env.AURHelper
		installCmd := formatOptionalInstallCmd(helper, pkgs)
		if noInstallDeps {
			fmt.Printf("\n%s\n", tui.Paint("\033[1;33m", "Optional packages for selected dotfiles:"))
			fmt.Printf("  %s %s\n", tui.Paint("\033[33m", "•"), strings.Join(pkgs, ", "))
			fmt.Printf("  %s %s\n",
				tui.Paint("\033[2m", "install:"),
				installCmd,
			)
			return
		}
		if helper == "" {
			fmt.Fprintf(os.Stderr, "\n%s No AUR helper (paru/yay) found on $PATH; install optional dotfile packages manually:\n",
				tui.PaintErr("\033[33m", "⚠"))
			fmt.Fprintf(os.Stderr, "  %s\n", installCmd)
			return
		}
		cmdArgs := append([]string{"-S", "--needed"}, pkgs...)
		fmt.Printf("\n%s %s\n",
			tui.Paint("\033[36m", "◆"),
			tui.Paint("\033[1m", fmt.Sprintf("Installing optional dotfile packages via %s…", helper)),
		)
		cmd := exec.Command(helper, cmdArgs...)
		cmd.Stdin = os.Stdin
		cmd.Stdout = os.Stdout
		cmd.Stderr = os.Stderr
		if err := cmd.Run(); err != nil {
			fmt.Fprintf(os.Stderr, "%s %s -S --needed failed: %v\n",
				tui.PaintErr("\033[33m", "⚠"),
				helper,
				err,
			)
			fmt.Fprintf(os.Stderr, "  %s %s\n",
				tui.PaintErr("\033[2m", "retry:"),
				installCmd,
			)
		}
		return
	}

	printMissingOptionalDepsHint(pkgs, compIDs, env.IsNixOS)
}

func applyAndReport(dotsDir string, chosen []dots.Component, env *hostenv.Snapshot, opts Options, dryRun, noInstallDeps bool) int {
	applyOpts := dots.ApplyOptions{
		DryRun:     dryRun,
		BackupRoot: dots.DefaultBackupRoot(),
	}

	var summary ApplySummary
	if tui.IsTTY(os.Stdout) {
		var err error
		summary, err = RunApplyTUI(dotsDir, chosen, applyOpts)
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "TUI error:"), err)
			return 1
		}
	} else {
		for _, c := range chosen {
			res := dots.ApplyComponent(dotsDir, c, applyOpts)
			summary.Record(res)
			if res.Err != nil {
				fmt.Fprintf(os.Stderr, "  %s %s: %v\n", tui.PaintErr("\033[31m", "✗"), c.Name, res.Err)
				continue
			}
			prefix := tui.Paint("\033[32m", "✓")
			if dryRun {
				prefix = tui.Paint("\033[36m", "[dry-run]")
			}
			fmt.Printf("  %s %s -> %s\n", prefix, c.Name, strings.Join(res.Copied, ", "))
			for _, b := range res.BackedUp {
				fmt.Printf("      %s %s\n", tui.Paint("\033[33m", "backup:"), b)
			}
			for _, s := range res.Skipped {
				fmt.Printf("      %s %s\n", tui.Paint("\033[2m", "skipped:"), s)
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
		fmt.Printf("\n%s\n", tui.Paint("\033[1;36m", "Notes:"))
		for _, h := range summary.Hints {
			fmt.Printf("  %s %s\n", tui.Paint("\033[36m", "•"), h)
		}
	}

	if summary.HadErr {
		return 1
	}

	handleMissingOptionalDeps(chosen, env, dryRun, noInstallDeps)

	if !dryRun {
		if summary.NeedsHyprReload {
			reloadHyprlandFinal()
		}
		fmt.Printf("\n%s %s\n", tui.Paint("\033[36m", "◆"), tui.Paint("\033[1m", "Running matus doctor…"))
		exitCode := doctor.Execute(nil, opts.doctorOptions())
		printDiscordInvite()
		if exitCode != 0 {
			return exitCode
		}
	}
	return 0
}

func printDiscordInvite() {
	fmt.Printf("\n%s %s %s\n",
		tui.Paint("\033[36m", "◆"),
		tui.Paint("\033[1m", "Need help? Join the Discord server (highly recommended):"),
		tui.Paint("\033[4;36m", discordInviteURL),
	)
}

func reloadHyprlandFinal() {
	if os.Getenv("HYPRLAND_INSTANCE_SIGNATURE") == "" {
		return
	}
	fmt.Printf("\n%s %s\n", tui.Paint("\033[36m", "◆"), tui.Paint("\033[1m", "Reloading Hyprland configuration…"))
	if err := dots.ReloadHyprland(); err != nil {
		fmt.Fprintf(os.Stderr, "  %s %v\n", tui.PaintErr("\033[33m", "⚠"), err)
		return
	}
	fmt.Printf("  %s Hyprland reloaded cleanly\n", tui.Paint("\033[32m", "✓"))
}

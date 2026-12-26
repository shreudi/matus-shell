package setup

import (
	"fmt"
	"os"
	"os/exec"
	"strings"

	"matus/internal/cli/dots"
	"matus/internal/cli/hostenv"
	"matus/internal/cli/tui"
)

const UpdateHelp = `Usage:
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

// buildUpdatePlan builds the non-interactive update plan.
// On non-Arch systems without pacman, package upgrades are auto-skipped,
// but a running daemon is still restarted unless the user passed --skip-pkg.
func buildUpdatePlan(hasPacman, skipPkg, daemonRunning bool, helper, wantDots string) UpdatePlan {
	return UpdatePlan{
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

func buildSystemUpdateArgs(pkgName string) []string {
	if pkgName != "" {
		return []string{"-Syu", pkgName}
	}
	return []string{"-Syu"}
}

func RunUpdate(args []string, opts Options) int {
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
				return setupUsageError("update", "--helper requires a binary name")
			}
			i++
			helper = args[i]
		case strings.HasPrefix(arg, "--helper="):
			helper = strings.TrimPrefix(arg, "--helper=")
		case arg == "--dots-dir":
			if i+1 >= len(args) {
				return setupUsageError("update", "--dots-dir requires a path")
			}
			i++
			dotsDir = args[i]
		case strings.HasPrefix(arg, "--dots-dir="):
			dotsDir = strings.TrimPrefix(arg, "--dots-dir=")
		default:
			return setupUsageError("update", "unknown flag %q", arg)
		}
	}

	env := hostenv.Detect()
	if !env.HasPacman && !skipPkg {
		fmt.Printf("%s %s\n",
			tui.Paint("\033[36m", "◆"),
			nonArchUpdateHint(opts.IsNixInstall),
		)
	}

	if helper == "" && env.HasPacman {
		helper = env.AURHelper
	}
	pkgName := ""
	if env.HasPacman {
		pkgName, _ = env.MatusPackage()
	}
	daemonRunning := opts.DaemonRunning != nil && opts.DaemonRunning()

	var plan UpdatePlan
	if !env.HasPacman || skipPkg || wantDots != "" {
		plan = buildUpdatePlan(env.HasPacman, skipPkg, daemonRunning, helper, wantDots)
	} else {
		var confirmed bool
		var err error
		plan, confirmed, err = runUpdateTUI(UpdateTUIOptions{
			AURHelper:     helper,
			PackageName:   pkgName,
			DaemonRunning: daemonRunning,
		})
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "TUI error:"), err)
			return 1
		}
		if !confirmed {
			fmt.Println(tui.Paint("\033[2m", "Update cancelled."))
			return 0
		}
	}

	if plan.UpgradePackage {
		cmdArgs := buildSystemUpdateArgs(pkgName)
		cmdDisplay := helper + " " + strings.Join(cmdArgs, " ")
		if helper == "" {
			fmt.Fprintln(os.Stderr, tui.PaintErr("\033[33m", "No AUR helper (paru/yay) found on $PATH; skipping package upgrade."))
		} else if dryRun {
			fmt.Printf("%s Would run: %s\n", tui.Paint("\033[36m", "[dry-run]"), cmdDisplay)
		} else {
			msg := fmt.Sprintf("Updating system via %s…", helper)
			if pkgName != "" {
				msg = fmt.Sprintf("Updating system & %s via %s…", pkgName, helper)
			}
			fmt.Printf("%s %s\n", tui.Paint("\033[36m", "◆"), tui.Paint("\033[1m", msg))
			cmd := exec.Command(helper, cmdArgs...)
			cmd.Stdin = os.Stdin
			cmd.Stdout = os.Stdout
			cmd.Stderr = os.Stderr
			if err := cmd.Run(); err != nil {
				fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "Package upgrade failed:"), err)
				return 1
			}
			// Re-probe installed packages so the dots step sees anything
			// newly installed by the package upgrade.
			env = hostenv.Detect()
		}
	}

	if plan.UpdateDots {
		prevState := dots.LoadState()
		resolvedDir, source, err := resolveDotsWithUI(dotsDir, true)
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "Error resolving dots:"), err)
			return 1
		}
		fmt.Printf("%s %s %s\n",
			tui.Paint("\033[36m", "◆"),
			tui.Paint("\033[1m", fmt.Sprintf("matus-dots (%s):", source)),
			tui.Paint("\033[2m", resolvedDir),
		)
		manifest, err := dots.LoadManifest(resolvedDir)
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "Error loading manifest:"), err)
			return 1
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

		chosen, confirmed, err := RunSetupTUI(resolvedDir, manifest, preselect, changed, "Matushell Dots Update", env)
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s %v\n", tui.PaintErr("\033[1;31m", "TUI error:"), err)
			return 1
		}
		if confirmed && len(chosen) > 0 {
			if code := applyAndReport(resolvedDir, chosen, env, opts, dryRun, noInstallDeps); code != 0 {
				return code
			}
		}
	}

	if plan.RestartDaemon && !dryRun {
		fmt.Printf("%s %s\n", tui.Paint("\033[36m", "◆"), tui.Paint("\033[1m", "Restarting matus daemon…"))
		if opts.RestartDaemon != nil {
			opts.RestartDaemon()
		}
	}
	return 0
}

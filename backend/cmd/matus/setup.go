package main

import (
	"fmt"
	"os"
	"os/exec"
	"strings"

	"matus/internal/dots"
	"matus/internal/supervisor"
)

const setupHelp = `Usage:
  matus setup [options]

Interactively pick and install optional Matushell dotfiles from matus-dots
into $HOME with automatic timestamped backups. Strictly user-space (no sudo).

Options:
      --all               Install all default dotfile components non-interactively
      --only <ids>        Install specific comma-separated component IDs (e.g. hypr,matugen)
      --with-tapes        Install all dots using 'tapes' (must already be on $PATH)
`

const updateHelp = `Usage:
  matus update [options]

Upgrade matus-shell via paru/yay, optionally pull and selectively update
matus-dots, and offer to restart the running matus daemon.

Options:
      --helper <bin>      AUR helper to use (default: auto-detect paru or yay)
      --skip-pkg          Skip AUR package upgrade
      --dots              Update dots without prompting
      --no-dots           Skip dots update
`

func handleSetup(args []string) {
	var (
		all       bool
		onlyCSV   string
		withTapes bool
		dryRun    bool
		dotsDir   string
		offline   bool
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
		case arg == "--offline":
			offline = true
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

	resolvedDir, source, err := dots.ResolveDotsDir(dotsDir, !offline)
	if err != nil {
		fmt.Fprintf(os.Stderr, "Error: %v\n", err)
		os.Exit(1)
	}
	fmt.Printf("Using matus-dots (%s): %s\n", source, resolvedDir)

	if withTapes {
		if err := dots.ApplyWithTapes(resolvedDir, dryRun); err != nil {
			fmt.Fprintf(os.Stderr, "Error: %v\n", err)
			os.Exit(1)
		}
		if dryRun {
			fmt.Println("[dry-run] Would run tapes install from", resolvedDir)
		} else {
			fmt.Println("Installed dots via tapes.")
		}
		return
	}

	manifest, err := dots.LoadManifest(resolvedDir)
	if err != nil {
		fmt.Fprintf(os.Stderr, "Error: %v\n", err)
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
			fmt.Fprintf(os.Stderr, "Error: unknown component ID(s): %s\n", strings.Join(unknown, ", "))
			os.Exit(1)
		}
	case all:
		for _, c := range manifest.Components {
			if c.Default {
				chosen = append(chosen, c)
			}
		}
	default:
		var confirmed bool
		chosen, confirmed, err = dots.RunSetupTUI(resolvedDir, manifest, nil, nil, "Matushell Setup")
		if err != nil {
			fmt.Fprintf(os.Stderr, "TUI error: %v\n", err)
			os.Exit(1)
		}
		if !confirmed || len(chosen) == 0 {
			fmt.Println("Setup cancelled.")
			return
		}
	}

	applyAndReport(resolvedDir, chosen, dryRun)
}

func handleUpdate(args []string) {
	var (
		helper   string
		skipPkg  bool
		wantDots string // "", "yes", "no"
		dryRun   bool
		dotsDir  string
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

	if helper == "" {
		helper = detectAURHelper()
	}
	daemonRunning := supervisor.NewManager().Status().Running

	var plan dots.UpdatePlan
	if skipPkg || wantDots != "" {
		plan = dots.UpdatePlan{
			UpgradePackage: !skipPkg && helper != "",
			UpdateDots:     wantDots != "no",
			RestartDaemon:  !skipPkg && daemonRunning,
		}
	} else {
		var confirmed bool
		var err error
		plan, confirmed, err = dots.RunUpdateTUI(dots.UpdateTUIOptions{
			AURHelper:     helper,
			DaemonRunning: daemonRunning,
		})
		if err != nil {
			fmt.Fprintf(os.Stderr, "TUI error: %v\n", err)
			os.Exit(1)
		}
		if !confirmed {
			fmt.Println("Update cancelled.")
			return
		}
	}

	if plan.UpgradePackage {
		if helper == "" {
			fmt.Fprintln(os.Stderr, "No AUR helper (paru/yay) found on $PATH; skipping package upgrade.")
		} else if dryRun {
			fmt.Printf("[dry-run] Would run: %s -Syu matus-shell\n", helper)
		} else {
			fmt.Printf("Upgrading matus-shell via %s...\n", helper)
			cmd := exec.Command(helper, "-Syu", "matus-shell")
			cmd.Stdin = os.Stdin
			cmd.Stdout = os.Stdout
			cmd.Stderr = os.Stderr
			if err := cmd.Run(); err != nil {
				fmt.Fprintf(os.Stderr, "Package upgrade failed: %v\n", err)
				os.Exit(1)
			}
		}
	}

	if plan.UpdateDots {
		prevState := dots.LoadState()
		resolvedDir, source, err := dots.ResolveDotsDir(dotsDir, true)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error resolving dots: %v\n", err)
			os.Exit(1)
		}
		fmt.Printf("Using matus-dots (%s): %s\n", source, resolvedDir)
		manifest, err := dots.LoadManifest(resolvedDir)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error loading manifest: %v\n", err)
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

		chosen, confirmed, err := dots.RunSetupTUI(resolvedDir, manifest, preselect, changed, "Matushell Dots Update")
		if err != nil {
			fmt.Fprintf(os.Stderr, "TUI error: %v\n", err)
			os.Exit(1)
		}
		if confirmed && len(chosen) > 0 {
			applyAndReport(resolvedDir, chosen, dryRun)
		}
	}

	if plan.RestartDaemon && !dryRun {
		fmt.Println("Restarting matus daemon...")
		handleRestart(nil)
	}
}

func applyAndReport(dotsDir string, chosen []dots.Component, dryRun bool) {
	opts := dots.ApplyOptions{
		DryRun:     dryRun,
		BackupRoot: dots.DefaultBackupRoot(),
	}
	var hints []string
	var installedIDs []string
	hadErr := false

	for _, c := range chosen {
		res := dots.ApplyComponent(dotsDir, c, opts)
		if res.Err != nil {
			fmt.Fprintf(os.Stderr, "  ✗ %s: %v\n", c.Name, res.Err)
			hadErr = true
			continue
		}
		installedIDs = append(installedIDs, c.ID)
		prefix := "✓"
		if dryRun {
			prefix = "[dry-run]"
		}
		fmt.Printf("  %s %s -> %s\n", prefix, c.Name, strings.Join(res.Copied, ", "))
		for _, b := range res.BackedUp {
			fmt.Printf("      backup: %s\n", b)
		}
		for _, s := range res.Skipped {
			fmt.Printf("      skipped: %s\n", s)
		}
		hints = append(hints, res.Hints...)
	}

	if !dryRun && len(installedIDs) > 0 {
		_ = dots.SaveState(dots.State{
			LastRev:      dots.GitHeadRev(dotsDir),
			InstalledIDs: installedIDs,
		})
	}

	if len(hints) > 0 {
		fmt.Println("\nNotes:")
		for _, h := range hints {
			fmt.Println("  •", h)
		}
	}

	if hadErr {
		os.Exit(1)
	}

	if !dryRun {
		fmt.Println("\nRunning matus doctor...")
		handleDoctor(nil)
	}
}

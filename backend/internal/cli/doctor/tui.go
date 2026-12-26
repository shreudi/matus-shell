package doctor

import (
	"fmt"
	"strings"
	"time"

	"matus/internal/cli/tui"
)

// runDoctorScanTUI runs the diagnostic callback while showing the Matus ASCII
// logo, animated spinner, and sliding progress bar, then returns the report
// and whether the user cancelled with ctrl+c.
func runDoctorScanTUI(ver string, run func() doctorReport) (doctorReport, bool) {
	res, cancelled, runErr := tui.RunSpinner(tui.SpinnerConfig[doctorReport]{
		Title:         "MATUSHELL DOCTOR",
		Subtitle:      "environment & dependency check",
		RunningStatus: "Scanning system dependencies…",
		RunningMeta: func(elapsed time.Duration) string {
			return tui.StyleMuted.Render(fmt.Sprintf("v%s  ·  elapsed %s", ver, elapsed))
		},
		DoneView: func(report doctorReport, _ error, elapsed time.Duration) (subtitle, status, meta string) {
			if report.Distro != "" {
				subtitle = fmt.Sprintf("v%s  ·  %s", ver, report.Distro)
			}
			if report.Failed > 0 {
				status = tui.StyleError.Render(fmt.Sprintf("✗ Found %d issue(s)", report.Failed))
			} else if report.Warnings > 0 {
				status = tui.StyleWarn.Render(fmt.Sprintf("⚠ Ready with %d warning(s)", report.Warnings))
			} else {
				status = tui.StyleChecked.Render("✓ All checks passed")
			}
			meta = tui.StyleMuted.Render(fmt.Sprintf("completed in %s", elapsed))
			return subtitle, status, meta
		},
	}, func() (doctorReport, error) {
		return run(), nil
	})
	if runErr != nil {
		return res, cancelled
	}
	if cancelled {
		return res, true
	}
	return res, false
}

// renderDoctorReportTUI renders the doctor check sections, install hints, and
// bottom summary card using standard ANSI 16 colors only. The logo/progress
// header is rendered once above by runDoctorScanTUI.
func renderDoctorReportTUI(report doctorReport) string {
	w := tui.DefaultWidth
	total := report.Passed + report.Warnings + report.Failed
	ratio := 0.0
	if total > 0 {
		ratio = float64(report.Passed) / float64(total)
	}
	pct := int(ratio*100 + 0.5)

	summaryPills := fmt.Sprintf("%s  ·  %s  ·  %s",
		tui.StyleOKBadge.Render(fmt.Sprintf("%d ok", report.Passed)),
		tui.StyleWarnBadge.Render(fmt.Sprintf("%d warn", report.Warnings)),
		tui.StyleError.Render(fmt.Sprintf("%d fail", report.Failed)),
	)
	healthBar := fmt.Sprintf("%s  %s",
		tui.ProgressBar(24, ratio),
		tui.StyleBrand.Render(fmt.Sprintf("%3d%%", pct))+tui.StyleMuted.Render(fmt.Sprintf("  %d/%d", report.Passed, total)),
	)

	var sections []string
	currentSection := ""
	var sectionLines []string
	flushSection := func() {
		if currentSection == "" {
			return
		}
		sections = append(sections, tui.SectionRule(strings.ToUpper(currentSection), w-4)+"\n"+strings.Join(sectionLines, "\n"))
		sectionLines = nil
	}

	for _, c := range report.Checks {
		if c.Section != currentSection {
			flushSection()
			currentSection = c.Section
		}
		var icon string
		nameStyle := tui.StyleText
		switch c.Status {
		case statusOK:
			icon = tui.StyleChecked.Render("✓")
		case statusWarn:
			icon = tui.StyleWarn.Render("⚠")
			nameStyle = tui.StyleWarn
		case statusFail:
			icon = tui.StyleError.Render("✗")
			nameStyle = tui.StyleError
		default:
			icon = tui.StyleMuted.Render("•")
		}
		line := fmt.Sprintf("  %s %s", icon, nameStyle.Width(30).Render(c.Name))
		if c.Detail != "" {
			line += " " + tui.StyleMuted.Render(c.Detail)
		}
		sectionLines = append(sectionLines, line)
		if c.Hint != "" {
			sectionLines = append(sectionLines, "      "+tui.StyleMuted.Render("→ "+c.Hint))
		}
	}
	flushSection()

	var out strings.Builder
	out.WriteString("\n")
	for i, s := range sections {
		if i > 0 {
			out.WriteString("\n\n")
		}
		out.WriteString(s)
	}
	out.WriteString("\n")

	if len(report.InstallCommands) > 0 {
		cmds := make([]string, 0, len(report.InstallCommands))
		for _, cmd := range report.InstallCommands {
			cmds = append(cmds, tui.StyleAccent.Render("$ ")+tui.StyleText.Render(cmd))
		}
		out.WriteString("\n")
		out.WriteString(tui.StyleDetailCard.Width(w).Render(
			tui.StyleBrand.Render("Install missing packages") + "\n" + strings.Join(cmds, "\n"),
		))
		out.WriteString("\n")
	}

	out.WriteString("\n")
	out.WriteString(tui.StyleDetailCard.Width(w).Render(
		tui.StyleBrand.Render("Summary") + "  " + summaryPills + "  " + healthBar,
	))
	out.WriteString("\n")

	return out.String()
}

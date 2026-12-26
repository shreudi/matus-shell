package setup

import (
	"fmt"
	"os"
	"strings"
	"time"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/lipgloss"

	"matus/internal/cli/dots"
	"matus/internal/cli/hostenv"
	"matus/internal/cli/tui"
)

type applyTickMsg time.Time

func doApplyTick() tea.Cmd {
	return tea.Tick(tui.ProgressTick, func(t time.Time) tea.Msg {
		return applyTickMsg(t)
	})
}

// --- Sync / Download TUI ---

type syncResult struct {
	dir    string
	source string
}

// RunSyncTUI resolves (cloning or pulling) matus-dots while displaying the
// Matus ASCII logo, spinner, and animated download bar.
func RunSyncTUI(override string, syncOnline bool) (string, string, error) {
	runningStatus := "Syncing matus-dots…"
	if override != "" {
		runningStatus = "Loading custom dots directory…"
	}
	res, cancelled, err := tui.RunSpinner(tui.SpinnerConfig[syncResult]{
		Title:         "MATUSHELL",
		Subtitle:      "dotfiles sync & setup",
		RunningStatus: runningStatus,
		DoneView: func(r syncResult, runErr error, elapsed time.Duration) (subtitle, status, meta string) {
			if runErr == nil {
				status = tui.StyleChecked.Render("✓ Ready") + tui.StyleMuted.Render(fmt.Sprintf(" (%s)", r.source))
			} else {
				status = tui.StyleError.Render("✗ Sync failed")
			}
			meta = tui.StyleMuted.Render(fmt.Sprintf("completed in %s", elapsed))
			return "", status, meta
		},
	}, func() (syncResult, error) {
		dir, source, resolveErr := dots.ResolveDotsDir(override, syncOnline)
		return syncResult{dir: dir, source: source}, resolveErr
	})
	if cancelled {
		return "", "", fmt.Errorf("cancelled")
	}
	if err != nil {
		return "", "", err
	}
	return res.dir, res.source, nil
}

// --- Setup Checklist TUI ---

type setupStage int

const (
	stageSelect setupStage = iota
	stageConfirm
	stageMissingDeps
	stageMethod
)

type setupModel struct {
	title            string
	dotsDir          string
	components       []dots.Component
	selected         map[string]bool
	changed          map[string]bool
	missingDeps      map[string][]string
	hasPacman        bool
	aurHelper        string
	isNixOS          bool
	cursor           int
	methodCursor     int
	stage            setupStage
	showMethodPicker bool
	useTapes         bool
	onlyMissingDeps  bool
	width            int
	height           int
	confirmed        bool
	cancelled        bool
}

// RunSetupTUI launches an interactive Bubble Tea checklist for selecting dotfile
// components and previewing conflicts before applying.
func RunSetupTUI(dotsDir string, m *dots.Manifest, preselect map[string]bool, changed map[string]bool, title string, env *hostenv.Snapshot) ([]dots.Component, bool, error) {
	chosen, _, confirmed, err := runSetupTUI(dotsDir, m, preselect, changed, title, env, false)
	return chosen, confirmed, err
}

// RunSetupChoiceTUI launches the setup TUI starting at the install-method
// picker ("Install dots (recommended)" vs "Install dots with tapes (experimental)").
func RunSetupChoiceTUI(dotsDir string, m *dots.Manifest, title string, env *hostenv.Snapshot) ([]dots.Component, bool, bool, error) {
	return runSetupTUI(dotsDir, m, nil, nil, title, env, true)
}

func runSetupTUI(dotsDir string, m *dots.Manifest, preselect map[string]bool, changed map[string]bool, title string, env *hostenv.Snapshot, showMethodPicker bool) ([]dots.Component, bool, bool, error) {
	if env == nil {
		env = hostenv.Detect()
	}
	sel := make(map[string]bool, len(m.Components))
	for _, c := range m.Components {
		if preselect != nil {
			sel[c.ID] = preselect[c.ID]
		} else {
			sel[c.ID] = c.Default
		}
	}
	missing := dots.CheckManifestOptionalDeps(m.Components, env)
	startStage := stageSelect
	if showMethodPicker {
		startStage = stageMethod
	}
	model := setupModel{
		title:            title,
		dotsDir:          dotsDir,
		components:       m.Components,
		selected:         sel,
		changed:          changed,
		missingDeps:      missing,
		hasPacman:        env.HasPacman,
		aurHelper:        env.AURHelper,
		isNixOS:          env.IsNixOS,
		stage:            startStage,
		showMethodPicker: showMethodPicker,
		width:            tui.DefaultWidth,
	}

	p := tea.NewProgram(model)
	finalModel, err := p.Run()
	if err != nil {
		return nil, false, false, err
	}
	res := finalModel.(setupModel)
	if !res.confirmed || res.cancelled {
		return nil, false, false, nil
	}
	if res.useTapes {
		return res.components, true, true, nil
	}

	var chosen []dots.Component
	for _, c := range res.components {
		if res.selected[c.ID] {
			chosen = append(chosen, c)
		}
	}
	return chosen, false, true, nil
}

// RunMissingDepsTUI shows only the missing-packages review stage using the
// same view as RunSetupTUI. Returns (true, nil) immediately if nothing is
// missing or the user presses enter; returns (false, nil) if skipped via esc/q.
func RunMissingDepsTUI(dotsDir string, components []dots.Component, title string, env *hostenv.Snapshot) (bool, error) {
	if env == nil {
		env = hostenv.Detect()
	}
	sel := make(map[string]bool, len(components))
	for _, c := range components {
		sel[c.ID] = true
	}
	missing := dots.CheckManifestOptionalDeps(components, env)
	if len(dots.MissingDepOwnersFromMap(components, missing)) == 0 {
		return true, nil
	}
	model := setupModel{
		title:           title,
		dotsDir:         dotsDir,
		components:      components,
		selected:        sel,
		missingDeps:     missing,
		hasPacman:       env.HasPacman,
		aurHelper:       env.AURHelper,
		isNixOS:         env.IsNixOS,
		stage:           stageMissingDeps,
		onlyMissingDeps: true,
		width:           tui.DefaultWidth,
	}

	p := tea.NewProgram(model)
	finalModel, err := p.Run()
	if err != nil {
		return false, err
	}
	res := finalModel.(setupModel)
	return res.confirmed && !res.cancelled, nil
}

func (m setupModel) Init() tea.Cmd { return nil }

func (m setupModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.WindowSizeMsg:
		m.width = tui.ClampWidth(msg.Width - 2)
		m.height = msg.Height
	case tea.KeyMsg:
		switch msg.String() {
		case "ctrl+c", "q":
			m.cancelled = true
			return m, tea.Quit
		case "esc":
			if m.onlyMissingDeps {
				m.cancelled = true
				return m, tea.Quit
			}
			switch m.stage {
			case stageConfirm:
				m.stage = stageSelect
				return m, nil
			case stageMissingDeps:
				if m.useTapes {
					m.stage = stageMethod
				} else {
					m.stage = stageSelect
				}
				return m, nil
			case stageSelect:
				if m.showMethodPicker {
					m.stage = stageMethod
					return m, nil
				}
			}
			m.cancelled = true
			return m, tea.Quit
		}

		switch m.stage {
		case stageMethod:
			switch msg.String() {
			case "up", "k":
				m.methodCursor = 0
			case "down", "j":
				m.methodCursor = 1
			case "enter":
				if m.methodCursor == 1 {
					m.useTapes = true
					for _, c := range m.components {
						m.selected[c.ID] = true
					}
					if len(dots.MissingDepOwnersFromMap(m.components, m.missingDeps)) > 0 {
						m.stage = stageMissingDeps
						return m, nil
					}
					m.confirmed = true
					return m, tea.Quit
				}
				m.useTapes = false
				m.stage = stageSelect
			}
		case stageSelect:
			switch msg.String() {
			case "up", "k":
				if m.cursor > 0 {
					m.cursor--
				}
			case "down", "j":
				if m.cursor < len(m.components)-1 {
					m.cursor++
				}
			case "g", "home":
				m.cursor = 0
			case "G", "end":
				if len(m.components) > 0 {
					m.cursor = len(m.components) - 1
				}
			case " ":
				m.toggleCurrent()
			case "a":
				seenGroup := make(map[string]bool)
				for _, c := range m.components {
					if c.MutexGroup != "" {
						if seenGroup[c.MutexGroup] {
							m.selected[c.ID] = false
							continue
						}
						seenGroup[c.MutexGroup] = true
					}
					m.selected[c.ID] = true
				}
			case "n":
				for _, c := range m.components {
					m.selected[c.ID] = false
				}
			case "enter":
				m.stage = stageConfirm
			}
		case stageConfirm:
			switch msg.String() {
			case "enter":
				if len(dots.MissingDepOwnersFromMap(m.selectedComponents(), m.missingDeps)) > 0 {
					m.stage = stageMissingDeps
					return m, nil
				}
				m.confirmed = true
				return m, tea.Quit
			}
		case stageMissingDeps:
			switch msg.String() {
			case "enter":
				m.confirmed = true
				return m, tea.Quit
			}
		}
	}
	return m, nil
}

func (m setupModel) selectedComponents() []dots.Component {
	var chosen []dots.Component
	for _, c := range m.components {
		if m.selected[c.ID] {
			chosen = append(chosen, c)
		}
	}
	return chosen
}

func (m *setupModel) toggleCurrent() {
	if len(m.components) == 0 {
		return
	}
	comp := m.components[m.cursor]
	next := !m.selected[comp.ID]
	if next && comp.MutexGroup != "" {
		for _, other := range m.components {
			if other.MutexGroup == comp.MutexGroup && other.ID != comp.ID {
				m.selected[other.ID] = false
			}
		}
	}
	m.selected[comp.ID] = next
}

func (m setupModel) selectedCount() int {
	n := 0
	for _, c := range m.components {
		if m.selected[c.ID] {
			n++
		}
	}
	return n
}

func (m setupModel) View() string {
	w := tui.ClampWidth(m.width)
	selectedCount := m.selectedCount()
	totalCount := len(m.components)

	pill := tui.StyleInfoBadge.Render(fmt.Sprintf("%d/%d selected", selectedCount, totalCount))
	if m.stage == stageMethod {
		pill = tui.StyleInfoBadge.Render("choose method")
	}
	var b strings.Builder
	b.WriteString(tui.CompactHeader(m.title, "source: "+m.dotsDir, pill, w))
	b.WriteString("\n")

	if m.stage == stageMethod {
		options := []struct {
			label  string
			badge  string
			detail string
		}{
			{
				label:  "Install dots",
				badge:  tui.StyleOKBadge.Render("[recommended]"),
				detail: "Pick components from manifest.toml and apply with timestamped backups",
			},
			{
				label:  "Install dots with tapes",
				badge:  tui.StyleWarnBadge.Render("[experimental]"),
				detail: "Install all dots via tapes (auto-installs tapes if missing)",
			},
		}
		var rows []string
		for i, opt := range options {
			active := i == m.methodCursor
			cursor := "  "
			if active {
				cursor = tui.StyleCursor.Render("▸ ")
			}
			box := tui.StyleUnchecked.Render("○")
			label := tui.StyleMuted.Render(opt.label)
			if active {
				box = tui.StyleChecked.Render("◉")
				label = tui.StyleActiveRow.Render(opt.label)
			}
			rows = append(rows, fmt.Sprintf("%s%s %s %s\n     %s", cursor, box, label, opt.badge, tui.StyleMuted.Render(opt.detail)))
		}
		b.WriteString("\n" + tui.StyleCard.Width(w).Render(strings.Join(rows, "\n\n")) + "\n")
		b.WriteString("\n  " + tui.KeyHints([][2]string{
			{"↑/↓", "move"},
			{"enter", "select"},
			{"q", "quit"},
		}) + "\n")
		return b.String()
	}

	if m.stage == stageSelect {
		// Mini progress bar showing selection ratio.
		ratio := 0.0
		if totalCount > 0 {
			ratio = float64(selectedCount) / float64(totalCount)
		}
		b.WriteString("  " + tui.ProgressBar(w-18, ratio) + " " + tui.StyleMuted.Render(fmt.Sprintf("%3d%% selected", int(ratio*100+0.5))) + "\n\n")

		lastCat := ""
		listWidth := w - 2
		for i, c := range m.components {
			if c.Category != lastCat {
				if lastCat != "" {
					b.WriteString("\n")
				}
				lastCat = c.Category
				b.WriteString("  " + tui.SectionRule(strings.ToUpper(lastCat), listWidth-2) + "\n")
			}
			active := i == m.cursor
			cursor := "  "
			if active {
				cursor = tui.StyleCursor.Render("▸ ")
			}
			box := tui.StyleUnchecked.Render("○")
			if m.selected[c.ID] {
				box = tui.StyleChecked.Render("◉")
			}
			name := fmt.Sprintf("%-12s", c.Name)
			if active {
				name = tui.StyleActiveRow.Render(name)
			} else if m.selected[c.ID] {
				name = tui.StyleText.Render(name)
			} else {
				name = tui.StyleMuted.Render(name)
			}

			badges := ""
			if m.changed != nil && m.changed[c.ID] {
				badges += " " + tui.StyleChanged.Render("[changed]")
			}
			if miss := m.missingDeps[c.ID]; len(miss) > 0 {
				badges += " " + tui.StyleWarn.Render(fmt.Sprintf("[%d missing]", len(miss)))
			}

			descMax := w - 22 - lipgloss.Width(badges)
			desc := ""
			if descMax > 10 {
				desc = " " + tui.StyleMuted.Render(tui.TruncateText(c.Description, descMax))
			}

			b.WriteString(fmt.Sprintf("  %s%s %s%s%s\n", cursor, box, name, desc, badges))
		}

		// Focused component detail strip.
		if len(m.components) > 0 && m.cursor >= 0 && m.cursor < len(m.components) {
			c := m.components[m.cursor]
			status := targetStatusLabel(c.Target, c.OnlyIfMissing)
			detail := fmt.Sprintf("%s %s  %s %s",
				tui.StyleMuted.Render("target:"), tui.StyleAccent.Render(c.Target),
				tui.StyleMuted.Render("status:"), status,
			)
			if c.ID == "hypr" {
				detail += "\n" + tui.StyleMuted.Render("note:   hyprctl reload is deferred until full setup completes")
			}
			if miss := m.missingDeps[c.ID]; len(miss) > 0 {
				detail += "\n" + tui.StyleMuted.Render("missing: ") + tui.StyleWarn.Render(strings.Join(miss, ", "))
			}
			b.WriteString("\n" + tui.StyleDetailCard.Width(w).Render(detail) + "\n")
		}

		b.WriteString("\n  " + tui.KeyHints([][2]string{
			{"↑/↓", "move"},
			{"space", "toggle"},
			{"a", "all"},
			{"n", "none"},
			{"enter", "preview"},
			{"q", "quit"},
		}) + "\n")
		return b.String()
	}

	if m.stage == stageMissingDeps {
		missing := dots.MissingDepOwnersFromMap(m.selectedComponents(), m.missingDeps)
		lines := make([]string, 0, len(missing))
		for _, info := range missing {
			lines = append(lines, fmt.Sprintf("%s %s  %s",
				tui.StyleWarn.Render("•"),
				tui.StyleActiveRow.Render(info.Package),
				tui.StyleMuted.Render("(needed by: "+strings.Join(info.ComponentNames, ", ")+")"),
			))
		}
		var note string
		switch {
		case m.hasPacman && m.aurHelper != "":
			note = fmt.Sprintf("Will auto-install via %s -S --needed after applying dotfiles.", m.aurHelper)
		case m.isNixOS:
			note = "On NixOS, add these via programs.matus-shell.dots.components = [ ... ];"
		case m.hasPacman:
			note = "No AUR helper found — install manually via <paru|yay> -S --needed."
		default:
			note = "Install these manually via your distro's package manager."
		}
		content := tui.StyleBrand.Render("Missing Packages") + "\n" +
			tui.StyleWarnBadge.Render(fmt.Sprintf("%d missing optional package(s)", len(missing))) + "\n\n" +
			strings.Join(lines, "\n") + "\n\n" +
			tui.StyleInfoBadge.Render(note)
		b.WriteString("\n" + tui.StyleCard.Width(w).Render(content) + "\n")
		hints := [][2]string{
			{"enter", "apply"},
			{"esc", "back"},
			{"q", "quit"},
		}
		if m.onlyMissingDeps {
			hints = [][2]string{
				{"enter", "continue"},
				{"esc", "skip"},
				{"q", "skip"},
			}
		}
		b.WriteString("\n  " + tui.KeyHints(hints) + "\n")
		return b.String()
	}

	// Stage 2: Review & Conflict Preview.
	var (
		lines     []string
		newCount  int
		bakCount  int
		skipCount int
		hasHypr   bool
	)
	recordTarget := func(target string, onlyIfMissing bool) string {
		status, kind := targetStatusKind(target, onlyIfMissing)
		switch kind {
		case "new":
			newCount++
		case "backup":
			bakCount++
		case "skip":
			skipCount++
		}
		return status
	}
	for _, c := range m.components {
		if !m.selected[c.ID] {
			continue
		}
		if c.ID == "hypr" {
			hasHypr = true
		}
		status := recordTarget(c.Target, c.OnlyIfMissing)
		lines = append(lines, fmt.Sprintf("%s %s %s %s  %s",
			tui.StyleChecked.Render("•"),
			tui.StyleActiveRow.Width(12).Render(c.Name),
			tui.StyleMuted.Render("→"),
			tui.StyleText.Render(c.Target),
			status,
		))
		for _, ex := range c.ExtraCopies {
			exStatus := recordTarget(ex.Target, ex.OnlyIfMissing)
			lines = append(lines, fmt.Sprintf("  %s %s %s %s  %s",
				tui.StyleMuted.Render("+"),
				tui.StyleMuted.Width(10).Render(ex.Source),
				tui.StyleMuted.Render("→"),
				tui.StyleMuted.Render(ex.Target),
				exStatus,
			))
		}
	}

	b.WriteString("\n")
	if selectedCount == 0 {
		b.WriteString(tui.StyleDetailCard.Width(w).Render(tui.StyleMuted.Render("No components selected.")))
		b.WriteString("\n")
	} else {
		summary := fmt.Sprintf("%s  ·  %s  ·  %s",
			tui.StyleOKBadge.Render(fmt.Sprintf("%d new", newCount)),
			tui.StyleWarnBadge.Render(fmt.Sprintf("%d backup", bakCount)),
			tui.StyleMutedBadge.Render(fmt.Sprintf("%d skip", skipCount)),
		)
		content := tui.StyleBrand.Render("Review & Conflict Preview") + "\n" +
			summary + "\n\n" +
			strings.Join(lines, "\n")
		if hasHypr {
			content += "\n\n" + tui.StyleInfoBadge.Render("Hyprland will reload once after all components finish installing.")
		}
		b.WriteString(tui.StyleCard.Width(w).Render(content) + "\n")
	}

	b.WriteString("\n  " + tui.KeyHints([][2]string{
		{"enter", "apply"},
		{"esc", "back"},
		{"q", "quit"},
	}) + "\n")
	return b.String()
}

func targetStatusKind(target string, onlyIfMissing bool) (string, string) {
	if _, err := os.Lstat(dots.ExpandHome(target)); err == nil {
		if onlyIfMissing {
			return tui.StyleMutedBadge.Render("[skip: exists]"), "skip"
		}
		return tui.StyleWarnBadge.Render("[backup]"), "backup"
	}
	return tui.StyleOKBadge.Render("[new]"), "new"
}

func targetStatusLabel(target string, onlyIfMissing bool) string {
	label, _ := targetStatusKind(target, onlyIfMissing)
	return label
}

// --- Apply Progress TUI ---

type applyStepMsg struct {
	index  int
	result dots.ApplyResult
}

type applyModel struct {
	dotsDir string
	chosen  []dots.Component
	opts    dots.ApplyOptions
	index   int
	frame   int
	width   int
	done    bool
	summary ApplySummary
}

// ApplySummary captures the final outcome of applying selected components.
type ApplySummary struct {
	InstalledIDs    []string
	Hints           []string
	HadErr          bool
	NeedsHyprReload bool
	Results         []dots.ApplyResult
}

// Record folds a single component ApplyResult into the summary.
func (s *ApplySummary) Record(r dots.ApplyResult) {
	s.Results = append(s.Results, r)
	if r.Err != nil {
		s.HadErr = true
		return
	}
	s.InstalledIDs = append(s.InstalledIDs, r.ComponentID)
	if r.NeedsHyprReload {
		s.NeedsHyprReload = true
	}
	s.Hints = append(s.Hints, r.Hints...)
}

// RunApplyTUI installs selected components sequentially while rendering an
// animated progress bar, Matus logo, and live per-component status log.
func RunApplyTUI(dotsDir string, chosen []dots.Component, opts dots.ApplyOptions) (ApplySummary, error) {
	m := applyModel{
		dotsDir: dotsDir,
		chosen:  chosen,
		opts:    opts,
		width:   tui.DefaultWidth,
	}
	p := tea.NewProgram(m)
	finalModel, err := p.Run()
	if err != nil {
		return ApplySummary{}, err
	}
	return finalModel.(applyModel).summary, nil
}

func (m applyModel) runStep(idx int) tea.Cmd {
	if idx >= len(m.chosen) {
		return nil
	}
	comp := m.chosen[idx]
	dotsDir := m.dotsDir
	opts := m.opts
	return func() tea.Msg {
		res := dots.ApplyComponent(dotsDir, comp, opts)
		return applyStepMsg{index: idx, result: res}
	}
}

func (m applyModel) Init() tea.Cmd {
	if len(m.chosen) == 0 {
		return tea.Quit
	}
	return tea.Batch(doApplyTick(), m.runStep(0))
}

func (m applyModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.WindowSizeMsg:
		m.width = tui.ClampWidth(msg.Width - 2)
	case applyTickMsg:
		if m.done {
			return m, nil
		}
		m.frame++
		return m, doApplyTick()
	case applyStepMsg:
		m.summary.Record(msg.result)
		m.index = msg.index + 1
		if m.index >= len(m.chosen) {
			m.done = true
			return m, tea.Quit
		}
		return m, m.runStep(m.index)
	}
	return m, nil
}

func (m applyModel) View() string {
	total := len(m.chosen)
	done := len(m.summary.Results)
	frac := 0.0
	if total > 0 {
		frac = float64(done) / float64(total)
	}
	pct := int(frac*100 + 0.5)

	barWidth := tui.CalcBarWidth(m.width)

	spin := tui.StyleAccent.Render(tui.SpinnerFrames[m.frame%len(tui.SpinnerFrames)])
	statusLine := fmt.Sprintf("%s Finishing…", spin)
	if !m.done && m.index < total {
		prefix := "Installing"
		if m.opts.DryRun {
			prefix = "Previewing"
		}
		statusLine = fmt.Sprintf("%s %s %s…", spin, prefix, tui.StyleActiveRow.Render(m.chosen[m.index].Name))
	} else if m.done {
		if m.summary.HadErr {
			statusLine = tui.StyleError.Render("✗ Completed with errors")
		} else if m.opts.DryRun {
			statusLine = tui.StyleChecked.Render("✓ Dry run complete")
		} else {
			statusLine = tui.StyleChecked.Render("✓ All components installed")
		}
	}

	progLine := fmt.Sprintf("%s  %s",
		tui.ProgressBar(barWidth, frac),
		tui.StyleBrand.Render(fmt.Sprintf("%3d%%", pct))+tui.StyleMuted.Render(fmt.Sprintf("  %d/%d", done, total)),
	)

	header := tui.LogoBanner(
		"MATUSHELL",
		"applying dotfiles",
		statusLine,
		progLine,
	)

	var logLines []string
	for i, r := range m.summary.Results {
		name := r.ComponentID
		if i < len(m.chosen) {
			name = m.chosen[i].Name
		}
		if r.Err != nil {
			logLines = append(logLines, fmt.Sprintf("  %s %s %s", tui.StyleError.Render("✗"), tui.StyleError.Width(12).Render(name), tui.StyleMuted.Render(r.Err.Error())))
			continue
		}
		meta := ""
		if len(r.BackedUp) > 0 {
			meta += tui.StyleWarn.Render(fmt.Sprintf(" (%d backup)", len(r.BackedUp)))
		}
		if len(r.Skipped) > 0 {
			meta += tui.StyleMuted.Render(fmt.Sprintf(" (%d skip)", len(r.Skipped)))
		}
		icon := tui.StyleChecked.Render("✓")
		if m.opts.DryRun {
			icon = tui.StyleInfoBadge.Render("•")
		}
		logLines = append(logLines, fmt.Sprintf("  %s %s %s%s", icon, tui.StyleText.Width(12).Render(name), tui.StyleMuted.Render(strings.Join(r.Copied, ", ")), meta))
	}

	content := header
	if len(logLines) > 0 {
		content += "\n\n" + strings.Join(logLines, "\n")
	}
	return tui.StyleCard.Width(m.width).Render(content) + "\n"
}

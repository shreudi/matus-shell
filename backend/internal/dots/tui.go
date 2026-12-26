package dots

import (
	"fmt"
	"os"
	"strings"
	"sync"
	"time"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/lipgloss"

	"matus/internal/hostenv"
)

// Standard ANSI 16-color palette only (0..15) so user terminal themes are
// always respected without emitting 256-color or truecolor escape codes.
const (
	ansiRed         = lipgloss.ANSIColor(1)
	ansiGreen       = lipgloss.ANSIColor(2)
	ansiYellow      = lipgloss.ANSIColor(3)
	ansiBlue        = lipgloss.ANSIColor(4)
	ansiMagenta     = lipgloss.ANSIColor(5)
	ansiCyan        = lipgloss.ANSIColor(6)
	ansiWhite       = lipgloss.ANSIColor(7)
	ansiBrightBlack = lipgloss.ANSIColor(8)
	ansiBrightCyan  = lipgloss.ANSIColor(14)
	ansiBrightWhite = lipgloss.ANSIColor(15)
)

const (
	defaultTUIWidth = 76
	maxTUIWidth     = 92
	minTUIWidth     = 52
	progressTick    = 80 * time.Millisecond
)

var (
	matusLogoLines = []string{
		" ▄████▄      ▄███▄   ",
		"████████▄   ████████▄",
		"██████████▄ ▀████████",
		"████████████▄ ███████",
		"█████████████ ███████",
		"███████▀████▀ ███████",
		"███████       ██████▀",
		" ▀███▀        ▀██▀   ",
	}

	spinnerFrames = []string{"⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"}

	styleLogo       = lipgloss.NewStyle().Foreground(ansiCyan).Bold(true)
	styleBrand      = lipgloss.NewStyle().Bold(true).Foreground(ansiBrightWhite)
	styleSubtitle   = lipgloss.NewStyle().Foreground(ansiBrightBlack)
	styleAccent     = lipgloss.NewStyle().Foreground(ansiCyan).Bold(true)
	styleCategory   = lipgloss.NewStyle().Bold(true).Foreground(ansiBlue)
	styleRule       = lipgloss.NewStyle().Foreground(ansiBrightBlack)
	styleCursor     = lipgloss.NewStyle().Foreground(ansiMagenta).Bold(true)
	styleActiveRow  = lipgloss.NewStyle().Bold(true).Foreground(ansiBrightWhite)
	styleChecked    = lipgloss.NewStyle().Foreground(ansiGreen).Bold(true)
	styleUnchecked  = lipgloss.NewStyle().Foreground(ansiBrightBlack)
	styleMuted      = lipgloss.NewStyle().Foreground(ansiBrightBlack)
	styleText       = lipgloss.NewStyle().Foreground(ansiWhite)
	styleWarn       = lipgloss.NewStyle().Foreground(ansiYellow)
	styleError      = lipgloss.NewStyle().Foreground(ansiRed).Bold(true)
	styleChanged    = lipgloss.NewStyle().Foreground(ansiYellow).Bold(true)
	styleOKBadge    = lipgloss.NewStyle().Foreground(ansiGreen).Bold(true)
	styleWarnBadge  = lipgloss.NewStyle().Foreground(ansiYellow).Bold(true)
	styleInfoBadge  = lipgloss.NewStyle().Foreground(ansiCyan)
	styleMutedBadge = lipgloss.NewStyle().Foreground(ansiBrightBlack)
	styleProgFilled = lipgloss.NewStyle().Foreground(ansiCyan).Bold(true)
	styleProgEmpty  = lipgloss.NewStyle().Foreground(ansiBrightBlack)
	styleProgIndet  = lipgloss.NewStyle().Foreground(ansiMagenta).Bold(true)
	styleKey        = lipgloss.NewStyle().Foreground(ansiBrightWhite).Bold(true)
	styleKeySep     = lipgloss.NewStyle().Foreground(ansiBrightBlack)
	styleCard       = lipgloss.NewStyle().Border(lipgloss.RoundedBorder()).BorderForeground(ansiBrightBlack).Padding(1, 2)
	styleHeaderCard = lipgloss.NewStyle().Border(lipgloss.RoundedBorder()).BorderForeground(ansiCyan).Padding(0, 2)
	styleDetailCard = lipgloss.NewStyle().Border(lipgloss.RoundedBorder()).BorderForeground(ansiBrightBlack).Padding(0, 2)
)

type tickMsg time.Time

func doTick() tea.Cmd {
	return tea.Tick(progressTick, func(t time.Time) tea.Msg {
		return tickMsg(t)
	})
}

func clampWidth(w int) int {
	if w <= 0 {
		return defaultTUIWidth
	}
	if w > maxTUIWidth {
		return maxTUIWidth
	}
	if w < minTUIWidth {
		return minTUIWidth
	}
	return w
}

func calcBarWidth(width int) int {
	barWidth := width - 34
	if barWidth < 18 {
		return 18
	}
	if barWidth > 36 {
		return 36
	}
	return barWidth
}

func renderProgressBar(width int, fraction float64) string {
	if width < 8 {
		width = 8
	}
	if fraction < 0 {
		fraction = 0
	}
	if fraction > 1 {
		fraction = 1
	}
	filled := int(fraction*float64(width) + 0.5)
	if filled > width {
		filled = width
	}
	empty := width - filled
	return styleProgFilled.Render(strings.Repeat("━", filled)) + styleProgEmpty.Render(strings.Repeat("─", empty))
}

func renderIndeterminateBar(width, frame int) string {
	if width < 12 {
		width = 12
	}
	seg := width / 4
	if seg < 4 {
		seg = 4
	}
	span := width - seg
	if span < 1 {
		span = 1
	}
	cycle := span * 2
	pos := frame % cycle
	if pos > span {
		pos = cycle - pos
	}
	left := strings.Repeat("─", pos)
	mid := strings.Repeat("━", seg)
	right := strings.Repeat("─", width-pos-seg)
	return styleProgEmpty.Render(left) + styleProgIndet.Render(mid) + styleProgEmpty.Render(right)
}

func renderLogoBanner(title, subtitle string, extraLines ...string) string {
	logo := styleLogo.Render(strings.Join(matusLogoLines, "\n"))
	rightLines := []string{
		styleBrand.Render(title),
		styleSubtitle.Render(subtitle),
	}
	if len(extraLines) > 0 {
		rightLines = append(rightLines, "")
		rightLines = append(rightLines, extraLines...)
	}
	right := lipgloss.NewStyle().MarginLeft(3).AlignVertical(lipgloss.Center).Render(strings.Join(rightLines, "\n"))
	return lipgloss.JoinHorizontal(lipgloss.Center, logo, right)
}

func renderCompactHeader(title, subtitle, rightPill string, innerWidth int) string {
	titleLine := styleBrand.Render("◆ " + title)
	left := titleLine
	if subtitle != "" {
		left += "\n" + styleSubtitle.Render(subtitle)
	}
	if rightPill == "" {
		return styleHeaderCard.Width(innerWidth).Render(left)
	}
	gap := innerWidth - lipgloss.Width(titleLine) - lipgloss.Width(rightPill) - 4
	if gap < 1 {
		return styleHeaderCard.Width(innerWidth).Render(left + "\n" + rightPill)
	}
	topLine := titleLine + strings.Repeat(" ", gap) + rightPill
	if subtitle != "" {
		topLine += "\n" + styleSubtitle.Render(subtitle)
	}
	return styleHeaderCard.Width(innerWidth).Render(topLine)
}

func renderKeyHints(pairs [][2]string) string {
	parts := make([]string, 0, len(pairs))
	for _, p := range pairs {
		parts = append(parts, styleKey.Render(p[0])+" "+styleMuted.Render(p[1]))
	}
	return strings.Join(parts, styleKeySep.Render("  ·  "))
}

func renderSectionRule(label string, width int) string {
	prefix := "── " + label + " "
	rem := width - lipgloss.Width(prefix)
	if rem < 2 {
		rem = 2
	}
	return styleCategory.Render("── "+label+" ") + styleRule.Render(strings.Repeat("─", rem))
}

func truncateText(s string, max int) string {
	if max <= 3 {
		return s
	}
	r := []rune(s)
	if len(r) <= max {
		return s
	}
	return string(r[:max-1]) + "…"
}

// --- Sync / Download TUI ---

type syncDoneMsg struct {
	dir    string
	source string
	err    error
}

type syncModel struct {
	override   string
	syncOnline bool
	frame      int
	startedAt  time.Time
	width      int
	done       bool
	dir        string
	source     string
	err        error
}

// RunSyncTUI resolves (cloning or pulling) matus-dots while displaying the
// Matus ASCII logo, spinner, and animated download bar.
func RunSyncTUI(override string, syncOnline bool) (string, string, error) {
	m := syncModel{
		override:   override,
		syncOnline: syncOnline,
		startedAt:  time.Now(),
		width:      defaultTUIWidth,
	}
	p := tea.NewProgram(m)
	finalModel, err := p.Run()
	if err != nil {
		return "", "", err
	}
	res := finalModel.(syncModel)
	return res.dir, res.source, res.err
}

func (m syncModel) Init() tea.Cmd {
	resolveCmd := func() tea.Msg {
		dir, source, err := ResolveDotsDir(m.override, m.syncOnline)
		return syncDoneMsg{dir: dir, source: source, err: err}
	}
	return tea.Batch(doTick(), resolveCmd)
}

func (m syncModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.WindowSizeMsg:
		m.width = clampWidth(msg.Width - 2)
	case tickMsg:
		if m.done {
			return m, nil
		}
		m.frame++
		return m, doTick()
	case syncDoneMsg:
		m.done = true
		m.dir = msg.dir
		m.source = msg.source
		m.err = msg.err
		return m, tea.Quit
	case tea.KeyMsg:
		if msg.String() == "ctrl+c" {
			m.done = true
			m.err = fmt.Errorf("cancelled")
			return m, tea.Quit
		}
	}
	return m, nil
}

func (m syncModel) View() string {
	barWidth := calcBarWidth(m.width)
	spin := styleAccent.Render(spinnerFrames[m.frame%len(spinnerFrames)])
	elapsed := time.Since(m.startedAt).Round(100 * time.Millisecond)

	status := fmt.Sprintf("%s Syncing matus-dots…", spin)
	if m.override != "" {
		status = fmt.Sprintf("%s Loading custom dots directory…", spin)
	}
	if m.done && m.err == nil {
		status = styleChecked.Render("✓ Ready") + styleMuted.Render(fmt.Sprintf(" (%s)", m.source))
	} else if m.done && m.err != nil {
		status = styleError.Render("✗ Sync failed")
	}

	bar := renderIndeterminateBar(barWidth, m.frame)
	if m.done && m.err == nil {
		bar = renderProgressBar(barWidth, 1.0)
	}

	meta := styleMuted.Render(fmt.Sprintf("elapsed %s  ·  ctrl+c cancel", elapsed))
	if m.done {
		meta = styleMuted.Render(fmt.Sprintf("completed in %s", elapsed))
	}

	body := renderLogoBanner(
		"MATUSHELL",
		"dotfiles sync & setup",
		status,
		bar,
		meta,
	)
	return styleCard.Width(m.width).Render(body) + "\n"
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
	components       []Component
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
func RunSetupTUI(dotsDir string, m *Manifest, preselect map[string]bool, changed map[string]bool, title string, env *hostenv.Snapshot) ([]Component, bool, error) {
	chosen, _, confirmed, err := runSetupTUI(dotsDir, m, preselect, changed, title, env, false)
	return chosen, confirmed, err
}

// RunSetupChoiceTUI launches the setup TUI starting at the install-method
// picker ("Install dots (recommended)" vs "Install dots with tapes (experimental)").
func RunSetupChoiceTUI(dotsDir string, m *Manifest, title string, env *hostenv.Snapshot) ([]Component, bool, bool, error) {
	return runSetupTUI(dotsDir, m, nil, nil, title, env, true)
}

func runSetupTUI(dotsDir string, m *Manifest, preselect map[string]bool, changed map[string]bool, title string, env *hostenv.Snapshot, showMethodPicker bool) ([]Component, bool, bool, error) {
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
	missing := CheckManifestOptionalDeps(m.Components, env)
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
		width:            defaultTUIWidth,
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

	var chosen []Component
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
func RunMissingDepsTUI(dotsDir string, components []Component, title string, env *hostenv.Snapshot) (bool, error) {
	if env == nil {
		env = hostenv.Detect()
	}
	sel := make(map[string]bool, len(components))
	for _, c := range components {
		sel[c.ID] = true
	}
	missing := CheckManifestOptionalDeps(components, env)
	if len(MissingDepOwnersFromMap(components, missing)) == 0 {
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
		width:           defaultTUIWidth,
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
		m.width = clampWidth(msg.Width - 2)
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
					if len(MissingDepOwnersFromMap(m.components, m.missingDeps)) > 0 {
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
				if len(MissingDepOwnersFromMap(m.selectedComponents(), m.missingDeps)) > 0 {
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

func (m setupModel) selectedComponents() []Component {
	var chosen []Component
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
	w := clampWidth(m.width)
	selectedCount := m.selectedCount()
	totalCount := len(m.components)

	pill := styleInfoBadge.Render(fmt.Sprintf("%d/%d selected", selectedCount, totalCount))
	if m.stage == stageMethod {
		pill = styleInfoBadge.Render("choose method")
	}
	var b strings.Builder
	b.WriteString(renderCompactHeader(m.title, "source: "+m.dotsDir, pill, w))
	b.WriteString("\n")

	if m.stage == stageMethod {
		options := []struct {
			label  string
			badge  string
			detail string
		}{
			{
				label:  "Install dots",
				badge:  styleOKBadge.Render("[recommended]"),
				detail: "Pick components from manifest.toml and apply with timestamped backups",
			},
			{
				label:  "Install dots with tapes",
				badge:  styleWarnBadge.Render("[experimental]"),
				detail: "Install all dots via tapes (auto-installs tapes if missing)",
			},
		}
		var rows []string
		for i, opt := range options {
			active := i == m.methodCursor
			cursor := "  "
			if active {
				cursor = styleCursor.Render("▸ ")
			}
			box := styleUnchecked.Render("○")
			label := styleMuted.Render(opt.label)
			if active {
				box = styleChecked.Render("◉")
				label = styleActiveRow.Render(opt.label)
			}
			rows = append(rows, fmt.Sprintf("%s%s %s %s\n     %s", cursor, box, label, opt.badge, styleMuted.Render(opt.detail)))
		}
		b.WriteString("\n" + styleCard.Width(w).Render(strings.Join(rows, "\n\n")) + "\n")
		b.WriteString("\n  " + renderKeyHints([][2]string{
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
		b.WriteString("  " + renderProgressBar(w-18, ratio) + " " + styleMuted.Render(fmt.Sprintf("%3d%% selected", int(ratio*100+0.5))) + "\n\n")

		lastCat := ""
		listWidth := w - 2
		for i, c := range m.components {
			if c.Category != lastCat {
				if lastCat != "" {
					b.WriteString("\n")
				}
				lastCat = c.Category
				b.WriteString("  " + renderSectionRule(strings.ToUpper(lastCat), listWidth-2) + "\n")
			}
			active := i == m.cursor
			cursor := "  "
			if active {
				cursor = styleCursor.Render("▸ ")
			}
			box := styleUnchecked.Render("○")
			if m.selected[c.ID] {
				box = styleChecked.Render("◉")
			}
			name := fmt.Sprintf("%-12s", c.Name)
			if active {
				name = styleActiveRow.Render(name)
			} else if m.selected[c.ID] {
				name = styleText.Render(name)
			} else {
				name = styleMuted.Render(name)
			}

			badges := ""
			if m.changed != nil && m.changed[c.ID] {
				badges += " " + styleChanged.Render("[changed]")
			}
			if miss := m.missingDeps[c.ID]; len(miss) > 0 {
				badges += " " + styleWarn.Render(fmt.Sprintf("[%d missing]", len(miss)))
			}

			descMax := w - 22 - lipgloss.Width(badges)
			desc := ""
			if descMax > 10 {
				desc = " " + styleMuted.Render(truncateText(c.Description, descMax))
			}

			b.WriteString(fmt.Sprintf("  %s%s %s%s%s\n", cursor, box, name, desc, badges))
		}

		// Focused component detail strip.
		if len(m.components) > 0 && m.cursor >= 0 && m.cursor < len(m.components) {
			c := m.components[m.cursor]
			status := targetStatusLabel(c.Target, c.OnlyIfMissing)
			detail := fmt.Sprintf("%s %s  %s %s",
				styleMuted.Render("target:"), styleAccent.Render(c.Target),
				styleMuted.Render("status:"), status,
			)
			if c.ID == "hypr" {
				detail += "\n" + styleMuted.Render("note:   hyprctl reload is deferred until full setup completes")
			}
			if miss := m.missingDeps[c.ID]; len(miss) > 0 {
				detail += "\n" + styleMuted.Render("missing: ") + styleWarn.Render(strings.Join(miss, ", "))
			}
			b.WriteString("\n" + styleDetailCard.Width(w).Render(detail) + "\n")
		}

		b.WriteString("\n  " + renderKeyHints([][2]string{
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
		missing := MissingDepOwnersFromMap(m.selectedComponents(), m.missingDeps)
		lines := make([]string, 0, len(missing))
		for _, info := range missing {
			lines = append(lines, fmt.Sprintf("%s %s  %s",
				styleWarn.Render("•"),
				styleActiveRow.Render(info.Package),
				styleMuted.Render("(needed by: "+strings.Join(info.ComponentNames, ", ")+")"),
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
		content := styleBrand.Render("Missing Packages") + "\n" +
			styleWarnBadge.Render(fmt.Sprintf("%d missing optional package(s)", len(missing))) + "\n\n" +
			strings.Join(lines, "\n") + "\n\n" +
			styleInfoBadge.Render(note)
		b.WriteString("\n" + styleCard.Width(w).Render(content) + "\n")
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
		b.WriteString("\n  " + renderKeyHints(hints) + "\n")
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
			styleChecked.Render("•"),
			styleActiveRow.Width(12).Render(c.Name),
			styleMuted.Render("→"),
			styleText.Render(c.Target),
			status,
		))
		for _, ex := range c.ExtraCopies {
			exStatus := recordTarget(ex.Target, ex.OnlyIfMissing)
			lines = append(lines, fmt.Sprintf("  %s %s %s %s  %s",
				styleMuted.Render("+"),
				styleMuted.Width(10).Render(ex.Source),
				styleMuted.Render("→"),
				styleMuted.Render(ex.Target),
				exStatus,
			))
		}
	}

	b.WriteString("\n")
	if selectedCount == 0 {
		b.WriteString(styleDetailCard.Width(w).Render(styleMuted.Render("No components selected.")))
		b.WriteString("\n")
	} else {
		summary := fmt.Sprintf("%s  ·  %s  ·  %s",
			styleOKBadge.Render(fmt.Sprintf("%d new", newCount)),
			styleWarnBadge.Render(fmt.Sprintf("%d backup", bakCount)),
			styleMutedBadge.Render(fmt.Sprintf("%d skip", skipCount)),
		)
		content := styleBrand.Render("Review & Conflict Preview") + "\n" +
			summary + "\n\n" +
			strings.Join(lines, "\n")
		if hasHypr {
			content += "\n\n" + styleInfoBadge.Render("Hyprland will reload once after all components finish installing.")
		}
		b.WriteString(styleCard.Width(w).Render(content) + "\n")
	}

	b.WriteString("\n  " + renderKeyHints([][2]string{
		{"enter", "apply"},
		{"esc", "back"},
		{"q", "quit"},
	}) + "\n")
	return b.String()
}

func targetStatusKind(target string, onlyIfMissing bool) (string, string) {
	if _, err := os.Lstat(ExpandHome(target)); err == nil {
		if onlyIfMissing {
			return styleMutedBadge.Render("[skip: exists]"), "skip"
		}
		return styleWarnBadge.Render("[backup]"), "backup"
	}
	return styleOKBadge.Render("[new]"), "new"
}

func targetStatusLabel(target string, onlyIfMissing bool) string {
	label, _ := targetStatusKind(target, onlyIfMissing)
	return label
}

// --- Apply Progress TUI ---

type applyStepMsg struct {
	index  int
	result ApplyResult
}

type applyModel struct {
	dotsDir string
	chosen  []Component
	opts    ApplyOptions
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
	Results         []ApplyResult
}

// Record folds a single component ApplyResult into the summary.
func (s *ApplySummary) Record(r ApplyResult) {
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
func RunApplyTUI(dotsDir string, chosen []Component, opts ApplyOptions) (ApplySummary, error) {
	m := applyModel{
		dotsDir: dotsDir,
		chosen:  chosen,
		opts:    opts,
		width:   defaultTUIWidth,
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
		res := ApplyComponent(dotsDir, comp, opts)
		return applyStepMsg{index: idx, result: res}
	}
}

func (m applyModel) Init() tea.Cmd {
	if len(m.chosen) == 0 {
		return tea.Quit
	}
	return tea.Batch(doTick(), m.runStep(0))
}

func (m applyModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.WindowSizeMsg:
		m.width = clampWidth(msg.Width - 2)
	case tickMsg:
		if m.done {
			return m, nil
		}
		m.frame++
		return m, doTick()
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

	barWidth := calcBarWidth(m.width)

	spin := styleAccent.Render(spinnerFrames[m.frame%len(spinnerFrames)])
	statusLine := fmt.Sprintf("%s Finishing…", spin)
	if !m.done && m.index < total {
		prefix := "Installing"
		if m.opts.DryRun {
			prefix = "Previewing"
		}
		statusLine = fmt.Sprintf("%s %s %s…", spin, prefix, styleActiveRow.Render(m.chosen[m.index].Name))
	} else if m.done {
		if m.summary.HadErr {
			statusLine = styleError.Render("✗ Completed with errors")
		} else if m.opts.DryRun {
			statusLine = styleChecked.Render("✓ Dry run complete")
		} else {
			statusLine = styleChecked.Render("✓ All components installed")
		}
	}

	progLine := fmt.Sprintf("%s  %s",
		renderProgressBar(barWidth, frac),
		styleBrand.Render(fmt.Sprintf("%3d%%", pct))+styleMuted.Render(fmt.Sprintf("  %d/%d", done, total)),
	)

	header := renderLogoBanner(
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
			logLines = append(logLines, fmt.Sprintf("  %s %s %s", styleError.Render("✗"), styleError.Width(12).Render(name), styleMuted.Render(r.Err.Error())))
			continue
		}
		meta := ""
		if len(r.BackedUp) > 0 {
			meta += styleWarn.Render(fmt.Sprintf(" (%d backup)", len(r.BackedUp)))
		}
		if len(r.Skipped) > 0 {
			meta += styleMuted.Render(fmt.Sprintf(" (%d skip)", len(r.Skipped)))
		}
		icon := styleChecked.Render("✓")
		if m.opts.DryRun {
			icon = styleInfoBadge.Render("•")
		}
		logLines = append(logLines, fmt.Sprintf("  %s %s %s%s", icon, styleText.Width(12).Render(name), styleMuted.Render(strings.Join(r.Copied, ", ")), meta))
	}

	content := header
	if len(logLines) > 0 {
		content += "\n\n" + strings.Join(logLines, "\n")
	}
	return styleCard.Width(m.width).Render(content) + "\n"
}

// --- Update Checklist TUI ---

// UpdateTUIOptions configures the interactive `matus update` TUI.
type UpdateTUIOptions struct {
	AURHelper     string
	PackageName   string
	DaemonRunning bool
}

// UpdatePlan is the user-confirmed set of actions for `matus update`.
type UpdatePlan struct {
	UpgradePackage bool
	UpdateDots     bool
	RestartDaemon  bool
}

type updateItem struct {
	label   string
	detail  string
	badge   string
	enabled bool
	checked bool
}

type updateModel struct {
	items     []updateItem
	cursor    int
	width     int
	confirmed bool
	cancelled bool
}

// RunUpdateTUI presents an interactive Bubble Tea checklist for `matus update`.
func RunUpdateTUI(opts UpdateTUIOptions) (UpdatePlan, bool, error) {
	helperDetail := "no paru/yay found on $PATH"
	helperBadge := styleMutedBadge.Render("[unavailable]")
	if opts.AURHelper != "" {
		if opts.PackageName != "" {
			helperDetail = fmt.Sprintf("via %s -Syu %s", opts.AURHelper, opts.PackageName)
		} else {
			helperDetail = fmt.Sprintf("via %s -Syu", opts.AURHelper)
		}
		helperBadge = styleOKBadge.Render("[" + opts.AURHelper + "]")
	}
	restartDetail := "daemon not running"
	restartBadge := styleMutedBadge.Render("[stopped]")
	if opts.DaemonRunning {
		restartDetail = "restart running matus daemon after upgrade"
		restartBadge = styleInfoBadge.Render("[running]")
	}

	m := updateModel{
		width: defaultTUIWidth,
		items: []updateItem{
			{label: "Update system", detail: helperDetail, badge: helperBadge, enabled: opts.AURHelper != "", checked: opts.AURHelper != ""},
			{label: "Update matus-dots (optional)", detail: "git pull & select changed dotfiles", badge: styleOKBadge.Render("[optional]"), enabled: true, checked: true},
			{label: "Restart matus daemon", detail: restartDetail, badge: restartBadge, enabled: opts.DaemonRunning, checked: opts.DaemonRunning},
		},
	}

	p := tea.NewProgram(m)
	finalModel, err := p.Run()
	if err != nil {
		return UpdatePlan{}, false, err
	}
	res := finalModel.(updateModel)
	if !res.confirmed || res.cancelled {
		return UpdatePlan{}, false, nil
	}
	return UpdatePlan{
		UpgradePackage: res.items[0].enabled && res.items[0].checked,
		UpdateDots:     res.items[1].enabled && res.items[1].checked,
		RestartDaemon:  res.items[2].enabled && res.items[2].checked,
	}, true, nil
}

func (m updateModel) Init() tea.Cmd { return nil }

func (m updateModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.WindowSizeMsg:
		m.width = clampWidth(msg.Width - 2)
	case tea.KeyMsg:
		switch msg.String() {
		case "ctrl+c", "q", "esc":
			m.cancelled = true
			return m, tea.Quit
		case "up", "k":
			if m.cursor > 0 {
				m.cursor--
			}
		case "down", "j":
			if m.cursor < len(m.items)-1 {
				m.cursor++
			}
		case " ":
			if m.items[m.cursor].enabled {
				m.items[m.cursor].checked = !m.items[m.cursor].checked
			}
		case "enter":
			m.confirmed = true
			return m, tea.Quit
		}
	}
	return m, nil
}

func (m updateModel) View() string {
	w := clampWidth(m.width)
	selectedSteps := 0
	for _, it := range m.items {
		if it.enabled && it.checked {
			selectedSteps++
		}
	}

	ratio := 0.0
	if len(m.items) > 0 {
		ratio = float64(selectedSteps) / float64(len(m.items))
	}
	stepBar := renderProgressBar(24, ratio)
	header := renderLogoBanner(
		"MATUSHELL UPDATE",
		"choose update steps to run",
		styleInfoBadge.Render(fmt.Sprintf("%d/%d steps selected", selectedSteps, len(m.items))),
		stepBar,
	)

	var rows []string
	for i, it := range m.items {
		active := i == m.cursor
		cursor := "  "
		if active {
			cursor = styleCursor.Render("▸ ")
		}
		box := styleUnchecked.Render("○")
		if !it.enabled {
			box = styleMuted.Render("–")
		} else if it.checked {
			box = styleChecked.Render("◉")
		}

		label := it.label
		if !it.enabled {
			label = styleMuted.Render(label)
		} else if active {
			label = styleActiveRow.Render(label)
		} else {
			label = styleText.Render(label)
		}

		rows = append(rows, fmt.Sprintf("%s%s %s %s\n     %s", cursor, box, label, it.badge, styleMuted.Render(it.detail)))
	}

	card := styleCard.Width(w).Render(header + "\n\n" + strings.Join(rows, "\n\n"))
	hints := "  " + renderKeyHints([][2]string{
		{"↑/↓", "move"},
		{"space", "toggle"},
		{"enter", "run"},
		{"q", "quit"},
	})
	return card + "\n" + hints + "\n"
}

// --- Doctor TUI ---

// DoctorCheckItem is a single diagnostic result rendered by the doctor TUI.
type DoctorCheckItem struct {
	Section string
	Name    string
	Status  string // "ok", "warn", "fail"
	Detail  string
	Hint    string
}

// DoctorReportData carries the completed doctor scan into the TUI renderer.
type DoctorReportData struct {
	Version         string
	Distro          string
	Checks          []DoctorCheckItem
	Passed          int
	Warnings        int
	Failed          int
	InstallCommands []string
}

type doctorDoneMsg struct {
	report DoctorReportData
}

type doctorScanModel struct {
	version   string
	run       func() DoctorReportData
	frame     int
	startedAt time.Time
	width     int
	done      bool
	cancelled bool
	report    DoctorReportData
}

// RunDoctorScanTUI runs the diagnostic callback while showing the Matus ASCII
// logo, animated spinner, and sliding progress bar, then returns the report
// and whether the user cancelled with ctrl+c.
func RunDoctorScanTUI(version string, run func() DoctorReportData) (DoctorReportData, bool) {
	var (
		once   sync.Once
		cached DoctorReportData
	)
	runOnce := func() DoctorReportData {
		once.Do(func() {
			cached = run()
		})
		return cached
	}

	m := doctorScanModel{
		version:   version,
		run:       runOnce,
		startedAt: time.Now(),
		width:     defaultTUIWidth,
	}
	p := tea.NewProgram(m)
	finalModel, err := p.Run()
	if err != nil {
		return runOnce(), false
	}
	res := finalModel.(doctorScanModel)
	return res.report, res.cancelled
}

func (m doctorScanModel) Init() tea.Cmd {
	scanCmd := func() tea.Msg {
		return doctorDoneMsg{report: m.run()}
	}
	return tea.Batch(doTick(), scanCmd)
}

func (m doctorScanModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.WindowSizeMsg:
		m.width = clampWidth(msg.Width - 2)
	case tickMsg:
		if m.done {
			return m, nil
		}
		m.frame++
		return m, doTick()
	case doctorDoneMsg:
		m.done = true
		m.report = msg.report
		return m, tea.Quit
	case tea.KeyMsg:
		if msg.String() == "ctrl+c" {
			m.cancelled = true
			return m, tea.Quit
		}
	}
	return m, nil
}

func (m doctorScanModel) View() string {
	barWidth := calcBarWidth(m.width)
	spin := styleAccent.Render(spinnerFrames[m.frame%len(spinnerFrames)])
	elapsed := time.Since(m.startedAt).Round(100 * time.Millisecond)

	status := fmt.Sprintf("%s Scanning system dependencies…", spin)
	subtitle := "environment & dependency check"
	bar := renderIndeterminateBar(barWidth, m.frame)
	meta := styleMuted.Render(fmt.Sprintf("v%s  ·  elapsed %s", m.version, elapsed))

	if m.done {
		if m.report.Distro != "" {
			subtitle = fmt.Sprintf("v%s  ·  %s", m.version, m.report.Distro)
		}
		if m.report.Failed > 0 {
			status = styleError.Render(fmt.Sprintf("✗ Found %d issue(s)", m.report.Failed))
		} else if m.report.Warnings > 0 {
			status = styleWarn.Render(fmt.Sprintf("⚠ Ready with %d warning(s)", m.report.Warnings))
		} else {
			status = styleChecked.Render("✓ All checks passed")
		}
		bar = renderProgressBar(barWidth, 1.0)
		meta = styleMuted.Render(fmt.Sprintf("completed in %s", elapsed))
	}

	body := renderLogoBanner(
		"MATUSHELL DOCTOR",
		subtitle,
		status,
		bar,
		meta,
	)
	return styleCard.Width(m.width).Render(body) + "\n"
}

// RenderDoctorReportTUI renders the doctor check sections, install hints, and
// bottom summary card using standard ANSI 16 colors only. The logo/progress
// header is rendered once above by RunDoctorScanTUI.
func RenderDoctorReportTUI(report DoctorReportData) string {
	w := defaultTUIWidth
	total := report.Passed + report.Warnings + report.Failed
	ratio := 0.0
	if total > 0 {
		ratio = float64(report.Passed) / float64(total)
	}
	pct := int(ratio*100 + 0.5)

	summaryPills := fmt.Sprintf("%s  ·  %s  ·  %s",
		styleOKBadge.Render(fmt.Sprintf("%d ok", report.Passed)),
		styleWarnBadge.Render(fmt.Sprintf("%d warn", report.Warnings)),
		styleError.Render(fmt.Sprintf("%d fail", report.Failed)),
	)
	healthBar := fmt.Sprintf("%s  %s",
		renderProgressBar(24, ratio),
		styleBrand.Render(fmt.Sprintf("%3d%%", pct))+styleMuted.Render(fmt.Sprintf("  %d/%d", report.Passed, total)),
	)

	var sections []string
	currentSection := ""
	var sectionLines []string
	flushSection := func() {
		if currentSection == "" {
			return
		}
		sections = append(sections, renderSectionRule(strings.ToUpper(currentSection), w-4)+"\n"+strings.Join(sectionLines, "\n"))
		sectionLines = nil
	}

	for _, c := range report.Checks {
		if c.Section != currentSection {
			flushSection()
			currentSection = c.Section
		}
		var icon string
		nameStyle := styleText
		switch c.Status {
		case "ok":
			icon = styleChecked.Render("✓")
		case "warn":
			icon = styleWarn.Render("⚠")
			nameStyle = styleWarn
		case "fail":
			icon = styleError.Render("✗")
			nameStyle = styleError
		default:
			icon = styleMuted.Render("•")
		}
		line := fmt.Sprintf("  %s %s", icon, nameStyle.Width(30).Render(c.Name))
		if c.Detail != "" {
			line += " " + styleMuted.Render(c.Detail)
		}
		sectionLines = append(sectionLines, line)
		if c.Hint != "" {
			sectionLines = append(sectionLines, "      "+styleMuted.Render("→ "+c.Hint))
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
			cmds = append(cmds, styleAccent.Render("$ ")+styleText.Render(cmd))
		}
		out.WriteString("\n")
		out.WriteString(styleDetailCard.Width(w).Render(
			styleBrand.Render("Install missing packages") + "\n" + strings.Join(cmds, "\n"),
		))
		out.WriteString("\n")
	}

	out.WriteString("\n")
	out.WriteString(styleDetailCard.Width(w).Render(
		styleBrand.Render("Summary") + "  " + summaryPills + "  " + healthBar,
	))
	out.WriteString("\n")

	return out.String()
}

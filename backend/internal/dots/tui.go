package dots

import (
	"fmt"
	"os"
	"strings"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/lipgloss"
)

var (
	styleTitle    = lipgloss.NewStyle().Bold(true).Foreground(lipgloss.Color("212")).MarginBottom(1)
	styleCategory = lipgloss.NewStyle().Bold(true).Foreground(lipgloss.Color("75")).MarginTop(1)
	styleCursor   = lipgloss.NewStyle().Foreground(lipgloss.Color("212")).Bold(true)
	styleChecked  = lipgloss.NewStyle().Foreground(lipgloss.Color("42")).Bold(true)
	styleMuted    = lipgloss.NewStyle().Foreground(lipgloss.Color("241"))
	styleWarn     = lipgloss.NewStyle().Foreground(lipgloss.Color("214"))
	styleChanged  = lipgloss.NewStyle().Foreground(lipgloss.Color("220")).Bold(true)
	styleHelp     = lipgloss.NewStyle().Foreground(lipgloss.Color("244")).MarginTop(1)
)

type setupStage int

const (
	stageSelect setupStage = iota
	stageConfirm
)

type setupModel struct {
	title       string
	dotsDir     string
	components  []Component
	selected    map[string]bool
	changed     map[string]bool
	missingDeps map[string][]string
	cursor      int
	stage       setupStage
	confirmed   bool
	cancelled   bool
}

// RunSetupTUI launches an interactive Bubble Tea checklist for selecting dotfile
// components and previewing conflicts before applying.
func RunSetupTUI(dotsDir string, m *Manifest, preselect map[string]bool, changed map[string]bool, title string) ([]Component, bool, error) {
	sel := make(map[string]bool, len(m.Components))
	missing := make(map[string][]string, len(m.Components))
	for _, c := range m.Components {
		if preselect != nil {
			sel[c.ID] = preselect[c.ID]
		} else {
			sel[c.ID] = c.Default
		}
		if len(c.OptionalDeps) > 0 {
			_, miss := CheckOptionalDeps(c.OptionalDeps)
			missing[c.ID] = miss
		}
	}
	model := setupModel{
		title:       title,
		dotsDir:     dotsDir,
		components:  m.Components,
		selected:    sel,
		changed:     changed,
		missingDeps: missing,
	}

	p := tea.NewProgram(model)
	finalModel, err := p.Run()
	if err != nil {
		return nil, false, err
	}
	res := finalModel.(setupModel)
	if !res.confirmed || res.cancelled {
		return nil, false, nil
	}

	var chosen []Component
	for _, c := range res.components {
		if res.selected[c.ID] {
			chosen = append(chosen, c)
		}
	}
	return chosen, true, nil
}

func (m setupModel) Init() tea.Cmd { return nil }

func (m setupModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.KeyMsg:
		switch msg.String() {
		case "ctrl+c", "q":
			m.cancelled = true
			return m, tea.Quit
		case "esc":
			if m.stage == stageConfirm {
				m.stage = stageSelect
				return m, nil
			}
			m.cancelled = true
			return m, tea.Quit
		}

		if m.stage == stageSelect {
			switch msg.String() {
			case "up", "k":
				if m.cursor > 0 {
					m.cursor--
				}
			case "down", "j":
				if m.cursor < len(m.components)-1 {
					m.cursor++
				}
			case " ":
				m.toggleCurrent()
			case "a":
				for _, c := range m.components {
					m.selected[c.ID] = c.Default
				}
			case "n":
				for _, c := range m.components {
					m.selected[c.ID] = false
				}
			case "enter":
				m.stage = stageConfirm
			}
		} else {
			switch msg.String() {
			case "y", "enter":
				m.confirmed = true
				return m, tea.Quit
			case "n":
				m.stage = stageSelect
			}
		}
	}
	return m, nil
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

func (m setupModel) View() string {
	var b strings.Builder
	b.WriteString(styleTitle.Render(m.title))
	b.WriteString("\n")
	b.WriteString(styleMuted.Render("Dots source: " + m.dotsDir))
	b.WriteString("\n")

	if m.stage == stageSelect {
		lastCat := ""
		for i, c := range m.components {
			if c.Category != lastCat {
				lastCat = c.Category
				b.WriteString(styleCategory.Render("[" + lastCat + "]"))
				b.WriteString("\n")
			}
			cursor := "  "
			if i == m.cursor {
				cursor = styleCursor.Render("▸ ")
			}
			box := "[ ]"
			if m.selected[c.ID] {
				box = styleChecked.Render("[x]")
			}
			line := fmt.Sprintf("%s%s %-12s %s", cursor, box, c.Name, styleMuted.Render(c.Description))
			if m.changed != nil && m.changed[c.ID] {
				line += " " + styleChanged.Render("[changed]")
			}
			if miss := m.missingDeps[c.ID]; len(miss) > 0 {
				line += " " + styleWarn.Render(fmt.Sprintf("[missing: %s]", strings.Join(miss, ", ")))
			}
			b.WriteString(line + "\n")
		}
		b.WriteString(styleHelp.Render("↑/↓ move • space toggle • a defaults • n none • enter preview • q quit"))
		return b.String()
	}

	b.WriteString("\n" + styleCategory.Render("Review & Conflict Preview") + "\n")
	count := 0
	for _, c := range m.components {
		if !m.selected[c.ID] {
			continue
		}
		count++
		target := ExpandHome(c.Target)
		status := styleChecked.Render("new")
		if _, err := os.Lstat(target); err == nil {
			status = styleWarn.Render("exists -> backup")
		}
		b.WriteString(fmt.Sprintf("  • %-12s -> %s (%s)\n", c.Name, c.Target, status))
		for _, ex := range c.ExtraCopies {
			exTarget := ExpandHome(ex.Target)
			exStatus := styleChecked.Render("new")
			if _, err := os.Lstat(exTarget); err == nil {
				if ex.OnlyIfMissing {
					exStatus = styleMuted.Render("exists -> skip")
				} else {
					exStatus = styleWarn.Render("exists -> backup")
				}
			}
			b.WriteString(fmt.Sprintf("    + %-10s -> %s (%s)\n", ex.Source, ex.Target, exStatus))
		}
	}
	if count == 0 {
		b.WriteString(styleMuted.Render("  No components selected.\n"))
	}
	b.WriteString(styleHelp.Render("y/enter apply • n/esc back • q quit"))
	return b.String()
}

// UpdateTUIOptions configures the interactive `matus update` TUI.
type UpdateTUIOptions struct {
	AURHelper     string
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
	enabled bool
	checked bool
}

type updateModel struct {
	items     []updateItem
	cursor    int
	confirmed bool
	cancelled bool
}

// RunUpdateTUI presents an interactive Bubble Tea checklist for `matus update`.
func RunUpdateTUI(opts UpdateTUIOptions) (UpdatePlan, bool, error) {
	helperDetail := "no paru/yay found on $PATH"
	if opts.AURHelper != "" {
		helperDetail = fmt.Sprintf("via %s -Syu matus-shell", opts.AURHelper)
	}
	restartDetail := "daemon not running"
	if opts.DaemonRunning {
		restartDetail = "restart running matus daemon after upgrade"
	}

	m := updateModel{
		items: []updateItem{
			{label: "Upgrade matus-shell package", detail: helperDetail, enabled: opts.AURHelper != "", checked: opts.AURHelper != ""},
			{label: "Update matus-dots (optional)", detail: "git pull ~/.local/share/matus/dots and open dot selector", enabled: true, checked: true},
			{label: "Restart matus daemon", detail: restartDetail, enabled: opts.DaemonRunning, checked: opts.DaemonRunning},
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
		case "enter", "y":
			m.confirmed = true
			return m, tea.Quit
		}
	}
	return m, nil
}

func (m updateModel) View() string {
	var b strings.Builder
	b.WriteString(styleTitle.Render("Matushell Update"))
	b.WriteString("\n")
	for i, it := range m.items {
		cursor := "  "
		if i == m.cursor {
			cursor = styleCursor.Render("▸ ")
		}
		box := "[ ]"
		if !it.enabled {
			box = styleMuted.Render("[-]")
		} else if it.checked {
			box = styleChecked.Render("[x]")
		}
		b.WriteString(fmt.Sprintf("%s%s %s %s\n", cursor, box, it.label, styleMuted.Render("("+it.detail+")")))
	}
	b.WriteString(styleHelp.Render("↑/↓ move • space toggle • enter run • q quit"))
	return b.String()
}

package setup

import (
	"fmt"
	"strings"

	tea "github.com/charmbracelet/bubbletea"

	"matus/internal/cli/tui"
)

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

// runUpdateTUI presents an interactive Bubble Tea checklist for `matus update`.
func runUpdateTUI(opts UpdateTUIOptions) (UpdatePlan, bool, error) {
	helperDetail := "no paru/yay found on $PATH"
	helperBadge := tui.StyleMutedBadge.Render("[unavailable]")
	if opts.AURHelper != "" {
		helperDetail = "via " + opts.AURHelper + " " + strings.Join(buildSystemUpdateArgs(opts.PackageName), " ")
		helperBadge = tui.StyleOKBadge.Render("[" + opts.AURHelper + "]")
	}
	restartDetail := "daemon not running"
	restartBadge := tui.StyleMutedBadge.Render("[stopped]")
	if opts.DaemonRunning {
		restartDetail = "restart running matus daemon after upgrade"
		restartBadge = tui.StyleInfoBadge.Render("[running]")
	}

	m := updateModel{
		width: tui.DefaultWidth,
		items: []updateItem{
			{label: "Update system", detail: helperDetail, badge: helperBadge, enabled: opts.AURHelper != "", checked: opts.AURHelper != ""},
			{label: "Update matus-dots (optional)", detail: "git pull & select changed dotfiles", badge: tui.StyleOKBadge.Render("[optional]"), enabled: true, checked: true},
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
		m.width = tui.ClampWidth(msg.Width - 2)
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
	w := tui.ClampWidth(m.width)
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
	stepBar := tui.ProgressBar(24, ratio)
	header := tui.LogoBanner(
		"MATUSHELL UPDATE",
		"choose update steps to run",
		tui.StyleInfoBadge.Render(fmt.Sprintf("%d/%d steps selected", selectedSteps, len(m.items))),
		stepBar,
	)

	var rows []string
	for i, it := range m.items {
		active := i == m.cursor
		cursor := "  "
		if active {
			cursor = tui.StyleCursor.Render("▸ ")
		}
		box := tui.StyleUnchecked.Render("○")
		if !it.enabled {
			box = tui.StyleMuted.Render("–")
		} else if it.checked {
			box = tui.StyleChecked.Render("◉")
		}

		label := it.label
		if !it.enabled {
			label = tui.StyleMuted.Render(label)
		} else if active {
			label = tui.StyleActiveRow.Render(label)
		} else {
			label = tui.StyleText.Render(label)
		}

		rows = append(rows, fmt.Sprintf("%s%s %s %s\n     %s", cursor, box, label, it.badge, tui.StyleMuted.Render(it.detail)))
	}

	card := tui.StyleCard.Width(w).Render(header + "\n\n" + strings.Join(rows, "\n\n"))
	hints := "  " + tui.KeyHints([][2]string{
		{"↑/↓", "move"},
		{"space", "toggle"},
		{"enter", "run"},
		{"q", "quit"},
	})
	return card + "\n" + hints + "\n"
}

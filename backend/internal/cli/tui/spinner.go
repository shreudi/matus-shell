package tui

import (
	"fmt"
	"sync"
	"time"

	tea "github.com/charmbracelet/bubbletea"
)

// SpinnerConfig configures the generic async-task spinner Bubble Tea model.
type SpinnerConfig[T any] struct {
	Title         string
	Subtitle      string
	RunningStatus string
	RunningMeta   func(elapsed time.Duration) string
	DoneView      func(res T, err error, elapsed time.Duration) (subtitle, status, meta string)
}

type tickMsg time.Time

func doTick() tea.Cmd {
	return tea.Tick(ProgressTick, func(t time.Time) tea.Msg {
		return tickMsg(t)
	})
}

type spinnerDoneMsg[T any] struct {
	result T
	err    error
}

type spinnerModel[T any] struct {
	cfg       SpinnerConfig[T]
	run       func() (T, error)
	frame     int
	startedAt time.Time
	width     int
	done      bool
	cancelled bool
	result    T
	err       error
}

// RunSpinner executes run in the background while displaying the Matus ASCII
// logo, animated spinner, and progress bar. If the Bubble Tea program fails to
// start or run, it falls back to running run once without double execution.
func RunSpinner[T any](cfg SpinnerConfig[T], run func() (T, error)) (result T, cancelled bool, err error) {
	var (
		once      sync.Once
		cachedRes T
		cachedErr error
	)
	runOnce := func() (T, error) {
		once.Do(func() {
			if run != nil {
				cachedRes, cachedErr = run()
			}
		})
		return cachedRes, cachedErr
	}

	m := spinnerModel[T]{
		cfg:       cfg,
		run:       runOnce,
		startedAt: time.Now(),
		width:     DefaultWidth,
	}
	p := tea.NewProgram(m)
	finalModel, runErr := p.Run()
	if runErr != nil {
		res, err := runOnce()
		return res, false, err
	}
	res := finalModel.(spinnerModel[T])
	return res.result, res.cancelled, res.err
}

func (m spinnerModel[T]) Init() tea.Cmd {
	taskCmd := func() tea.Msg {
		var (
			res T
			err error
		)
		if m.run != nil {
			res, err = m.run()
		}
		return spinnerDoneMsg[T]{result: res, err: err}
	}
	return tea.Batch(doTick(), taskCmd)
}

func (m spinnerModel[T]) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.WindowSizeMsg:
		m.width = ClampWidth(msg.Width - 2)
	case tickMsg:
		if m.done || m.cancelled {
			return m, nil
		}
		m.frame++
		return m, doTick()
	case spinnerDoneMsg[T]:
		m.done = true
		m.result = msg.result
		m.err = msg.err
		return m, tea.Quit
	case tea.KeyMsg:
		if msg.String() == "ctrl+c" {
			m.cancelled = true
			return m, tea.Quit
		}
	}
	return m, nil
}

func (m spinnerModel[T]) View() string {
	barWidth := CalcBarWidth(m.width)
	spin := StyleAccent.Render(SpinnerFrames[m.frame%len(SpinnerFrames)])
	elapsed := time.Since(m.startedAt).Round(100 * time.Millisecond)

	subtitle := m.cfg.Subtitle
	status := fmt.Sprintf("%s %s", spin, m.cfg.RunningStatus)
	bar := IndeterminateBar(barWidth, m.frame)
	meta := StyleMuted.Render(fmt.Sprintf("elapsed %s  ·  ctrl+c cancel", elapsed))
	if m.cfg.RunningMeta != nil {
		meta = m.cfg.RunningMeta(elapsed)
	}

	if m.done {
		if m.err == nil {
			status = StyleChecked.Render("✓ Done")
			bar = ProgressBar(barWidth, 1.0)
		} else {
			status = StyleError.Render("✗ Failed")
		}
		meta = StyleMuted.Render(fmt.Sprintf("completed in %s", elapsed))

		if m.cfg.DoneView != nil {
			sub, st, mt := m.cfg.DoneView(m.result, m.err, elapsed)
			if sub != "" {
				subtitle = sub
			}
			if st != "" {
				status = st
			}
			if mt != "" {
				meta = mt
			}
		}
	}

	body := LogoBanner(
		m.cfg.Title,
		subtitle,
		status,
		bar,
		meta,
	)
	return StyleCard.Width(m.width).Render(body) + "\n"
}

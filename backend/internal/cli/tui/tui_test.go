package tui

import (
	"errors"
	"os"
	"strings"
	"testing"
	"time"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/lipgloss"
)

func TestClampWidth(t *testing.T) {
	tests := []struct {
		name string
		in   int
		want int
	}{
		{name: "zero returns default", in: 0, want: DefaultWidth},
		{name: "negative returns default", in: -10, want: DefaultWidth},
		{name: "below min clamps to min", in: 20, want: MinWidth},
		{name: "at min", in: MinWidth, want: MinWidth},
		{name: "within bounds", in: 70, want: 70},
		{name: "at max", in: MaxWidth, want: MaxWidth},
		{name: "above max clamps to max", in: 140, want: MaxWidth},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := ClampWidth(tc.in); got != tc.want {
				t.Errorf("ClampWidth(%d) = %d, want %d", tc.in, got, tc.want)
			}
		})
	}
}

func TestCalcBarWidth(t *testing.T) {
	tests := []struct {
		name  string
		width int
		want  int
	}{
		{name: "very narrow clamps to 18", width: 20, want: 18},
		{name: "threshold min", width: 52, want: 18},
		{name: "mid width", width: 60, want: 26},
		{name: "default width", width: DefaultWidth, want: 36},
		{name: "wide clamps to 36", width: 120, want: 36},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := CalcBarWidth(tc.width); got != tc.want {
				t.Errorf("CalcBarWidth(%d) = %d, want %d", tc.width, got, tc.want)
			}
		})
	}
}

func TestProgressBar(t *testing.T) {
	tests := []struct {
		name       string
		width      int
		fraction   float64
		wantWidth  int
		wantFilled int
		wantEmpty  int
	}{
		{name: "empty", width: 10, fraction: 0, wantWidth: 10, wantFilled: 0, wantEmpty: 10},
		{name: "half", width: 10, fraction: 0.5, wantWidth: 10, wantFilled: 5, wantEmpty: 5},
		{name: "full", width: 10, fraction: 1.0, wantWidth: 10, wantFilled: 10, wantEmpty: 0},
		{name: "negative clamps to 0", width: 10, fraction: -0.5, wantWidth: 10, wantFilled: 0, wantEmpty: 10},
		{name: "above 1 clamps to 1", width: 10, fraction: 1.5, wantWidth: 10, wantFilled: 10, wantEmpty: 0},
		{name: "small width clamps to 8", width: 3, fraction: 0.5, wantWidth: 8, wantFilled: 4, wantEmpty: 4},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := ProgressBar(tc.width, tc.fraction)
			if w := lipgloss.Width(got); w != tc.wantWidth {
				t.Errorf("width = %d, want %d", w, tc.wantWidth)
			}
			if n := strings.Count(got, "━"); n != tc.wantFilled {
				t.Errorf("filled glyphs = %d, want %d", n, tc.wantFilled)
			}
			if n := strings.Count(got, "─"); n != tc.wantEmpty {
				t.Errorf("empty glyphs = %d, want %d", n, tc.wantEmpty)
			}
		})
	}
}

func TestIndeterminateBar(t *testing.T) {
	tests := []struct {
		name      string
		width     int
		frame     int
		wantWidth int
		wantSeg   int
	}{
		{name: "default frame 0", width: 20, frame: 0, wantWidth: 20, wantSeg: 5},
		{name: "bounce forward", width: 20, frame: 5, wantWidth: 20, wantSeg: 5},
		{name: "bounce reverse", width: 20, frame: 18, wantWidth: 20, wantSeg: 5},
		{name: "small width clamps to 12", width: 4, frame: 0, wantWidth: 12, wantSeg: 4},
		{name: "negative frame safe", width: 20, frame: -3, wantWidth: 20, wantSeg: 5},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := IndeterminateBar(tc.width, tc.frame)
			if w := lipgloss.Width(got); w != tc.wantWidth {
				t.Errorf("width = %d, want %d", w, tc.wantWidth)
			}
			if n := strings.Count(got, "━"); n != tc.wantSeg {
				t.Errorf("segment glyphs = %d, want %d", n, tc.wantSeg)
			}
			if n := strings.Count(got, "─"); n != tc.wantWidth-tc.wantSeg {
				t.Errorf("track glyphs = %d, want %d", n, tc.wantWidth-tc.wantSeg)
			}
		})
	}
}

func TestTruncateText(t *testing.T) {
	tests := []struct {
		name string
		in   string
		max  int
		want string
	}{
		{name: "max <= 3 leaves unchanged", in: "hello world", max: 3, want: "hello world"},
		{name: "shorter than max", in: "hello", max: 10, want: "hello"},
		{name: "exact fit", in: "hello", max: 5, want: "hello"},
		{name: "truncated ascii", in: "hello world", max: 6, want: "hello…"},
		{name: "truncated multibyte runes", in: "αβγδεζη", max: 5, want: "αβγδ…"},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := TruncateText(tc.in, tc.max); got != tc.want {
				t.Errorf("TruncateText(%q, %d) = %q, want %q", tc.in, tc.max, got, tc.want)
			}
		})
	}
}

func TestSectionRule(t *testing.T) {
	tests := []struct {
		name      string
		label     string
		width     int
		wantWidth int
	}{
		{name: "fits target width", label: "Core", width: 30, wantWidth: 30},
		{name: "narrow keeps min 2 trailing dashes", label: "Very Long Section", width: 10, wantWidth: lipgloss.Width("── Very Long Section ──")},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := SectionRule(tc.label, tc.width)
			if !strings.Contains(got, tc.label) {
				t.Errorf("SectionRule(%q, %d) = %q, missing label", tc.label, tc.width, got)
			}
			if w := lipgloss.Width(got); w != tc.wantWidth {
				t.Errorf("width = %d, want %d", w, tc.wantWidth)
			}
		})
	}
}

func TestKeyHints(t *testing.T) {
	tests := []struct {
		name     string
		pairs    [][2]string
		contains []string
		wantSep  bool
	}{
		{name: "empty", pairs: nil, wantSep: false},
		{name: "single pair", pairs: [][2]string{{"q", "quit"}}, contains: []string{"q", "quit"}, wantSep: false},
		{name: "multiple pairs", pairs: [][2]string{{"↑/↓", "move"}, {"enter", "run"}}, contains: []string{"↑/↓", "move", "enter", "run"}, wantSep: true},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := KeyHints(tc.pairs)
			for _, sub := range tc.contains {
				if !strings.Contains(got, sub) {
					t.Errorf("KeyHints() = %q, missing %q", got, sub)
				}
			}
			hasSep := strings.Contains(got, "·")
			if hasSep != tc.wantSep {
				t.Errorf("KeyHints() has separator = %v, want %v", hasSep, tc.wantSep)
			}
		})
	}
}

func TestPaintStream(t *testing.T) {
	tmp, err := os.CreateTemp(t.TempDir(), "tui-test-*")
	if err != nil {
		t.Fatalf("CreateTemp: %v", err)
	}
	t.Cleanup(func() { _ = tmp.Close() })

	tests := []struct {
		name    string
		file    *os.File
		noColor string
		term    string
		code    string
		in      string
		want    string
	}{
		{name: "nil file disables color", file: nil, code: "\033[31m", in: "hello", want: "hello"},
		{name: "regular file disables color", file: tmp, code: "\033[31m", in: "hello", want: "hello"},
		{name: "NO_COLOR disables color", file: nil, noColor: "1", code: "\033[31m", in: "hello", want: "hello"},
		{name: "TERM=dumb disables color", file: nil, term: "dumb", code: "\033[31m", in: "hello", want: "hello"},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			t.Setenv("NO_COLOR", tc.noColor)
			t.Setenv("TERM", tc.term)
			if got := PaintStream(tc.file, tc.code, tc.in); got != tc.want {
				t.Errorf("PaintStream() = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestSpinnerModelTransitions(t *testing.T) {
	newModel := func(cfg SpinnerConfig[string]) spinnerModel[string] {
		return spinnerModel[string]{
			cfg:       cfg,
			startedAt: time.Now(),
			width:     DefaultWidth,
		}
	}

	t.Run("window resize clamps width", func(t *testing.T) {
		tests := []struct {
			msgWidth int
			want     int
		}{
			{msgWidth: 40, want: MinWidth},
			{msgWidth: 70, want: 68},
			{msgWidth: 200, want: MaxWidth},
		}
		for _, tc := range tests {
			m := newModel(SpinnerConfig[string]{Title: "MATUS"})
			updated, cmd := m.Update(tea.WindowSizeMsg{Width: tc.msgWidth, Height: 24})
			got := updated.(spinnerModel[string])
			if got.width != tc.want {
				t.Errorf("WindowSizeMsg(%d): width = %d, want %d", tc.msgWidth, got.width, tc.want)
			}
			if cmd != nil {
				t.Errorf("WindowSizeMsg(%d): expected nil cmd", tc.msgWidth)
			}
		}
	})

	t.Run("tick increments frame while running", func(t *testing.T) {
		m := newModel(SpinnerConfig[string]{Title: "MATUS", RunningStatus: "Working…"})
		updated, cmd := m.Update(tickMsg(time.Now()))
		got := updated.(spinnerModel[string])
		if got.frame != 1 {
			t.Errorf("frame = %d, want 1", got.frame)
		}
		if cmd == nil {
			t.Error("expected next tick cmd while running")
		}
		view := got.View()
		if !strings.Contains(view, "Working…") {
			t.Errorf("View() missing running status: %q", view)
		}
		if !strings.Contains(view, "ctrl+c cancel") {
			t.Errorf("View() missing default running meta: %q", view)
		}
	})

	t.Run("running meta callback overrides default", func(t *testing.T) {
		m := newModel(SpinnerConfig[string]{
			Title:         "MATUS",
			RunningStatus: "Scanning…",
			RunningMeta:   func(time.Duration) string { return "custom-meta" },
		})
		if view := m.View(); !strings.Contains(view, "custom-meta") {
			t.Errorf("View() missing custom running meta: %q", view)
		}
	})

	t.Run("completion success uses DoneView and full bar", func(t *testing.T) {
		m := newModel(SpinnerConfig[string]{
			Title:         "MATUS",
			Subtitle:      "initial subtitle",
			RunningStatus: "Working…",
			DoneView: func(res string, err error, elapsed time.Duration) (string, string, string) {
				if err != nil {
					t.Errorf("unexpected err: %v", err)
				}
				return "done subtitle " + res, "ALL GOOD", "done-meta"
			},
		})
		updated, cmd := m.Update(spinnerDoneMsg[string]{result: "ok"})
		got := updated.(spinnerModel[string])
		if !got.done || got.err != nil || got.result != "ok" {
			t.Errorf("unexpected state: done=%v err=%v result=%q", got.done, got.err, got.result)
		}
		if cmd == nil {
			t.Error("expected quit cmd on completion")
		}
		if msg := cmd(); msg != tea.Quit() {
			t.Errorf("cmd() = %T, want tea.QuitMsg", msg)
		}

		view := got.View()
		for _, want := range []string{"done subtitle ok", "ALL GOOD", "done-meta"} {
			if !strings.Contains(view, want) {
				t.Errorf("View() missing %q", want)
			}
		}
		barWidth := CalcBarWidth(got.width)
		if !strings.Contains(view, strings.Repeat("━", barWidth)) {
			t.Errorf("View() missing full progress bar of width %d", barWidth)
		}
	})

	t.Run("completion success without DoneView uses default", func(t *testing.T) {
		m := newModel(SpinnerConfig[string]{Title: "MATUS", Subtitle: "sub"})
		updated, _ := m.Update(spinnerDoneMsg[string]{result: "ok"})
		view := updated.(spinnerModel[string]).View()
		if !strings.Contains(view, "✓ Done") {
			t.Errorf("View() missing default success status: %q", view)
		}
		if !strings.Contains(view, "completed in") {
			t.Errorf("View() missing default completed meta: %q", view)
		}
	})

	t.Run("completion error uses DoneView and keeps indeterminate bar", func(t *testing.T) {
		sentinel := errors.New("boom")
		m := newModel(SpinnerConfig[string]{
			Title:    "MATUS",
			Subtitle: "sub",
			DoneView: func(_ string, err error, _ time.Duration) (string, string, string) {
				if !errors.Is(err, sentinel) {
					t.Errorf("err = %v, want %v", err, sentinel)
				}
				return "", "BOOM", ""
			},
		})
		updated, cmd := m.Update(spinnerDoneMsg[string]{err: sentinel})
		got := updated.(spinnerModel[string])
		if !got.done || !errors.Is(got.err, sentinel) {
			t.Errorf("unexpected state: done=%v err=%v", got.done, got.err)
		}
		if cmd == nil || cmd() != tea.Quit() {
			t.Error("expected tea.Quit cmd on error completion")
		}

		view := got.View()
		if !strings.Contains(view, "BOOM") || !strings.Contains(view, "sub") || !strings.Contains(view, "completed in") {
			t.Errorf("View() missing expected error/fallback fields: %q", view)
		}
		barWidth := CalcBarWidth(got.width)
		if strings.Contains(view, strings.Repeat("━", barWidth)) {
			t.Errorf("View() should not render full progress bar on error")
		}
	})

	t.Run("completion error without DoneView uses default", func(t *testing.T) {
		m := newModel(SpinnerConfig[string]{Title: "MATUS"})
		updated, _ := m.Update(spinnerDoneMsg[string]{err: errors.New("fail")})
		view := updated.(spinnerModel[string]).View()
		if !strings.Contains(view, "✗ Failed") {
			t.Errorf("View() missing default error status: %q", view)
		}
	})

	t.Run("tick after done is a no-op", func(t *testing.T) {
		m := newModel(SpinnerConfig[string]{Title: "MATUS"})
		m.done = true
		m.frame = 4
		updated, cmd := m.Update(tickMsg(time.Now()))
		got := updated.(spinnerModel[string])
		if got.frame != 4 {
			t.Errorf("frame = %d, want 4", got.frame)
		}
		if cmd != nil {
			t.Error("expected nil cmd after done")
		}
	})

	t.Run("ctrl+c cancels and stops ticking", func(t *testing.T) {
		m := newModel(SpinnerConfig[string]{Title: "MATUS"})
		updated, cmd := m.Update(tea.KeyMsg{Type: tea.KeyCtrlC})
		got := updated.(spinnerModel[string])
		if !got.cancelled {
			t.Error("expected cancelled = true")
		}
		if cmd == nil || cmd() != tea.Quit() {
			t.Error("expected tea.Quit cmd on ctrl+c")
		}
		updatedAfter, tickCmd := got.Update(tickMsg(time.Now()))
		if updatedAfter.(spinnerModel[string]).frame != got.frame || tickCmd != nil {
			t.Error("expected tick after cancel to be a no-op")
		}
	})
}

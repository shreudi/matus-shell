package tui

import (
	"os"
	"strings"
	"time"

	"github.com/charmbracelet/lipgloss"
)

// Standard ANSI 16-color palette only (0..15) so user terminal themes are
// always respected without emitting 256-color or truecolor escape codes.
const (
	ColorRed         = lipgloss.ANSIColor(1)
	ColorGreen       = lipgloss.ANSIColor(2)
	ColorYellow      = lipgloss.ANSIColor(3)
	ColorBlue        = lipgloss.ANSIColor(4)
	ColorMagenta     = lipgloss.ANSIColor(5)
	ColorCyan        = lipgloss.ANSIColor(6)
	ColorWhite       = lipgloss.ANSIColor(7)
	ColorBrightBlack = lipgloss.ANSIColor(8)
	ColorBrightCyan  = lipgloss.ANSIColor(14)
	ColorBrightWhite = lipgloss.ANSIColor(15)
)

const (
	DefaultWidth = 76
	MaxWidth     = 92
	MinWidth     = 52
	ProgressTick = 80 * time.Millisecond
)

var (
	LogoLines = []string{
		" ▄████▄      ▄███▄   ",
		"████████▄   ████████▄",
		"██████████▄ ▀████████",
		"████████████▄ ███████",
		"█████████████ ███████",
		"███████▀████▀ ███████",
		"███████       ██████▀",
		" ▀███▀        ▀██▀   ",
	}

	SpinnerFrames = []string{"⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"}

	StyleLogo       = lipgloss.NewStyle().Foreground(ColorCyan).Bold(true)
	StyleBrand      = lipgloss.NewStyle().Bold(true).Foreground(ColorBrightWhite)
	StyleSubtitle   = lipgloss.NewStyle().Foreground(ColorBrightBlack)
	StyleAccent     = lipgloss.NewStyle().Foreground(ColorCyan).Bold(true)
	StyleCategory   = lipgloss.NewStyle().Bold(true).Foreground(ColorBlue)
	StyleRule       = lipgloss.NewStyle().Foreground(ColorBrightBlack)
	StyleCursor     = lipgloss.NewStyle().Foreground(ColorMagenta).Bold(true)
	StyleActiveRow  = lipgloss.NewStyle().Bold(true).Foreground(ColorBrightWhite)
	StyleChecked    = lipgloss.NewStyle().Foreground(ColorGreen).Bold(true)
	StyleUnchecked  = lipgloss.NewStyle().Foreground(ColorBrightBlack)
	StyleMuted      = lipgloss.NewStyle().Foreground(ColorBrightBlack)
	StyleText       = lipgloss.NewStyle().Foreground(ColorWhite)
	StyleWarn       = lipgloss.NewStyle().Foreground(ColorYellow)
	StyleError      = lipgloss.NewStyle().Foreground(ColorRed).Bold(true)
	StyleChanged    = lipgloss.NewStyle().Foreground(ColorYellow).Bold(true)
	StyleOKBadge    = lipgloss.NewStyle().Foreground(ColorGreen).Bold(true)
	StyleWarnBadge  = lipgloss.NewStyle().Foreground(ColorYellow).Bold(true)
	StyleInfoBadge  = lipgloss.NewStyle().Foreground(ColorCyan)
	StyleMutedBadge = lipgloss.NewStyle().Foreground(ColorBrightBlack)
	StyleProgFilled = lipgloss.NewStyle().Foreground(ColorCyan).Bold(true)
	StyleProgEmpty  = lipgloss.NewStyle().Foreground(ColorBrightBlack)
	StyleProgIndet  = lipgloss.NewStyle().Foreground(ColorMagenta).Bold(true)
	StyleKey        = lipgloss.NewStyle().Foreground(ColorBrightWhite).Bold(true)
	StyleKeySep     = lipgloss.NewStyle().Foreground(ColorBrightBlack)
	StyleCard       = lipgloss.NewStyle().Border(lipgloss.RoundedBorder()).BorderForeground(ColorBrightBlack).Padding(1, 2)
	StyleHeaderCard = lipgloss.NewStyle().Border(lipgloss.RoundedBorder()).BorderForeground(ColorCyan).Padding(0, 2)
	StyleDetailCard = lipgloss.NewStyle().Border(lipgloss.RoundedBorder()).BorderForeground(ColorBrightBlack).Padding(0, 2)
)

// ClampWidth bounds a terminal width to [MinWidth, MaxWidth], returning
// DefaultWidth when w <= 0.
func ClampWidth(w int) int {
	if w <= 0 {
		return DefaultWidth
	}
	if w > MaxWidth {
		return MaxWidth
	}
	if w < MinWidth {
		return MinWidth
	}
	return w
}

// CalcBarWidth computes a progress bar width sized for a card of width cells.
func CalcBarWidth(width int) int {
	barWidth := width - 34
	if barWidth < 18 {
		return 18
	}
	if barWidth > 36 {
		return 36
	}
	return barWidth
}

// ProgressBar renders a determinate horizontal progress bar for fraction in [0, 1].
func ProgressBar(width int, fraction float64) string {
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
	return StyleProgFilled.Render(strings.Repeat("━", filled)) + StyleProgEmpty.Render(strings.Repeat("─", empty))
}

// IndeterminateBar renders a bouncing indeterminate progress bar for the given frame.
func IndeterminateBar(width, frame int) string {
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
	pos := ((frame % cycle) + cycle) % cycle
	if pos > span {
		pos = cycle - pos
	}
	left := strings.Repeat("─", pos)
	mid := strings.Repeat("━", seg)
	right := strings.Repeat("─", width-pos-seg)
	return StyleProgEmpty.Render(left) + StyleProgIndet.Render(mid) + StyleProgEmpty.Render(right)
}

// LogoBanner renders the Matus ASCII logo beside a title, subtitle, and optional extra lines.
func LogoBanner(title, subtitle string, extraLines ...string) string {
	logo := StyleLogo.Render(strings.Join(LogoLines, "\n"))
	rightLines := []string{
		StyleBrand.Render(title),
		StyleSubtitle.Render(subtitle),
	}
	if len(extraLines) > 0 {
		rightLines = append(rightLines, "")
		rightLines = append(rightLines, extraLines...)
	}
	right := lipgloss.NewStyle().MarginLeft(3).AlignVertical(lipgloss.Center).Render(strings.Join(rightLines, "\n"))
	return lipgloss.JoinHorizontal(lipgloss.Center, logo, right)
}

// CompactHeader renders a bordered header card with title, optional subtitle, and right pill.
func CompactHeader(title, subtitle, rightPill string, innerWidth int) string {
	titleLine := StyleBrand.Render("◆ " + title)
	left := titleLine
	if subtitle != "" {
		left += "\n" + StyleSubtitle.Render(subtitle)
	}
	if rightPill == "" {
		return StyleHeaderCard.Width(innerWidth).Render(left)
	}
	gap := innerWidth - lipgloss.Width(titleLine) - lipgloss.Width(rightPill) - 4
	if gap < 1 {
		return StyleHeaderCard.Width(innerWidth).Render(left + "\n" + rightPill)
	}
	topLine := titleLine + strings.Repeat(" ", gap) + rightPill
	if subtitle != "" {
		topLine += "\n" + StyleSubtitle.Render(subtitle)
	}
	return StyleHeaderCard.Width(innerWidth).Render(topLine)
}

// KeyHints formats keybinding legend pairs separated by a muted dot.
func KeyHints(pairs [][2]string) string {
	parts := make([]string, 0, len(pairs))
	for _, p := range pairs {
		parts = append(parts, StyleKey.Render(p[0])+" "+StyleMuted.Render(p[1]))
	}
	return strings.Join(parts, StyleKeySep.Render("  ·  "))
}

// SectionRule renders a labeled horizontal divider extending to width columns.
func SectionRule(label string, width int) string {
	prefix := "── " + label + " "
	rem := width - lipgloss.Width(prefix)
	if rem < 2 {
		rem = 2
	}
	return StyleCategory.Render("── "+label+" ") + StyleRule.Render(strings.Repeat("─", rem))
}

// TruncateText truncates s to at most max runes, appending an ellipsis when trimmed.
func TruncateText(s string, max int) string {
	if max <= 3 {
		return s
	}
	r := []rune(s)
	if len(r) <= max {
		return s
	}
	return string(r[:max-1]) + "…"
}

// IsTTY reports whether f refers to a character device terminal.
func IsTTY(f *os.File) bool {
	if f == nil {
		return false
	}
	fi, err := f.Stat()
	if err != nil {
		return false
	}
	return (fi.Mode() & os.ModeCharDevice) != 0
}

// ShouldUseColor reports whether ANSI color escape codes should be written to f.
func ShouldUseColor(f *os.File) bool {
	if os.Getenv("NO_COLOR") != "" || os.Getenv("TERM") == "dumb" {
		return false
	}
	return IsTTY(f)
}

// Paint wraps s with the ANSI escape sequence code when stdout supports color.
func Paint(code, s string) string {
	return PaintStream(os.Stdout, code, s)
}

// PaintErr wraps s with the ANSI escape sequence code when stderr supports color.
func PaintErr(code, s string) string {
	return PaintStream(os.Stderr, code, s)
}

// PaintStream wraps s with the ANSI escape sequence code when f supports color.
func PaintStream(f *os.File, code, s string) string {
	if !ShouldUseColor(f) {
		return s
	}
	return code + s + "\033[0m"
}

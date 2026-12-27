package monitors

import (
	"fmt"
	"math"
	"regexp"
	"sort"
	"strconv"
	"strings"
)

var modePattern = regexp.MustCompile(`^(\d+)x(\d+)@([\d.]+)Hz$`)
var positionPattern = regexp.MustCompile(`^(-?\d+)x(-?\d+)$`)

// Mode represents a single resolution/refresh-rate mode offered by a monitor.
type Mode struct {
	Text string  `json:"text"`
	W    int     `json:"w"`
	H    int     `json:"h"`
	Hz   float64 `json:"hz"`
}

// MonitorInfo is the normalized monitor payload pushed to QML.
type MonitorInfo struct {
	Name          string  `json:"name"`
	Description   string  `json:"description"`
	Make          string  `json:"make"`
	Title         string  `json:"title"`
	Serial        string  `json:"serial"`
	W             int     `json:"w"`
	H             int     `json:"h"`
	Hz            float64 `json:"hz"`
	X             int     `json:"x"`
	Y             int     `json:"y"`
	Scale         float64 `json:"scale"`
	Transform     int     `json:"transform"`
	On            bool    `json:"on"`
	Mirror        string  `json:"mirror"`
	Deep          bool    `json:"deep"`
	Preset        string  `json:"preset"`
	Vrr           int     `json:"vrr"`
	SdrBrightness float64 `json:"sdrBrightness"`
	SdrSaturation float64 `json:"sdrSaturation"`
	Inches        int     `json:"inches"`
	CanSync       bool    `json:"canSync"`
	CanHdr        bool    `json:"canHdr"`
	CanWide       bool    `json:"canWide"`
	Focused       bool    `json:"focused"`
	HasOverride   bool    `json:"hasOverride"`
	Modes         []Mode  `json:"modes"`
}

// MonitorSpec is a mutable/serializable monitor override keyed by connector name.
type MonitorSpec struct {
	Output        string   `json:"output,omitempty"`
	Mode          string   `json:"mode,omitempty"`
	Position      string   `json:"position,omitempty"`
	Scale         *float64 `json:"scale,omitempty"`
	Transform     *int     `json:"transform,omitempty"`
	Disabled      *bool    `json:"disabled,omitempty"`
	Mirror        *string  `json:"mirror,omitempty"`
	Vrr           *int     `json:"vrr,omitempty"`
	Bitdepth      *int     `json:"bitdepth,omitempty"`
	CM            string   `json:"cm,omitempty"`
	SdrBrightness *float64 `json:"sdrBrightness,omitempty"`
	SdrSaturation *float64 `json:"sdrSaturation,omitempty"`
}

// StatePayload is emitted on the "monitors" IPC channel.
type StatePayload struct {
	Supported bool          `json:"supported"`
	Monitors  []MonitorInfo `json:"monitors"`
}

// ConfirmPayload is emitted on the "monitors_confirm" IPC channel.
type ConfirmPayload struct {
	Active      bool `json:"active"`
	SecondsLeft int  `json:"secondsLeft"`
}

type hyprMonitorJSON struct {
	Name                  string              `json:"name"`
	Description           string              `json:"description"`
	Make                  string              `json:"make"`
	Model                 string              `json:"model"`
	Serial                string              `json:"serial"`
	Width                 int                 `json:"width"`
	Height                int                 `json:"height"`
	PhysicalWidth         int                 `json:"physicalWidth"`
	PhysicalHeight        int                 `json:"physicalHeight"`
	RefreshRate           float64             `json:"refreshRate"`
	X                     int                 `json:"x"`
	Y                     int                 `json:"y"`
	Scale                 float64             `json:"scale"`
	Transform             int                 `json:"transform"`
	Focused               bool                `json:"focused"`
	Vrr                   bool                `json:"vrr"`
	Disabled              bool                `json:"disabled"`
	CurrentFormat         string              `json:"currentFormat"`
	MirrorOf              string              `json:"mirrorOf"`
	ColorManagementPreset string              `json:"colorManagementPreset"`
	SdrBrightness         float64             `json:"sdrBrightness"`
	SdrSaturation         float64             `json:"sdrSaturation"`
	AvailableModes        []string            `json:"availableModes"`
	HardwareDetails       hyprHardwareDetails `json:"hardwareDetails"`
}

type hyprHardwareDetails struct {
	HDR        bool `json:"hdr"`
	BT2020     bool `json:"bt2020"`
	VrrCapable bool `json:"vrrCapable"`
}

func (raw hyprMonitorJSON) toMonitorInfo(override *MonitorSpec) MonitorInfo {
	modes := make([]Mode, 0, len(raw.AvailableModes))
	seen := make(map[string]struct{}, len(raw.AvailableModes))
	for _, text := range raw.AvailableModes {
		m := modePattern.FindStringSubmatch(text)
		if m == nil {
			continue
		}
		if _, dup := seen[text]; dup {
			continue
		}
		seen[text] = struct{}{}
		w, _ := strconv.Atoi(m[1])
		h, _ := strconv.Atoi(m[2])
		hz, _ := strconv.ParseFloat(m[3], 64)
		modes = append(modes, Mode{Text: text, W: w, H: h, Hz: hz})
	}
	if len(modes) == 0 && raw.Width > 0 && raw.Height > 0 {
		modes = append(modes, Mode{
			Text: fmt.Sprintf("%dx%d@%.2fHz", raw.Width, raw.Height, raw.RefreshRate),
			W:    raw.Width,
			H:    raw.Height,
			Hz:   raw.RefreshRate,
		})
	}
	sort.Slice(modes, func(i, j int) bool {
		ai := modes[i].W * modes[i].H
		aj := modes[j].W * modes[j].H
		if ai != aj {
			return ai > aj
		}
		if modes[i].W != modes[j].W {
			return modes[i].W > modes[j].W
		}
		return modes[i].Hz > modes[j].Hz
	})

	inches := 0
	if diag := math.Hypot(float64(raw.PhysicalWidth), float64(raw.PhysicalHeight)) / 25.4; diag > 3 {
		inches = int(math.Round(diag))
	}

	title := raw.Model
	if title == "" {
		title = raw.Name
	}

	mirror := ""
	if raw.MirrorOf != "" && raw.MirrorOf != "none" {
		mirror = raw.MirrorOf
	}

	preset := raw.ColorManagementPreset
	if preset == "" {
		preset = "srgb"
	}

	vrr := 0
	if raw.Vrr {
		vrr = 1
	}
	if override != nil && override.Vrr != nil {
		vrr = *override.Vrr
	}

	sdrBrightness := raw.SdrBrightness
	if sdrBrightness <= 0 {
		sdrBrightness = 1
	}
	sdrSaturation := raw.SdrSaturation
	if sdrSaturation <= 0 {
		sdrSaturation = 1
	}

	scale := raw.Scale
	if scale <= 0 {
		scale = 1
	}

	deep := strings.Contains(raw.CurrentFormat, "2101010") || strings.Contains(raw.CurrentFormat, "16161616")

	return MonitorInfo{
		Name:          raw.Name,
		Description:   raw.Description,
		Make:          raw.Make,
		Title:         title,
		Serial:        raw.Serial,
		W:             raw.Width,
		H:             raw.Height,
		Hz:            raw.RefreshRate,
		X:             raw.X,
		Y:             raw.Y,
		Scale:         scale,
		Transform:     raw.Transform,
		On:            !raw.Disabled,
		Mirror:        mirror,
		Deep:          deep,
		Preset:        preset,
		Vrr:           vrr,
		SdrBrightness: sdrBrightness,
		SdrSaturation: sdrSaturation,
		Inches:        inches,
		CanSync:       raw.HardwareDetails.VrrCapable,
		CanHdr:        raw.HardwareDetails.HDR,
		CanWide:       raw.HardwareDetails.BT2020,
		Focused:       raw.Focused,
		HasOverride:   override != nil,
		Modes:         modes,
	}
}

func specFromInfo(m MonitorInfo) MonitorSpec {
	scale := round6(m.Scale)
	transform := m.Transform
	disabled := !m.On
	mirror := m.Mirror
	vrr := m.Vrr
	bitdepth := 8
	if m.Deep {
		bitdepth = 10
	}
	sdrBrightness := round2(m.SdrBrightness)
	sdrSaturation := round2(m.SdrSaturation)
	if sdrBrightness <= 0 {
		sdrBrightness = 1
	}
	if sdrSaturation <= 0 {
		sdrSaturation = 1
	}
	cm := m.Preset
	if cm == "" {
		cm = "srgb"
	}
	return MonitorSpec{
		Output:        m.Name,
		Mode:          fmt.Sprintf("%dx%d@%.2f", m.W, m.H, m.Hz),
		Position:      fmt.Sprintf("%dx%d", m.X, m.Y),
		Scale:         &scale,
		Transform:     &transform,
		Disabled:      &disabled,
		Mirror:        &mirror,
		Vrr:           &vrr,
		Bitdepth:      &bitdepth,
		CM:            cm,
		SdrBrightness: &sdrBrightness,
		SdrSaturation: &sdrSaturation,
	}
}

func cloneSpec(s MonitorSpec) MonitorSpec {
	out := MonitorSpec{
		Output:   s.Output,
		Mode:     s.Mode,
		Position: s.Position,
		CM:       s.CM,
	}
	if s.Scale != nil {
		v := *s.Scale
		out.Scale = &v
	}
	if s.Transform != nil {
		v := *s.Transform
		out.Transform = &v
	}
	if s.Disabled != nil {
		v := *s.Disabled
		out.Disabled = &v
	}
	if s.Mirror != nil {
		v := *s.Mirror
		out.Mirror = &v
	}
	if s.Vrr != nil {
		v := *s.Vrr
		out.Vrr = &v
	}
	if s.Bitdepth != nil {
		v := *s.Bitdepth
		out.Bitdepth = &v
	}
	if s.SdrBrightness != nil {
		v := *s.SdrBrightness
		out.SdrBrightness = &v
	}
	if s.SdrSaturation != nil {
		v := *s.SdrSaturation
		out.SdrSaturation = &v
	}
	return out
}

func cloneSpecs(src map[string]MonitorSpec) map[string]MonitorSpec {
	out := make(map[string]MonitorSpec, len(src))
	for k, v := range src {
		out[k] = cloneSpec(v)
	}
	return out
}

func parsePosition(pos string) (int, int, bool) {
	m := positionPattern.FindStringSubmatch(strings.TrimSpace(pos))
	if m == nil {
		return 0, 0, false
	}
	x, errX := strconv.Atoi(m[1])
	y, errY := strconv.Atoi(m[2])
	if errX != nil || errY != nil {
		return 0, 0, false
	}
	return x, y, true
}

func isActiveNonMirrored(s MonitorSpec) bool {
	if s.Disabled != nil && *s.Disabled {
		return false
	}
	if s.Mirror != nil && *s.Mirror != "" {
		return false
	}
	return true
}

// NormalizeOrigin shifts active non-mirrored monitor positions so the top-left
// corner of the combined desktop bounds sits at (0, 0).
func NormalizeOrigin(specs map[string]MonitorSpec) map[string]MonitorSpec {
	out := cloneSpecs(specs)
	minX, minY := 0, 0
	found := false

	for _, s := range out {
		if !isActiveNonMirrored(s) {
			continue
		}
		x, y, ok := parsePosition(s.Position)
		if !ok {
			continue
		}
		if !found {
			minX, minY = x, y
			found = true
			continue
		}
		if x < minX {
			minX = x
		}
		if y < minY {
			minY = y
		}
	}

	if !found || (minX == 0 && minY == 0) {
		return out
	}

	for name, s := range out {
		if !isActiveNonMirrored(s) {
			continue
		}
		x, y, ok := parsePosition(s.Position)
		if !ok {
			continue
		}
		s.Position = fmt.Sprintf("%dx%d", x-minX, y-minY)
		out[name] = s
	}
	return out
}

func round6(v float64) float64 {
	return math.Round(v*1e6) / 1e6
}

func round2(v float64) float64 {
	return math.Round(v*100) / 100
}

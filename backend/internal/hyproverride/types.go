package hyproverride

import "math"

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

// TouchpadSpec holds Hyprland input.touchpad override fields.
type TouchpadSpec struct {
	TapToClick         *bool    `json:"tapToClick,omitempty"`
	NaturalScroll      *bool    `json:"naturalScroll,omitempty"`
	DisableWhileTyping *bool    `json:"disableWhileTyping,omitempty"`
	ScrollFactor       *float64 `json:"scrollFactor,omitempty"`
}

// InputSpec holds Hyprland input override fields.
type InputSpec struct {
	Sensitivity      *float64      `json:"sensitivity,omitempty"`
	AccelProfile     *string       `json:"accelProfile,omitempty"`
	NaturalScroll    *bool         `json:"naturalScroll,omitempty"`
	LeftHanded       *bool         `json:"leftHanded,omitempty"`
	KbLayout         *string       `json:"kbLayout,omitempty"`
	KbOptions        *string       `json:"kbOptions,omitempty"`
	RepeatDelay      *int          `json:"repeatDelay,omitempty"`
	RepeatRate       *int          `json:"repeatRate,omitempty"`
	NumlockByDefault *bool         `json:"numlockByDefault,omitempty"`
	Touchpad         *TouchpadSpec `json:"touchpad,omitempty"`
}

// CursorSpec holds Hyprland cursor override fields.
// Theme and Size are exposed on M.cursor for dotfiles env/execs;
// InactiveTimeout is also applied via hl.config({ cursor = ... }).
type CursorSpec struct {
	Theme           *string `json:"theme,omitempty"`
	Size            *int    `json:"size,omitempty"`
	InactiveTimeout *int    `json:"inactiveTimeout,omitempty"`
}

// Config represents all sections managed inside shell-override.lua.
type Config struct {
	Monitors map[string]MonitorSpec
	Input    InputSpec
	Cursor   CursorSpec
}

// IsEmpty reports whether no touchpad fields are set.
func (t *TouchpadSpec) IsEmpty() bool {
	if t == nil {
		return true
	}
	return t.TapToClick == nil &&
		t.NaturalScroll == nil &&
		t.DisableWhileTyping == nil &&
		t.ScrollFactor == nil
}

// IsEmpty reports whether no input fields (including touchpad) are set.
func (in InputSpec) IsEmpty() bool {
	return in.Sensitivity == nil &&
		in.AccelProfile == nil &&
		in.NaturalScroll == nil &&
		in.LeftHanded == nil &&
		in.KbLayout == nil &&
		in.KbOptions == nil &&
		in.RepeatDelay == nil &&
		in.RepeatRate == nil &&
		in.NumlockByDefault == nil &&
		in.Touchpad.IsEmpty()
}

// IsEmpty reports whether no cursor fields are set.
func (c CursorSpec) IsEmpty() bool {
	return c.Theme == nil &&
		c.Size == nil &&
		c.InactiveTimeout == nil
}

// HasInputOrCursorOverrides reports whether either input or cursor overrides exist.
func (c Config) HasInputOrCursorOverrides() bool {
	return !c.Input.IsEmpty() || !c.Cursor.IsEmpty()
}

// CloneMonitorSpec returns a deep copy of a MonitorSpec.
func CloneMonitorSpec(s MonitorSpec) MonitorSpec {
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

// CloneMonitors returns a deep copy of a monitor override map.
func CloneMonitors(src map[string]MonitorSpec) map[string]MonitorSpec {
	out := make(map[string]MonitorSpec, len(src))
	for k, v := range src {
		out[k] = CloneMonitorSpec(v)
	}
	return out
}

// CloneTouchpadSpec returns a deep copy of a TouchpadSpec pointer.
func CloneTouchpadSpec(t *TouchpadSpec) *TouchpadSpec {
	if t == nil {
		return nil
	}
	out := &TouchpadSpec{}
	if t.TapToClick != nil {
		v := *t.TapToClick
		out.TapToClick = &v
	}
	if t.NaturalScroll != nil {
		v := *t.NaturalScroll
		out.NaturalScroll = &v
	}
	if t.DisableWhileTyping != nil {
		v := *t.DisableWhileTyping
		out.DisableWhileTyping = &v
	}
	if t.ScrollFactor != nil {
		v := *t.ScrollFactor
		out.ScrollFactor = &v
	}
	return out
}

// CloneInputSpec returns a deep copy of an InputSpec.
func CloneInputSpec(in InputSpec) InputSpec {
	out := InputSpec{
		Touchpad: CloneTouchpadSpec(in.Touchpad),
	}
	if in.Sensitivity != nil {
		v := *in.Sensitivity
		out.Sensitivity = &v
	}
	if in.AccelProfile != nil {
		v := *in.AccelProfile
		out.AccelProfile = &v
	}
	if in.NaturalScroll != nil {
		v := *in.NaturalScroll
		out.NaturalScroll = &v
	}
	if in.LeftHanded != nil {
		v := *in.LeftHanded
		out.LeftHanded = &v
	}
	if in.KbLayout != nil {
		v := *in.KbLayout
		out.KbLayout = &v
	}
	if in.KbOptions != nil {
		v := *in.KbOptions
		out.KbOptions = &v
	}
	if in.RepeatDelay != nil {
		v := *in.RepeatDelay
		out.RepeatDelay = &v
	}
	if in.RepeatRate != nil {
		v := *in.RepeatRate
		out.RepeatRate = &v
	}
	if in.NumlockByDefault != nil {
		v := *in.NumlockByDefault
		out.NumlockByDefault = &v
	}
	return out
}

// CloneCursorSpec returns a deep copy of a CursorSpec.
func CloneCursorSpec(c CursorSpec) CursorSpec {
	out := CursorSpec{}
	if c.Theme != nil {
		v := *c.Theme
		out.Theme = &v
	}
	if c.Size != nil {
		v := *c.Size
		out.Size = &v
	}
	if c.InactiveTimeout != nil {
		v := *c.InactiveTimeout
		out.InactiveTimeout = &v
	}
	return out
}

// Clone returns a deep copy of Config.
func (c Config) Clone() Config {
	return Config{
		Monitors: CloneMonitors(c.Monitors),
		Input:    CloneInputSpec(c.Input),
		Cursor:   CloneCursorSpec(c.Cursor),
	}
}

func round6(v float64) float64 {
	return math.Round(v*1e6) / 1e6
}

func round2(v float64) float64 {
	return math.Round(v*100) / 100
}

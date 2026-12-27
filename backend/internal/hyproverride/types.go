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

// DwindleSpec holds Hyprland dwindle layout override fields.
type DwindleSpec struct {
	PreserveSplit *bool `json:"preserveSplit,omitempty"`
	SmartSplit    *bool `json:"smartSplit,omitempty"`
	SmartResizing *bool `json:"smartResizing,omitempty"`
}

// MasterSpec holds Hyprland master layout override fields.
type MasterSpec struct {
	Mfact       *float64 `json:"mfact,omitempty"`
	Orientation *string  `json:"orientation,omitempty"`
	NewStatus   *string  `json:"newStatus,omitempty"`
}

// ScrollingSpec holds Hyprland scrolling layout override fields.
type ScrollingSpec struct {
	ColumnWidth           *float64 `json:"columnWidth,omitempty"`
	FullscreenOnOneColumn *bool    `json:"fullscreenOnOneColumn,omitempty"`
	FocusFitMethod        *int     `json:"focusFitMethod,omitempty"`
	FollowFocus           *bool    `json:"followFocus,omitempty"`
	FollowMinVisible      *float64 `json:"followMinVisible,omitempty"`
	ExplicitColumnWidths  *string  `json:"explicitColumnWidths,omitempty"`
	Direction             *string  `json:"direction,omitempty"`
}

// BlurSpec holds Hyprland decoration.blur override fields.
type BlurSpec struct {
	Enabled          *bool    `json:"enabled,omitempty"`
	Size             *int     `json:"size,omitempty"`
	Passes           *int     `json:"passes,omitempty"`
	Xray             *bool    `json:"xray,omitempty"`
	Special          *bool    `json:"special,omitempty"`
	Popups           *bool    `json:"popups,omitempty"`
	InputMethods     *bool    `json:"inputMethods,omitempty"`
	Noise            *float64 `json:"noise,omitempty"`
	Brightness       *float64 `json:"brightness,omitempty"`
	Contrast         *float64 `json:"contrast,omitempty"`
	Vibrancy         *float64 `json:"vibrancy,omitempty"`
	VibrancyDarkness *float64 `json:"vibrancyDarkness,omitempty"`
}

// ShadowSpec holds Hyprland decoration.shadow override fields.
type ShadowSpec struct {
	Enabled     *bool   `json:"enabled,omitempty"`
	Range       *int    `json:"range,omitempty"`
	RenderPower *int    `json:"renderPower,omitempty"`
	Offset      *string `json:"offset,omitempty"`
}

// MotionBlurSpec holds Hyprland decoration.motion_blur override fields.
type MotionBlurSpec struct {
	Enabled *bool `json:"enabled,omitempty"`
	Samples *int  `json:"samples,omitempty"`
}

// WobbleSpec holds Hyprland decoration.wobble override fields.
type WobbleSpec struct {
	Enabled         *bool    `json:"enabled,omitempty"`
	Mesh            *int     `json:"mesh,omitempty"`
	Stiffness       *float64 `json:"stiffness,omitempty"`
	Damping         *float64 `json:"damping,omitempty"`
	Mass            *float64 `json:"mass,omitempty"`
	Intensity       *float64 `json:"intensity,omitempty"`
	ValueEpsilon    *float64 `json:"valueEpsilon,omitempty"`
	VelocityEpsilon *float64 `json:"velocityEpsilon,omitempty"`
}

// WindowsSpec holds Hyprland windows appearance and layout override fields.
type WindowsSpec struct {
	AnimationsEnabled   *bool           `json:"animationsEnabled,omitempty"`
	AnimationProfile    *string         `json:"animationProfile,omitempty"`
	AnimationSpeed      *int            `json:"animationSpeed,omitempty"`
	WorkspaceStyle      *string         `json:"workspaceStyle,omitempty"`
	TilingLayout        *string         `json:"tilingLayout,omitempty"`
	GapsIn              *int            `json:"gapsIn,omitempty"`
	GapsOut             *int            `json:"gapsOut,omitempty"`
	GapsWorkspaces      *int            `json:"gapsWorkspaces,omitempty"`
	SingleWindowGapsOut *int            `json:"singleWindowGapsOut,omitempty"`
	Rounding            *int            `json:"rounding,omitempty"`
	RoundingPower       *float64        `json:"roundingPower,omitempty"`
	BorderSize          *int            `json:"borderSize,omitempty"`
	OpacitySingleMode   *bool           `json:"opacitySingleMode,omitempty"`
	SingleWindowOpacity *float64        `json:"singleWindowOpacity,omitempty"`
	ActiveOpacity       *float64        `json:"activeOpacity,omitempty"`
	InactiveOpacity     *float64        `json:"inactiveOpacity,omitempty"`
	Dwindle             *DwindleSpec    `json:"dwindle,omitempty"`
	Master              *MasterSpec     `json:"master,omitempty"`
	Scrolling           *ScrollingSpec  `json:"scrolling,omitempty"`
	Blur                *BlurSpec       `json:"blur,omitempty"`
	Shadow              *ShadowSpec     `json:"shadow,omitempty"`
	MotionBlur          *MotionBlurSpec `json:"motionBlur,omitempty"`
	Wobble              *WobbleSpec     `json:"wobble,omitempty"`
}

// Config represents all sections managed inside shell-override.lua.
type Config struct {
	Monitors map[string]MonitorSpec
	Input    InputSpec
	Cursor   CursorSpec
	Windows  WindowsSpec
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

// IsEmpty reports whether no dwindle fields are set.
func (d *DwindleSpec) IsEmpty() bool {
	if d == nil {
		return true
	}
	return d.PreserveSplit == nil &&
		d.SmartSplit == nil &&
		d.SmartResizing == nil
}

// IsEmpty reports whether no master fields are set.
func (m *MasterSpec) IsEmpty() bool {
	if m == nil {
		return true
	}
	return m.Mfact == nil &&
		m.Orientation == nil &&
		m.NewStatus == nil
}

// IsEmpty reports whether no scrolling fields are set.
func (s *ScrollingSpec) IsEmpty() bool {
	if s == nil {
		return true
	}
	return s.ColumnWidth == nil &&
		s.FullscreenOnOneColumn == nil &&
		s.FocusFitMethod == nil &&
		s.FollowFocus == nil &&
		s.FollowMinVisible == nil &&
		s.ExplicitColumnWidths == nil &&
		s.Direction == nil
}

// IsEmpty reports whether no blur fields are set.
func (b *BlurSpec) IsEmpty() bool {
	if b == nil {
		return true
	}
	return b.Enabled == nil &&
		b.Size == nil &&
		b.Passes == nil &&
		b.Xray == nil &&
		b.Special == nil &&
		b.Popups == nil &&
		b.InputMethods == nil &&
		b.Noise == nil &&
		b.Brightness == nil &&
		b.Contrast == nil &&
		b.Vibrancy == nil &&
		b.VibrancyDarkness == nil
}

// IsEmpty reports whether no shadow fields are set.
func (s *ShadowSpec) IsEmpty() bool {
	if s == nil {
		return true
	}
	return s.Enabled == nil &&
		s.Range == nil &&
		s.RenderPower == nil &&
		s.Offset == nil
}

// IsEmpty reports whether no motion_blur fields are set.
func (m *MotionBlurSpec) IsEmpty() bool {
	if m == nil {
		return true
	}
	return m.Enabled == nil &&
		m.Samples == nil
}

// IsEmpty reports whether no wobble fields are set.
func (w *WobbleSpec) IsEmpty() bool {
	if w == nil {
		return true
	}
	return w.Enabled == nil &&
		w.Mesh == nil &&
		w.Stiffness == nil &&
		w.Damping == nil &&
		w.Mass == nil &&
		w.Intensity == nil &&
		w.ValueEpsilon == nil &&
		w.VelocityEpsilon == nil
}

// IsEmpty reports whether no windows fields (including nested tables) are set.
func (w WindowsSpec) IsEmpty() bool {
	return w.AnimationsEnabled == nil &&
		w.AnimationProfile == nil &&
		w.AnimationSpeed == nil &&
		w.WorkspaceStyle == nil &&
		w.TilingLayout == nil &&
		w.GapsIn == nil &&
		w.GapsOut == nil &&
		w.GapsWorkspaces == nil &&
		w.SingleWindowGapsOut == nil &&
		w.Rounding == nil &&
		w.RoundingPower == nil &&
		w.BorderSize == nil &&
		w.OpacitySingleMode == nil &&
		w.SingleWindowOpacity == nil &&
		w.ActiveOpacity == nil &&
		w.InactiveOpacity == nil &&
		w.Dwindle.IsEmpty() &&
		w.Master.IsEmpty() &&
		w.Scrolling.IsEmpty() &&
		w.Blur.IsEmpty() &&
		w.Shadow.IsEmpty() &&
		w.MotionBlur.IsEmpty() &&
		w.Wobble.IsEmpty()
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

// CloneDwindleSpec returns a deep copy of a DwindleSpec pointer.
func CloneDwindleSpec(d *DwindleSpec) *DwindleSpec {
	if d == nil {
		return nil
	}
	return &DwindleSpec{
		PreserveSplit: cloneBoolPtr(d.PreserveSplit),
		SmartSplit:    cloneBoolPtr(d.SmartSplit),
		SmartResizing: cloneBoolPtr(d.SmartResizing),
	}
}

// CloneMasterSpec returns a deep copy of a MasterSpec pointer.
func CloneMasterSpec(m *MasterSpec) *MasterSpec {
	if m == nil {
		return nil
	}
	return &MasterSpec{
		Mfact:       cloneFloat64Ptr(m.Mfact),
		Orientation: cloneStringPtr(m.Orientation),
		NewStatus:   cloneStringPtr(m.NewStatus),
	}
}

// CloneScrollingSpec returns a deep copy of a ScrollingSpec pointer.
func CloneScrollingSpec(s *ScrollingSpec) *ScrollingSpec {
	if s == nil {
		return nil
	}
	return &ScrollingSpec{
		ColumnWidth:           cloneFloat64Ptr(s.ColumnWidth),
		FullscreenOnOneColumn: cloneBoolPtr(s.FullscreenOnOneColumn),
		FocusFitMethod:        cloneIntPtr(s.FocusFitMethod),
		FollowFocus:           cloneBoolPtr(s.FollowFocus),
		FollowMinVisible:      cloneFloat64Ptr(s.FollowMinVisible),
		ExplicitColumnWidths:  cloneStringPtr(s.ExplicitColumnWidths),
		Direction:             cloneStringPtr(s.Direction),
	}
}

// CloneBlurSpec returns a deep copy of a BlurSpec pointer.
func CloneBlurSpec(b *BlurSpec) *BlurSpec {
	if b == nil {
		return nil
	}
	return &BlurSpec{
		Enabled:          cloneBoolPtr(b.Enabled),
		Size:             cloneIntPtr(b.Size),
		Passes:           cloneIntPtr(b.Passes),
		Xray:             cloneBoolPtr(b.Xray),
		Special:          cloneBoolPtr(b.Special),
		Popups:           cloneBoolPtr(b.Popups),
		InputMethods:     cloneBoolPtr(b.InputMethods),
		Noise:            cloneFloat64Ptr(b.Noise),
		Brightness:       cloneFloat64Ptr(b.Brightness),
		Contrast:         cloneFloat64Ptr(b.Contrast),
		Vibrancy:         cloneFloat64Ptr(b.Vibrancy),
		VibrancyDarkness: cloneFloat64Ptr(b.VibrancyDarkness),
	}
}

// CloneShadowSpec returns a deep copy of a ShadowSpec pointer.
func CloneShadowSpec(s *ShadowSpec) *ShadowSpec {
	if s == nil {
		return nil
	}
	return &ShadowSpec{
		Enabled:     cloneBoolPtr(s.Enabled),
		Range:       cloneIntPtr(s.Range),
		RenderPower: cloneIntPtr(s.RenderPower),
		Offset:      cloneStringPtr(s.Offset),
	}
}

// CloneMotionBlurSpec returns a deep copy of a MotionBlurSpec pointer.
func CloneMotionBlurSpec(m *MotionBlurSpec) *MotionBlurSpec {
	if m == nil {
		return nil
	}
	return &MotionBlurSpec{
		Enabled: cloneBoolPtr(m.Enabled),
		Samples: cloneIntPtr(m.Samples),
	}
}

// CloneWobbleSpec returns a deep copy of a WobbleSpec pointer.
func CloneWobbleSpec(w *WobbleSpec) *WobbleSpec {
	if w == nil {
		return nil
	}
	return &WobbleSpec{
		Enabled:         cloneBoolPtr(w.Enabled),
		Mesh:            cloneIntPtr(w.Mesh),
		Stiffness:       cloneFloat64Ptr(w.Stiffness),
		Damping:         cloneFloat64Ptr(w.Damping),
		Mass:            cloneFloat64Ptr(w.Mass),
		Intensity:       cloneFloat64Ptr(w.Intensity),
		ValueEpsilon:    cloneFloat64Ptr(w.ValueEpsilon),
		VelocityEpsilon: cloneFloat64Ptr(w.VelocityEpsilon),
	}
}

// CloneWindowsSpec returns a deep copy of a WindowsSpec.
func CloneWindowsSpec(w WindowsSpec) WindowsSpec {
	return WindowsSpec{
		AnimationsEnabled:   cloneBoolPtr(w.AnimationsEnabled),
		AnimationProfile:    cloneStringPtr(w.AnimationProfile),
		AnimationSpeed:      cloneIntPtr(w.AnimationSpeed),
		WorkspaceStyle:      cloneStringPtr(w.WorkspaceStyle),
		TilingLayout:        cloneStringPtr(w.TilingLayout),
		GapsIn:              cloneIntPtr(w.GapsIn),
		GapsOut:             cloneIntPtr(w.GapsOut),
		GapsWorkspaces:      cloneIntPtr(w.GapsWorkspaces),
		SingleWindowGapsOut: cloneIntPtr(w.SingleWindowGapsOut),
		Rounding:            cloneIntPtr(w.Rounding),
		RoundingPower:       cloneFloat64Ptr(w.RoundingPower),
		BorderSize:          cloneIntPtr(w.BorderSize),
		OpacitySingleMode:   cloneBoolPtr(w.OpacitySingleMode),
		SingleWindowOpacity: cloneFloat64Ptr(w.SingleWindowOpacity),
		ActiveOpacity:       cloneFloat64Ptr(w.ActiveOpacity),
		InactiveOpacity:     cloneFloat64Ptr(w.InactiveOpacity),
		Dwindle:             CloneDwindleSpec(w.Dwindle),
		Master:              CloneMasterSpec(w.Master),
		Scrolling:           CloneScrollingSpec(w.Scrolling),
		Blur:                CloneBlurSpec(w.Blur),
		Shadow:              CloneShadowSpec(w.Shadow),
		MotionBlur:          CloneMotionBlurSpec(w.MotionBlur),
		Wobble:              CloneWobbleSpec(w.Wobble),
	}
}

// Clone returns a deep copy of a WindowsSpec.
func (w WindowsSpec) Clone() WindowsSpec {
	return CloneWindowsSpec(w)
}

// Clone returns a deep copy of Config.
func (c Config) Clone() Config {
	return Config{
		Monitors: CloneMonitors(c.Monitors),
		Input:    CloneInputSpec(c.Input),
		Cursor:   CloneCursorSpec(c.Cursor),
		Windows:  CloneWindowsSpec(c.Windows),
	}
}

func cloneBoolPtr(p *bool) *bool {
	if p == nil {
		return nil
	}
	v := *p
	return &v
}

func cloneIntPtr(p *int) *int {
	if p == nil {
		return nil
	}
	v := *p
	return &v
}

func cloneFloat64Ptr(p *float64) *float64 {
	if p == nil {
		return nil
	}
	v := *p
	return &v
}

func cloneStringPtr(p *string) *string {
	if p == nil {
		return nil
	}
	v := *p
	return &v
}

func round6(v float64) float64 {
	return math.Round(v*1e6) / 1e6
}

func round2(v float64) float64 {
	return math.Round(v*100) / 100
}

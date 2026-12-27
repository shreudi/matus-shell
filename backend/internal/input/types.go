package input

// CursorState holds the effective cursor settings.
type CursorState struct {
	Theme           string `json:"theme"`
	Size            int    `json:"size"`
	InactiveTimeout int    `json:"inactiveTimeout"`
}

// MouseState holds the effective pointer/mouse settings.
type MouseState struct {
	Sensitivity   float64 `json:"sensitivity"`
	AccelProfile  string  `json:"accelProfile"`
	NaturalScroll bool    `json:"naturalScroll"`
	LeftHanded    bool    `json:"leftHanded"`
}

// TouchpadState holds the effective touchpad settings.
type TouchpadState struct {
	TapToClick         bool    `json:"tapToClick"`
	NaturalScroll      bool    `json:"naturalScroll"`
	DisableWhileTyping bool    `json:"disableWhileTyping"`
	ScrollFactor       float64 `json:"scrollFactor"`
}

// KeyboardState holds the effective keyboard settings.
type KeyboardState struct {
	Layouts          []string `json:"layouts"`
	SwitchOption     string   `json:"switchOption"`
	RepeatDelay      int      `json:"repeatDelay"`
	RepeatRate       int      `json:"repeatRate"`
	NumlockByDefault bool     `json:"numlockByDefault"`
}

// StatePayload is emitted on the "input" IPC channel.
type StatePayload struct {
	Supported      bool          `json:"supported"`
	OverrideActive bool          `json:"overrideActive"`
	HasTouchpad    bool          `json:"hasTouchpad"`
	HasOverrides   bool          `json:"hasOverrides"`
	Cursor         CursorState   `json:"cursor"`
	Mouse          MouseState    `json:"mouse"`
	Touchpad       TouchpadState `json:"touchpad"`
	Keyboard       KeyboardState `json:"keyboard"`
}

// CursorPatch contains optional cursor fields to update.
type CursorPatch struct {
	Theme           *string `json:"theme,omitempty"`
	Size            *int    `json:"size,omitempty"`
	InactiveTimeout *int    `json:"inactiveTimeout,omitempty"`
}

// MousePatch contains optional mouse fields to update.
type MousePatch struct {
	Sensitivity   *float64 `json:"sensitivity,omitempty"`
	AccelProfile  *string  `json:"accelProfile,omitempty"`
	NaturalScroll *bool    `json:"naturalScroll,omitempty"`
	LeftHanded    *bool    `json:"leftHanded,omitempty"`
}

// TouchpadPatch contains optional touchpad fields to update.
type TouchpadPatch struct {
	TapToClick         *bool    `json:"tapToClick,omitempty"`
	NaturalScroll      *bool    `json:"naturalScroll,omitempty"`
	DisableWhileTyping *bool    `json:"disableWhileTyping,omitempty"`
	ScrollFactor       *float64 `json:"scrollFactor,omitempty"`
}

// KeyboardPatch contains optional keyboard fields to update.
type KeyboardPatch struct {
	Layouts          *[]string `json:"layouts,omitempty"`
	SwitchOption     *string   `json:"switchOption,omitempty"`
	RepeatDelay      *int      `json:"repeatDelay,omitempty"`
	RepeatRate       *int      `json:"repeatRate,omitempty"`
	NumlockByDefault *bool     `json:"numlockByDefault,omitempty"`
}

// ApplyRequest is the payload accepted by the "apply_input" IPC action.
type ApplyRequest struct {
	Cursor   *CursorPatch   `json:"cursor,omitempty"`
	Mouse    *MousePatch    `json:"mouse,omitempty"`
	Touchpad *TouchpadPatch `json:"touchpad,omitempty"`
	Keyboard *KeyboardPatch `json:"keyboard,omitempty"`
}

// CursorTheme describes an installed cursor theme and its cached preview PNG paths.
type CursorTheme struct {
	ID     string            `json:"id"`
	Name   string            `json:"name"`
	Shapes map[string]string `json:"shapes"`
}

// CursorThemesPayload is emitted on the "cursor_themes" IPC channel.
type CursorThemesPayload struct {
	Themes []CursorTheme `json:"themes"`
}

// XkbLayout describes a base XKB keyboard layout.
type XkbLayout struct {
	Code string `json:"code"`
	Name string `json:"name"`
}

// XkbLayoutsPayload is emitted on the "xkb_layouts" IPC channel.
type XkbLayoutsPayload struct {
	Layouts []XkbLayout `json:"layouts"`
}

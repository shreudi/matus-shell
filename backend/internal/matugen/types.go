package matugen

// ModeColor represents a color in dark and light modes.
type ModeColor struct {
	Dark  string `json:"dark"`
	Light string `json:"light"`
}

// SchemeEntry contains primary, primaryContainer, and surfaceContainer colors.
type SchemeEntry struct {
	P ModeColor `json:"p"`
	C ModeColor `json:"c"`
	S ModeColor `json:"s"`
}

// SchemePreviewsCache represents the ~/.cache/matushell/scheme-previews/<hash>-<idx>.json format.
type SchemePreviewsCache struct {
	Version     int                    `json:"version"`
	Wallpaper   string                 `json:"wallpaper"`
	SourceIndex int                    `json:"sourceIndex,omitempty"`
	Schemes     map[string]SchemeEntry `json:"schemes"`
}

// TrioEntry contains primaryContainer and surfaceContainer for a source color.
type TrioEntry struct {
	C ModeColor `json:"c"`
	S ModeColor `json:"s"`
}

// SourceColorsCache represents the ~/.cache/matushell/source-colors/<hash>.json format.
type SourceColorsCache struct {
	Version   int                  `json:"version"`
	Wallpaper string               `json:"wallpaper"`
	Colors    []string             `json:"colors"`
	Type      string               `json:"type"`
	Trios     map[string]TrioEntry `json:"trios"`
}

// SourceIndexesCache represents the ~/.cache/matushell/source-indexes.json format.
type SourceIndexesCache struct {
	Version int            `json:"version"`
	Indexes map[string]int `json:"indexes"`
}

// Palette represents the internal colors.json format consumed by Theming.qml.
type Palette struct {
	Current string                       `json:"current"`
	Base16  map[string]string            `json:"base16,omitempty"`
	Colors  map[string]map[string]string `json:"colors"`
}

// MatugenRawOutput represents the JSON emitted by `matugen ... -j hex --old-json-output`.
type MatugenRawOutput struct {
	Base16 map[string]map[string]string `json:"base16"`
	Colors map[string]struct {
		Dark    string `json:"dark"`
		Default string `json:"default"`
		Light   string `json:"light"`
	} `json:"colors"`
}

// RecolorRequest describes an incoming recolor command.
type RecolorRequest struct {
	Source       string `json:"source,omitempty"`
	CustomScheme string `json:"customScheme,omitempty"`
	Path         string `json:"path"`
	Mode         string `json:"mode"`
	Type         string `json:"type"`
	SourceIndex  int    `json:"sourceIndex"`
	Oled         bool   `json:"oled,omitempty"`
}

// CustomSchemeSwatch holds 3-color preview triples [primary, primary_container, surface_container] per mode.
type CustomSchemeSwatch struct {
	Dark  []string `json:"dark,omitempty"`
	Light []string `json:"light,omitempty"`
}

// CustomSchemeInfo is the summary metadata sent to QML for pickers and swatches.
type CustomSchemeInfo struct {
	ID          string             `json:"id"`
	Name        string             `json:"name"`
	Description string             `json:"description"`
	HasDark     bool               `json:"hasDark"`
	HasLight    bool               `json:"hasLight"`
	UserDefined bool               `json:"userDefined,omitempty"`
	Swatch      CustomSchemeSwatch `json:"swatch"`
}

// PreviewRecolorRequest describes an incoming live preview recolor command.
type PreviewRecolorRequest struct {
	Path        string `json:"path"`
	Mode        string `json:"mode"`
	Type        string `json:"type"`
	SourceIndex int    `json:"sourceIndex"`
	Oled        bool   `json:"oled,omitempty"`
}

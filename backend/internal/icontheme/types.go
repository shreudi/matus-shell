package icontheme

// ShowcaseItem represents a labeled preview icon for a theme showcase strip.
type ShowcaseItem struct {
	Label string `json:"label"`
	Path  string `json:"path"`
}

// Theme describes a discovered Freedesktop icon theme and its preview assets.
type Theme struct {
	ID       string         `json:"id"`
	Name     string         `json:"name"`
	Comment  string         `json:"comment"`
	Count    int            `json:"count"`
	Samples  []string       `json:"samples"`
	Showcase []ShowcaseItem `json:"showcase"`
}

// ListPayload is returned for the "icon_theme_list" IPC action.
type ListPayload struct {
	SystemTheme    string  `json:"systemTheme"`
	MatugenManaged bool    `json:"matugenManaged"`
	Themes         []Theme `json:"themes"`
}

// ResolveRequest is the payload accepted by the "icon_theme_resolve" IPC action.
type ResolveRequest struct {
	Theme string `json:"theme"`
}

// ResolvePayload is returned for the "icon_theme_resolve" IPC action.
type ResolvePayload struct {
	Theme string            `json:"theme"`
	Icons map[string]string `json:"icons"`
}

// ApplyRequest is the payload accepted by the "icon_theme_apply" IPC action.
type ApplyRequest struct {
	Theme  string `json:"theme"`
	IsDark bool   `json:"isDark"`
}

// ApplyResult is returned for the "icon_theme_apply" IPC action.
type ApplyResult struct {
	AppliedTheme   string `json:"appliedTheme"`
	MatugenManaged bool   `json:"matugenManaged"`
}

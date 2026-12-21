package display

// DisplayData represents the current display brightness and backend state.
type DisplayData struct {
	Available  bool   `json:"available"`
	Backend    string `json:"backend"`
	Brightness int    `json:"brightness"`
}

// SetBrightnessRequest represents incoming socket request to adjust brightness.
type SetBrightnessRequest struct {
	Percent int `json:"percent"`
}

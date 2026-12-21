package nightlight

// NightLightData represents downstream night light status.
type NightLightData struct {
	Available   bool   `json:"available"`
	Enabled     bool   `json:"enabled"`
	CurrentTemp int    `json:"currentTemp"`
	CurrentMode string `json:"currentMode"`
}

// SetNightLightRequest describes an incoming night light update.
type SetNightLightRequest struct {
	Enabled     *bool  `json:"enabled,omitempty"`
	CurrentTemp int    `json:"currentTemp,omitempty"`
	CurrentMode string `json:"currentMode,omitempty"`
}

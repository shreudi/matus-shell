package power

// PowerData represents the current power profile and available profiles.
type PowerData struct {
	Available     bool     `json:"available"`
	Backend       string   `json:"backend"`
	ActiveProfile string   `json:"activeProfile"`
	Profiles      []string `json:"availableProfiles"`
}

// SetProfileRequest describes an incoming profile change request.
type SetProfileRequest struct {
	Profile string `json:"profile"`
}

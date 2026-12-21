package recorder

// RecorderData represents downstream recording state.
type RecorderData struct {
	Recording        bool   `json:"recording"`
	Paused           bool   `json:"paused"`
	ElapsedSeconds   int    `json:"elapsedSeconds"`
	FormattedElapsed string `json:"formattedElapsed"`
}

// StartRequest describes parameters to begin recording.
type StartRequest struct {
	Mode    string `json:"mode"`
	Region  string `json:"region"`
	Monitor string `json:"monitor"`
	FPS     int    `json:"fps"`
	Quality string `json:"quality"`
	Bitrate int    `json:"bitrate"`
	Tune    string `json:"tune"`
	Audio   string `json:"audio"`
}

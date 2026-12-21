package cava

// CavaConfig describes runtime configuration for cava.
type CavaConfig struct {
	Bars   int    `json:"bars"`
	FPS    int    `json:"fps"`
	Source string `json:"source"`
}

// CavaState represents the current visualiser state.
type CavaState struct {
	Bars     []float64 `json:"bars"`
	IsSilent bool      `json:"isSilent"`
	Active   bool      `json:"active"`
}

package keyboard

// KeyboardLocksData represents the authoritative hardware Caps Lock and Num Lock states.
type KeyboardLocksData struct {
	Available bool `json:"available"`
	CapsLock  bool `json:"capsLock"`
	NumLock   bool `json:"numLock"`
}

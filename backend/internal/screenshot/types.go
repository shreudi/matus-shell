package screenshot

// SnipRegionRequest represents a region screenshot request from Quickshell.
// Frozen crops read the frame held by snip_arm (the picker's freeze frame)
// instead of re-capturing after the overlays have already torn down.
type SnipRegionRequest struct {
	Monitor string `json:"monitor"`
	X       int    `json:"x"`
	Y       int    `json:"y"`
	Width   int    `json:"width"`
	Height  int    `json:"height"`
	Save    bool   `json:"save"`
	Path    string `json:"path"`
	Frozen  bool   `json:"frozen"`
}

// SnipFullscreenRequest represents a fullscreen screenshot request from Quickshell.
type SnipFullscreenRequest struct {
	Monitor string `json:"monitor"`
	Save    bool   `json:"save"`
	Path    string `json:"path"`
	Frozen  bool   `json:"frozen"`
}

// SnipDoneData represents the response payload emitted when a snip succeeds.
type SnipDoneData struct {
	Path   string `json:"path"`
	Width  int    `json:"width"`
	Height int    `json:"height"`
	Copied bool   `json:"copied"`
	Saved  bool   `json:"saved"`
}

// PickColorRequest represents a color sampling request from Quickshell.
type PickColorRequest struct {
	Monitor string `json:"monitor"`
	X       int    `json:"x"`
	Y       int    `json:"y"`
	Copy    bool   `json:"copy"`
	Frozen  bool   `json:"frozen"`
}

// SnipArmRequest asks the daemon to capture and hold every output's frame
// while the area picker overlays are open (no parameters).
type SnipArmRequest struct{}

// SnipDisarmRequest releases all held freeze frames (no parameters).
type SnipDisarmRequest struct{}

// SnipFinishRequest asks the daemon to finish a captured snip off the QML
// thread by saving the staged crop to destPath and notifying. Replaces
// QML-side bash exec (ScreenSnip saveSnip).
type SnipFinishRequest struct {
	Mode     string `json:"mode"`     // "save"
	SrcPath  string `json:"srcPath"`  // staged crop file
	DestPath string `json:"destPath"` // save destination
	FileName string `json:"fileName"` // shown in the notification
}

// ColorPickedData represents the response payload emitted when a color is sampled.
type ColorPickedData struct {
	Hex      string `json:"hex"`
	HexUpper string `json:"hexUpper"`
	R        uint8  `json:"r"`
	G        uint8  `json:"g"`
	B        uint8  `json:"b"`
	Copied   bool   `json:"copied"`
}

// SnipOcrRequest represents a region or fullscreen OCR capture request from Quickshell.
type SnipOcrRequest struct {
	Monitor    string `json:"monitor"`
	X          int    `json:"x"`
	Y          int    `json:"y"`
	Width      int    `json:"width"`
	Height     int    `json:"height"`
	Fullscreen bool   `json:"fullscreen"`
	Frozen     bool   `json:"frozen"`
}

// OcrDoneData represents the response payload emitted when an OCR capture finishes.
type OcrDoneData struct {
	Ok    bool   `json:"ok"`
	Text  string `json:"text,omitempty"`
	Empty bool   `json:"empty,omitempty"`
	Error string `json:"error,omitempty"`
}

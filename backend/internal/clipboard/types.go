package clipboard

// ClipboardEntry represents a single parsed entry from cliphist list.
type ClipboardEntry struct {
	ID         int    `json:"id"`
	Content    string `json:"content"`
	IsImage    bool   `json:"isImage"`
	ImageType  string `json:"imageType,omitempty"`
	Dimensions string `json:"dimensions,omitempty"`
	SizeBytes  string `json:"sizeBytes,omitempty"`
	Timestamp  int64  `json:"timestamp"`
	AppID      string `json:"appId"`
}

// EntryMeta stores tracked metadata for a cliphist entry ID.
type EntryMeta struct {
	Timestamp int64  `json:"timestamp"`
	AppID     string `json:"appId,omitempty"`
}

// PinnedEntry represents a clipboard item persisted independently of cliphist history.
type PinnedEntry struct {
	PinID      string `json:"pinId"`
	FromID     int    `json:"fromId"`
	Content    string `json:"content"`
	IsImage    bool   `json:"isImage"`
	ImageType  string `json:"imageType,omitempty"`
	Dimensions string `json:"dimensions,omitempty"`
	SizeBytes  string `json:"sizeBytes,omitempty"`
	Timestamp  int64  `json:"timestamp"`
	AppID      string `json:"appId"`
	ImagePath  string `json:"imagePath,omitempty"`
}

// PersistedState is stored at $XDG_STATE_HOME/matushell/clipboard.json.
type PersistedState struct {
	Times map[int]EntryMeta `json:"times"`
	Pins  []PinnedEntry     `json:"pins"`
}

// ClipboardHistoryResponse is sent to the client in response to get_clipboard_history.
type ClipboardHistoryResponse struct {
	Entries       []ClipboardEntry `json:"entries"`
	Pins          []PinnedEntry    `json:"pins"`
	DecodedImages map[int]string   `json:"decodedImages"`
}

// DeleteClipboardEntryRequest represents the payload for delete_clipboard_entry.
type DeleteClipboardEntryRequest struct {
	ID    int    `json:"id"`
	PinID string `json:"pinId"`
}

// CopyClipboardEntryRequest represents the payload for copy_clipboard_entry.
type CopyClipboardEntryRequest struct {
	ID        int    `json:"id"`
	PinID     string `json:"pinId"`
	IsImage   bool   `json:"isImage"`
	ImageType string `json:"imageType"`
}

// PinClipboardEntryRequest represents the payload for pin_clipboard_entry.
type PinClipboardEntryRequest struct {
	ID int `json:"id"`
}

// UnpinClipboardEntryRequest represents the payload for unpin_clipboard_entry.
type UnpinClipboardEntryRequest struct {
	PinID string `json:"pinId"`
}

// ClipboardPinsUpdatedResponse is sent after pin_clipboard_entry or unpin_clipboard_entry.
type ClipboardPinsUpdatedResponse struct {
	Pins []PinnedEntry `json:"pins"`
}

// DecodeClipboardTextRequest represents the payload for decode_clipboard_text.
type DecodeClipboardTextRequest struct {
	ID    int    `json:"id"`
	PinID string `json:"pinId"`
}

// TextDecodedResponse is sent in response to decode_clipboard_text.
type TextDecodedResponse struct {
	ID        int    `json:"id"`
	PinID     string `json:"pinId"`
	Text      string `json:"text"`
	Truncated bool   `json:"truncated"`
}

// DecodeClipboardImageRequest represents the payload for decode_clipboard_image.
type DecodeClipboardImageRequest struct {
	ID        int    `json:"id"`
	ImageType string `json:"imageType"`
}

// ImageDecodedResponse represents the payload broadcast/replied on decode completion.
type ImageDecodedResponse struct {
	ID   int    `json:"id"`
	Ext  string `json:"ext"`
	Path string `json:"path"`
}

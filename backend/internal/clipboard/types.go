package clipboard

// ClipboardEntry represents a single parsed entry from cliphist list.
type ClipboardEntry struct {
	ID         int    `json:"id"`
	Content    string `json:"content"`
	IsImage    bool   `json:"isImage"`
	ImageType  string `json:"imageType,omitempty"`
	Dimensions string `json:"dimensions,omitempty"`
}

// ClipboardHistoryResponse is sent to the client in response to get_clipboard_history.
type ClipboardHistoryResponse struct {
	Entries       []ClipboardEntry `json:"entries"`
	DecodedImages map[int]string   `json:"decodedImages"`
}

// DeleteClipboardEntryRequest represents the payload for delete_clipboard_entry.
type DeleteClipboardEntryRequest struct {
	ID int `json:"id"`
}

// CopyClipboardEntryRequest represents the payload for copy_clipboard_entry.
type CopyClipboardEntryRequest struct {
	ID        int    `json:"id"`
	IsImage   bool   `json:"isImage"`
	ImageType string `json:"imageType"`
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

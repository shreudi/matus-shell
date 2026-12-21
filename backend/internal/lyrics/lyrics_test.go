package lyrics

import (
	"encoding/json"
	"testing"
)

func TestFetchRequestUnmarshal(t *testing.T) {
	tests := []struct {
		name     string
		payload  string
		artist   string
		title    string
		album    string
		duration int
		fileURL  string
		serial   uint64
	}{
		{
			name:     "string metadata with fileUrl",
			payload:  `{"artist":"The Weeknd","title":"Starboy","album":"Starboy","duration":230,"serial":7,"fileUrl":"file:///music/starboy.flac"}`,
			artist:   "The Weeknd",
			title:    "Starboy",
			album:    "Starboy",
			duration: 230,
			fileURL:  "file:///music/starboy.flac",
			serial:   7,
		},
		{
			name:     "artist as array joins",
			payload:  `{"artist":["Artist A","Artist B"],"title":"Song","duration":0}`,
			artist:   "Artist A, Artist B",
			title:    "Song",
			duration: 0,
		},
		{
			name:     "missing fields default empty",
			payload:  `{}`,
			duration: 0,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			var req FetchRequest
			if err := json.Unmarshal([]byte(tt.payload), &req); err != nil {
				t.Fatalf("unmarshal: %v", err)
			}
			if string(req.Artist) != tt.artist {
				t.Errorf("artist = %q, want %q", req.Artist, tt.artist)
			}
			if string(req.Title) != tt.title {
				t.Errorf("title = %q, want %q", req.Title, tt.title)
			}
			if string(req.Album) != tt.album {
				t.Errorf("album = %q, want %q", req.Album, tt.album)
			}
			if req.Duration != tt.duration {
				t.Errorf("duration = %d, want %d", req.Duration, tt.duration)
			}
			if req.FileURL != tt.fileURL {
				t.Errorf("fileUrl = %q, want %q", req.FileURL, tt.fileURL)
			}
			if req.Serial != tt.serial {
				t.Errorf("serial = %d, want %d", req.Serial, tt.serial)
			}
		})
	}
}

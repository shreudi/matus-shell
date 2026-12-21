package lyrics

import (
	"encoding/json"
	"strings"
)

// StringOrSlice unmarshals either a JSON string or a JSON array of strings into a string.
type StringOrSlice string

func (s *StringOrSlice) UnmarshalJSON(data []byte) error {
	if len(data) == 0 || string(data) == "null" {
		*s = ""
		return nil
	}
	if data[0] == '"' {
		var str string
		if err := json.Unmarshal(data, &str); err != nil {
			return err
		}
		*s = StringOrSlice(str)
		return nil
	}
	if data[0] == '[' {
		var slice []string
		if err := json.Unmarshal(data, &slice); err != nil {
			return err
		}
		*s = StringOrSlice(strings.Join(slice, ", "))
		return nil
	}
	*s = StringOrSlice(string(data))
	return nil
}

// FetchRequest describes an incoming lyrics fetch request from Quickshell.
// All fetching, parsing (LRC/TTML/KRC/word-sync), provider racing, and disk
// caching are owned by github.com/duxlabs-dev/dux-go/lyrics.
type FetchRequest struct {
	Artist   StringOrSlice `json:"artist"`
	Title    StringOrSlice `json:"title"`
	Album    StringOrSlice `json:"album"`
	Duration int           `json:"duration"`
	// TrackLength is the player's length in seconds (float, as QML's
	// player.length) at fetch time. It is only used to infer missing line
	// ends when shaping synced lines (see shape.go); 0 = unknown, matching
	// QML's player?.length ?? 0 fallback. Distinct from Duration, which is
	// the rounded metadata duration dux-go uses for provider matching.
	TrackLength float64 `json:"trackLength"`
	// FileURL is the track's file:// URL; a .lrc/.ttml/.lyricsfile.yaml sidecar
	// next to it beats every online provider.
	FileURL string `json:"fileUrl"`
	// CacheOnly restricts the lookup to sidecars and the disk cache (dux-go
	// never touches the network). The QML service uses it for the first
	// phase of its cache-only -> network lookup so cached tracks resolve
	// instantly without racing providers.
	CacheOnly bool `json:"cacheOnly"`
	// Serial is the caller's correlation id, echoed verbatim in the reply so
	// QML can discard replies from superseded requests (dux-go's Result carries
	// no track identity).
	Serial uint64 `json:"serial"`
}

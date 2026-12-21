package lyrics

import (
	"encoding/json"
	"math"
	"reflect"
	"strings"
	"testing"

	"github.com/duxlabs-dev/dux-go/lyrics"
)

// Expected values below are hand-traced from the former QML prepareLines /
// wordsFor semantics (stable sort by t; singers = distinct non-background,
// non-group voices incl. voices without metadata; reverse lane pass where a
// same-start lane neighbour collapses to its next start; end inference
// last-word-end -> next lane start -> track length; groups keyed by
// group id or else exact t; move = clamp(gap*0.3, 0.4, 1)).
func TestShapeLines(t *testing.T) {
	inf := endSeconds(math.Inf(1))
	empty := []shapedWord{}

	bobWords := []shapedWord{{T: 20, E: 22, X: "Bob "}, {T: 22, E: 22, X: "line"}}
	aliceWords := []shapedWord{{T: 10, E: 12, X: "Alice "}, {T: 12, E: 14, X: "lead"}}

	tests := []struct {
		name         string
		source       []lyrics.Line
		voices       map[lyrics.VoiceID]lyrics.Voice
		trackLength  float64
		wantGroups   []shapedGroup
		wantCues     []cueTime
		wantNullEnds int
	}{
		{
			name: "multi-voice group background and missing ends",
			// Input deliberately unsorted; stable sort -> Alice lead(10),
			// Choir(10), Alice again(10), Alice bg(11), Bob(20), Last(30),
			// Mismatch(40). The negative-start line is filtered out.
			// Singers (first-seen, excl. group voice g and background):
			// [a b x] — x has no metadata but still counts.
			source: []lyrics.Line{
				{Start: 20, Text: "Bob line", Voice: "b", Words: []lyrics.Word{
					{Start: 20, End: 22, Text: "Bob "},
					{Start: 22, Text: "line"}, // end 0 sanitizes to t
				}},
				{Start: 10, End: 14, Text: "Alice lead", Voice: "a", Group: 5, Words: []lyrics.Word{
					{Start: 10, End: 12, Text: "Alice "},
					{Start: 12, End: 14, Text: "lead"},
				}},
				{Start: 11, Text: "Alice bg", Voice: "a", Background: true, Group: 5},
				{Start: 10, Text: "Choir same", Voice: "g", Group: 5},
				{Start: 30, Text: "Last line", Voice: "a"},
				{Start: -5, Text: "bad"},
				{Start: 40, End: 44, Text: "Mismatch", Voice: "x", Words: []lyrics.Word{
					{Start: 40, End: 41, Text: "Nope"}, // concat != text -> w dropped
				}},
				{Start: 10, Text: "Alice again", Voice: "a"},
			},
			voices: map[lyrics.VoiceID]lyrics.Voice{
				"a": {Name: "Alice", Type: lyrics.VoicePerson},
				"b": {Name: "Bob", Type: lyrics.VoicePerson},
				"g": {Name: "Choir", Type: lyrics.VoiceGroup},
			},
			trackLength: 100,
			// Reverse lane pass ends: Last(30)->min(Inf,100)=100;
			// Alice again(10)->next lane start 30; Choir(10)->100;
			// Alice bg(11, own lane)->100; Bob(20)->100 (word ends 22,22
			// are not > last.t so they do not infer the line end);
			// Alice lead keeps e=14, clamped by next=30 (same-start lane
			// neighbour Alice again collapses to its next=30) -> 14.
			// Mismatch keeps 44.
			// Groups: group:5 = lead+choir+bg (t min 10, e max 100);
			// Alice again is its own time:10 group despite sharing t=10.
			// Moves: first 1; same-t group gap 0 -> 0.4; gaps >=10s -> 1.
			wantGroups: []shapedGroup{
				{T: 10, E: 100, X: "Alice lead\nChoir same\nAlice bg", Move: 1, Parts: []shapedPart{
					{T: 10, E: 14, X: "Alice lead", W: aliceWords, Voice: "a", Group: 5, Cues: aliceWords, VoiceIndex: 0, Side: -1, VoiceName: "Alice"},
					{T: 10, E: 100, X: "Choir same", W: empty, Voice: "g", Group: 5, Cues: empty, VoiceIndex: 0, Chorus: true, VoiceName: "Choir"},
					{T: 11, E: 100, X: "Alice bg", W: empty, Voice: "a", Background: true, Group: 5, Cues: empty, VoiceIndex: 0, Side: -1, VoiceName: "Alice"},
				}},
				{T: 10, E: 30, X: "Alice again", Move: 0.4, Parts: []shapedPart{
					{T: 10, E: 30, X: "Alice again", W: empty, Voice: "a", Cues: empty, VoiceIndex: 0, Side: -1, VoiceName: "Alice"},
				}},
				{T: 20, E: 100, X: "Bob line", Move: 1, Parts: []shapedPart{
					{T: 20, E: 100, X: "Bob line", W: bobWords, Voice: "b", Cues: bobWords, VoiceIndex: 1, Side: 1, VoiceName: "Bob"},
				}},
				{T: 30, E: 100, X: "Last line", Move: 1, Parts: []shapedPart{
					{T: 30, E: 100, X: "Last line", W: empty, Voice: "a", Cues: empty, VoiceIndex: 0, Side: -1, VoiceName: "Alice"},
				}},
				{T: 40, E: 44, X: "Mismatch", Move: 1, Parts: []shapedPart{
					{T: 40, E: 44, X: "Mismatch", W: empty, Voice: "x", Cues: empty, VoiceIndex: 2, Side: -1},
				}},
			},
			wantCues: []cueTime{{T: 10}, {T: 11}, {T: 12}, {T: 14}, {T: 20}, {T: 22}, {T: 30}, {T: 40}, {T: 44}, {T: 100}},
		},
		{
			name: "open ends stay infinite without track length",
			source: []lyrics.Line{
				{Start: 5, Text: "Solo"},
				{Start: 7, Text: "Tail", Voice: "a", Words: []lyrics.Word{
					{Start: 7, Text: "Tail"}, // zero-duration word cannot infer an end
				}},
			},
			trackLength: 0,
			wantGroups: []shapedGroup{
				{T: 5, E: inf, X: "Solo", Move: 1, Parts: []shapedPart{
					{T: 5, E: inf, X: "Solo", W: empty, Cues: empty},
				}},
				{T: 7, E: inf, X: "Tail", Move: 0.6, Parts: []shapedPart{
					{T: 7, E: inf, X: "Tail", W: []shapedWord{{T: 7, E: 7, X: "Tail"}}, Voice: "a", Cues: []shapedWord{{T: 7, E: 7, X: "Tail"}}},
				}},
			},
			// Infinite ends are excluded from the event set (JS finite check).
			wantCues:     []cueTime{{T: 5}, {T: 7}},
			wantNullEnds: 4, // 2 groups + 2 parts marshal e as null (Infinity on the QML side)
		},
		{
			name: "missing end inferred from last word end; non-finite start filtered",
			source: []lyrics.Line{
				{Start: lyrics.Seconds(math.NaN()), Text: "nan"},
				{Start: 10, Text: "Hi there", Words: []lyrics.Word{
					{Start: 10, End: 12, Text: "Hi "},
					{Start: 12, End: 15, Text: "there"},
				}},
			},
			trackLength: 0, // last word end 15 wins over the Infinity fallback
			wantGroups: []shapedGroup{
				{T: 10, E: 15, X: "Hi there", Move: 1, Parts: []shapedPart{
					{T: 10, E: 15, X: "Hi there",
						W:    []shapedWord{{T: 10, E: 12, X: "Hi "}, {T: 12, E: 15, X: "there"}},
						Cues: []shapedWord{{T: 10, E: 12, X: "Hi "}, {T: 12, E: 15, X: "there"}}},
				}},
			},
			wantCues: []cueTime{{T: 10}, {T: 12}, {T: 15}},
		},
		{
			name: "word before line start drops words",
			// First word starts at 9 < line start 10: wordsFor rejects every
			// word even though the texts concatenate to the line text.
			source: []lyrics.Line{
				{Start: 10, End: 14, Text: "Hi there", Words: []lyrics.Word{
					{Start: 9, End: 11, Text: "Hi "},
					{Start: 11, End: 14, Text: "there"},
				}},
			},
			trackLength: 0,
			wantGroups: []shapedGroup{
				{T: 10, E: 14, X: "Hi there", Move: 1, Parts: []shapedPart{
					{T: 10, E: 14, X: "Hi there", W: empty, Cues: empty},
				}},
			},
			wantCues: []cueTime{{T: 10}, {T: 14}},
		},
		{
			name: "end at or before last word start infers from next lane start",
			// Explicit end 11 <= last word start 12, so the end is replaced by
			// the next same-lane line start (20), clamping included.
			source: []lyrics.Line{
				{Start: 10, End: 11, Text: "Long words", Words: []lyrics.Word{
					{Start: 10, End: 11, Text: "Long "},
					{Start: 12, End: 15, Text: "words"},
				}},
				{Start: 20, End: 25, Text: "Next"},
			},
			trackLength: 0,
			wantGroups: []shapedGroup{
				{T: 10, E: 20, X: "Long words", Move: 1, Parts: []shapedPart{
					{T: 10, E: 20, X: "Long words",
						W:    []shapedWord{{T: 10, E: 11, X: "Long "}, {T: 12, E: 15, X: "words"}},
						Cues: []shapedWord{{T: 10, E: 11, X: "Long "}, {T: 12, E: 15, X: "words"}}},
				}},
				{T: 20, E: 25, X: "Next", Move: 1, Parts: []shapedPart{
					{T: 20, E: 25, X: "Next", W: empty, Cues: empty},
				}},
			},
			wantCues: []cueTime{{T: 10}, {T: 12}, {T: 20}, {T: 25}},
		},
		{
			name:        "empty source shapes to empty non-nil slices",
			trackLength: 0,
			wantGroups:  []shapedGroup{},
			wantCues:    []cueTime{},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			groups, cues := shapeLines(tt.source, tt.voices, tt.trackLength)
			if !reflect.DeepEqual(groups, tt.wantGroups) {
				t.Errorf("groups mismatch\n got: %+v\nwant: %+v", groups, tt.wantGroups)
			}
			if !reflect.DeepEqual(cues, tt.wantCues) {
				t.Errorf("cueTimes = %v, want %v", cues, tt.wantCues)
			}
			if tt.wantNullEnds > 0 {
				data, err := json.Marshal(groups)
				if err != nil {
					t.Fatalf("marshal shaped groups: %v", err)
				}
				if n := strings.Count(string(data), `"e":null`); n != tt.wantNullEnds {
					t.Errorf("marshaled %d null ends, want %d: %s", n, tt.wantNullEnds, data)
				}
			}
		})
	}
}

func TestFetchRequestTrackLength(t *testing.T) {
	var req FetchRequest
	if err := json.Unmarshal([]byte(`{"title":"Song","trackLength":213.5}`), &req); err != nil {
		t.Fatalf("unmarshal: %v", err)
	}
	if req.TrackLength != 213.5 {
		t.Errorf("trackLength = %v, want 213.5", req.TrackLength)
	}
	var absent FetchRequest
	if err := json.Unmarshal([]byte(`{}`), &absent); err != nil {
		t.Fatalf("unmarshal absent: %v", err)
	}
	if absent.TrackLength != 0 {
		t.Errorf("absent trackLength = %v, want 0 fallback", absent.TrackLength)
	}
}

func TestNewLyricsReplyJSON(t *testing.T) {
	// Nil result guards to an empty result; shaped/cueTimes are always
	// present as [] (never omitted) so QML can tell the daemon shaped an
	// empty result from a non-conforming reply.
	reply := newLyricsReply(nil, 7, 0)
	if reply.Serial != 7 {
		t.Errorf("serial = %v, want 7", reply.Serial)
	}
	if reply.Shaped == nil || reply.CueTimes == nil {
		t.Fatalf("shaped/cueTimes nil slices: %v / %v", reply.Shaped, reply.CueTimes)
	}
	data, err := json.Marshal(reply)
	if err != nil {
		t.Fatalf("marshal reply: %v", err)
	}
	for _, want := range []string{`"serial":7`, `"shaped":[]`, `"cueTimes":[]`} {
		if !strings.Contains(string(data), want) {
			t.Errorf("reply JSON = %s, want contains %s", data, want)
		}
	}
}

package lyrics

import (
	"encoding/json"
	"math"
	"slices"
	"sort"
	"strconv"
	"strings"

	"github.com/duxlabs-dev/dux-go/lyrics"
)

// Synced-line shaping ported exactly from the former QML prepareLines /
// wordsFor (MatusLyricsService.qml): filter, stable sort, lane end-inference,
// singer/chorus/side assignment, grouping, move pacing, and the cueTimes
// event set. Runs in the daemon so the QML thread never allocates per-word
// objects for a whole track.
//
// Open-ended ends are +Inf here, exactly as in JS where they meant "no known
// end". JSON cannot carry Infinity, so endSeconds marshals any non-finite end
// as null and the QML service restores null back to Infinity before its
// consumers (LyricsLayout/LyricsLine) see the lines — those consumers branch
// on Number.isFinite(e), so Infinity must survive the round trip, not a huge
// finite sentinel (which would suppress instrumental breaks and synthesized
// cues). In practice +Inf arises only for the last line of a voice lane when
// the track length is unknown (0) and no word end is usable.

type endSeconds float64

func (e endSeconds) MarshalJSON() ([]byte, error) {
	if f := float64(e); math.IsInf(f, 0) || math.IsNaN(f) {
		return []byte("null"), nil
	} else {
		return json.Marshal(f)
	}
}

type shapedWord struct {
	T float64 `json:"t"`
	E float64 `json:"e"`
	X string  `json:"x"`
}

type shapedPart struct {
	T          float64      `json:"t"`
	E          endSeconds   `json:"e"`
	X          string       `json:"x"`
	W          []shapedWord `json:"w"`
	Voice      string       `json:"voice"`
	Background bool         `json:"background"`
	Group      int          `json:"group"`
	Cues       []shapedWord `json:"cues"`
	VoiceIndex int          `json:"voiceIndex"`
	Chorus     bool         `json:"chorus"`
	Side       int          `json:"side"`
	VoiceName  string       `json:"voiceName"`
}

type shapedGroup struct {
	T     float64      `json:"t"`
	E     endSeconds   `json:"e"`
	X     string       `json:"x"`
	Move  float64      `json:"move"`
	Parts []shapedPart `json:"parts"`
}

type cueTime struct {
	T float64 `json:"t"`
}

type shapePart struct {
	t          float64
	e          float64
	x          string
	w          []shapedWord
	cues       []shapedWord
	voice      string
	background bool
	group      int
	voiceIndex int
	chorus     bool
	side       int
	voiceName  string
}

type shapeGroup struct {
	t     float64
	e     float64
	x     string
	move  float64
	parts []*shapePart
}

func finite(f float64) bool {
	return !math.IsInf(f, 0) && !math.IsNaN(f)
}

// wordsFor mirrors the JS guard: words are only trusted when every stamp is
// sane (>= line start, finite) and the word texts concatenate to exactly the
// line text. (The JS typeof checks are vacuous on dux-go's typed lines.)
func wordsFor(line lyrics.Line) []shapedWord {
	words := make([]shapedWord, 0, len(line.Words))
	var joined strings.Builder
	for _, word := range line.Words {
		if !finite(float64(word.Start)) || float64(word.Start) < float64(line.Start) {
			return make([]shapedWord, 0)
		}
		joined.WriteString(word.Text)
	}
	if joined.String() != line.Text {
		return make([]shapedWord, 0)
	}
	for _, word := range line.Words {
		end := float64(word.Start)
		if finite(float64(word.End)) && float64(word.End) > float64(word.Start) {
			end = float64(word.End)
		}
		words = append(words, shapedWord{T: float64(word.Start), E: end, X: word.Text})
	}
	return words
}

// shapeLines mirrors prepareLines step for step. trackLength is the player's
// length in seconds (0 = unknown), matching QML's player?.length ?? 0.
func shapeLines(source []lyrics.Line, voices map[lyrics.VoiceID]lyrics.Voice, trackLength float64) ([]shapedGroup, []cueTime) {
	parts := make([]*shapePart, 0, len(source))
	for _, line := range source {
		t := float64(line.Start)
		if !finite(t) || t < 0 {
			continue
		}
		e := 0.0
		if finite(float64(line.End)) && float64(line.End) > t {
			e = float64(line.End)
		}
		group := 0
		if line.Group > 0 {
			group = line.Group
		}
		parts = append(parts, &shapePart{
			t: t, e: e, x: line.Text, w: wordsFor(line),
			voice: string(line.Voice), background: line.Background, group: group,
		})
	}
	sort.SliceStable(parts, func(i, j int) bool { return parts[i].t < parts[j].t })

	// Distinct lead singers in first-seen order; "group" voices and backing
	// vocals are not singers. A part whose voice has no metadata still counts
	// (JS: voices[id]?.type !== "group").
	singers := make([]string, 0)
	seenSingers := map[string]bool{}
	for _, part := range parts {
		if part.voice == "" || part.background || seenSingers[part.voice] {
			continue
		}
		if voices[lyrics.VoiceID(part.voice)].Type == lyrics.VoiceGroup {
			continue
		}
		seenSingers[part.voice] = true
		singers = append(singers, part.voice)
	}

	type laneNext struct {
		t    float64
		next float64
	}
	nextStarts := map[string]laneNext{}
	events := make([]float64, 0)
	for i := len(parts) - 1; i >= 0; i-- {
		part := parts[i]
		lane := part.voice + "\x00" + strconv.FormatBool(part.background)
		next := math.Inf(1)
		if following, ok := nextStarts[lane]; ok {
			// A same-start lane neighbour collapses to its own next start.
			if following.t == part.t {
				next = following.next
			} else {
				next = following.t
			}
		}
		cues := make([]shapedWord, len(part.w))
		copy(cues, part.w)
		sort.SliceStable(cues, func(a, b int) bool { return cues[a].T < cues[b].T })
		hasLast := len(cues) > 0
		var lastT, lastE float64
		if hasLast {
			last := cues[len(cues)-1]
			lastT, lastE = last.T, last.E
		}
		// Infer missing line ends: last word end, else next line start in
		// the same voice lane, else track length.
		if part.e <= part.t {
			trackEnd := math.Inf(1)
			if trackLength > part.t {
				trackEnd = trackLength
			}
			switch {
			case hasLast && lastE > lastT:
				maxEnd := cues[0].E
				for _, cue := range cues[1:] {
					maxEnd = max(maxEnd, cue.E)
				}
				part.e = maxEnd
			case next > part.t:
				part.e = min(next, trackEnd)
			default:
				part.e = trackEnd
			}
		}
		if hasLast && part.e <= lastT {
			if next > lastT {
				part.e = next
			} else {
				part.e = math.Inf(1)
			}
		}
		if next > part.t {
			part.e = min(part.e, next)
		}
		nextStarts[lane] = laneNext{t: part.t, next: next}
		part.cues = cues

		voice := voices[lyrics.VoiceID(part.voice)]
		singerIndex := slices.Index(singers, part.voice)
		part.voiceIndex = max(0, singerIndex)
		part.chorus = len(singers) > 1 && singerIndex < 0 && voice.Type == lyrics.VoiceGroup
		part.side = 0
		if len(singers) > 1 && singerIndex >= 0 {
			if singerIndex%2 == 0 {
				part.side = -1
			} else {
				part.side = 1
			}
		}
		part.voiceName = voice.Name
		events = append(events, part.t)
		if finite(part.e) {
			events = append(events, part.e)
		}
		for _, cue := range cues {
			events = append(events, cue.T)
		}
	}

	type groupKey struct {
		group int
		t     float64
	}
	groups := make([]*shapeGroup, 0)
	groupByKey := map[groupKey]*shapeGroup{}
	for _, part := range parts {
		key := groupKey{t: part.t}
		if part.group > 0 {
			key = groupKey{group: part.group}
		}
		group, ok := groupByKey[key]
		if !ok {
			group = &shapeGroup{t: part.t, e: part.e, parts: make([]*shapePart, 0)}
			groupByKey[key] = group
			groups = append(groups, group)
		}
		group.t = min(group.t, part.t)
		group.e = max(group.e, part.e)
		group.parts = append(group.parts, part)
	}
	sort.SliceStable(groups, func(i, j int) bool { return groups[i].t < groups[j].t })

	// Song-paced move: the transition into a line takes a share of the gap
	// since the previous one, clamped to 0.4-1s.
	prevT := -1.0
	for _, group := range groups {
		if prevT >= 0 {
			group.move = min(1, max(0.4, (group.t-prevT)*0.3))
		} else {
			group.move = 1
		}
		prevT = group.t
		sort.SliceStable(group.parts, func(a, b int) bool {
			if group.parts[a].background != group.parts[b].background {
				return !group.parts[a].background
			}
			return group.parts[a].t < group.parts[b].t
		})
		texts := make([]string, 0, len(group.parts))
		for _, part := range group.parts {
			texts = append(texts, part.x)
		}
		group.x = strings.Join(texts, "\n")
	}

	sort.Float64s(events)
	cueTimes := make([]cueTime, 0, len(events))
	for i, t := range events {
		if i > 0 && t == events[i-1] {
			continue
		}
		cueTimes = append(cueTimes, cueTime{T: t})
	}

	shaped := make([]shapedGroup, 0, len(groups))
	for _, group := range groups {
		wire := shapedGroup{
			T: group.t, E: endSeconds(group.e), X: group.x, Move: group.move,
			Parts: make([]shapedPart, 0, len(group.parts)),
		}
		for _, part := range group.parts {
			wire.Parts = append(wire.Parts, shapedPart{
				T: part.t, E: endSeconds(part.e), X: part.x,
				W: part.w, Voice: part.voice, Background: part.background, Group: part.group,
				Cues: part.cues, VoiceIndex: part.voiceIndex, Chorus: part.chorus,
				Side: part.side, VoiceName: part.voiceName,
			})
		}
		shaped = append(shaped, wire)
	}
	return shaped, cueTimes
}

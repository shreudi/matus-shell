package skwd

import (
	"context"
	"encoding/json"
	"os/exec"
	"strings"
	"sync"
	"time"
	"unicode"

	"matus/internal/logger"
)

// TransitionItem represents one transition effect with its UI label and timing.
type TransitionItem struct {
	ID         string `json:"id"`
	Label      string `json:"label"`
	Desc       string `json:"desc,omitempty"`
	DurationMS uint64 `json:"duration_ms,omitempty"`
}

// TransitionFamily groups transitions by their visual motif, matching wall-proto / skwd-wall.
type TransitionFamily struct {
	Key         string           `json:"key"`
	Label       string           `json:"label"`
	Description string           `json:"description"`
	Shaders     []TransitionItem `json:"shaders"`
}

var (
	transitionCatalogMu sync.RWMutex
	cachedTransitions   []TransitionFamily
	discoveryMu         sync.Mutex
)

// CanonicalFamilies returns the baseline 7 families and 47 transitions from wall-proto.
func CanonicalFamilies() []TransitionFamily {
	return []TransitionFamily{
		{
			Key:         "random",
			Label:       "Random",
			Description: "A different transition every time.",
			Shaders: []TransitionItem{
				{ID: "random", Label: "Random"},
			},
		},
		{
			Key:         "fade",
			Label:       "Fade",
			Description: "Dissolves and blends, no geometry.",
			Shaders: []TransitionItem{
				{ID: "fade", Label: "Fade"},
				{ID: "crossfade", Label: "Crossfade"},
				{ID: "colour-distance", Label: "Colour Distance"},
				{ID: "fadecolor", Label: "Fadecolor"},
				{ID: "perlin", Label: "Perlin"},
				{ID: "pixelfade-wave", Label: "Pixelfade Wave"},
				{ID: "soft-warp-fade", Label: "Soft Warp Fade"},
			},
		},
		{
			Key:         "wipe",
			Label:       "Wipe",
			Description: "A shape or edge sweeps across the screen.",
			Shaders: []TransitionItem{
				{ID: "circle-crop", Label: "Circle Crop"},
				{ID: "crosshatch", Label: "Crosshatch"},
				{ID: "directional", Label: "Directional"},
				{ID: "directional-scaled", Label: "Directional Scaled"},
				{ID: "directional-wipe", Label: "Directional Wipe"},
				{ID: "iris", Label: "Iris"},
				{ID: "polka-dots-curtain", Label: "Polka Dots Curtain"},
				{ID: "puzzle-right", Label: "Puzzle Right"},
				{ID: "randomsquares", Label: "Randomsquares"},
			},
		},
		{
			Key:         "warp",
			Label:       "Warp",
			Description: "The image bends, stretches or ripples.",
			Shaders: []TransitionItem{
				{ID: "crosswarp", Label: "Crosswarp"},
				{ID: "heat-melt", Label: "Heat Melt"},
				{ID: "morph", Label: "Morph"},
				{ID: "zoom-blur-pull", Label: "Zoom Blur Pull"},
			},
		},
		{
			Key:         "break",
			Label:       "Break up",
			Description: "The image shatters, pixelates or smears.",
			Shaders: []TransitionItem{
				{ID: "chromatic-bloom", Label: "Chromatic Bloom"},
				{ID: "glitch", Label: "Glitch"},
				{ID: "glitch-displace", Label: "Glitch Displace"},
				{ID: "ink-splash", Label: "Ink Splash"},
				{ID: "inkwell-drop", Label: "Inkwell Drop"},
				{ID: "mosaic-tumble", Label: "Mosaic Tumble"},
				{ID: "parametric-glitch", Label: "Parametric Glitch"},
				{ID: "pixelate", Label: "Pixelate"},
				{ID: "plasma-flow", Label: "Plasma Flow"},
				{ID: "smoke", Label: "Smoke"},
				{ID: "voronoi-shatter", Label: "Voronoi Shatter"},
			},
		},
		{
			Key:         "sand",
			Label:       "Sand",
			Description: "Every pixel becomes a grain and flies into a shape.",
			Shaders: []TransitionItem{
				{ID: "sand-bloom", Label: "Sand Bloom"},
				{ID: "sand-donut", Label: "Sand Donut"},
				{ID: "sand-galaxy", Label: "Sand Galaxy"},
				{ID: "sand-globe", Label: "Sand Globe"},
				{ID: "sand-helix", Label: "Sand Helix"},
				{ID: "sand-maelstrom", Label: "Sand Maelstrom"},
				{ID: "sand-mobius", Label: "Sand Mobius"},
				{ID: "sand-murmuration", Label: "Sand Murmuration"},
				{ID: "sand-tornado", Label: "Sand Tornado"},
			},
		},
		{
			Key:         "studio",
			Label:       "Studio",
			Description: "Cut, folded and staged transitions.",
			Shaders: []TransitionItem{
				{ID: "cloudburst", Label: "Cloudburst", DurationMS: 3600},
				{ID: "crop-relay", Label: "Crop Relay", DurationMS: 3000},
				{ID: "paper-heart", Label: "Paper Heart", DurationMS: 3900},
				{ID: "photo-cutout", Label: "Photo Cutout", DurationMS: 3400},
				{ID: "rain-window", Label: "Rain Window", DurationMS: 3000},
				{ID: "slat-turn", Label: "Slat Turn", DurationMS: 3400},
				{ID: "sunlit-arcade", Label: "Sunlit Arcade", DurationMS: 3100},
			},
		},
	}
}

// FormatShaderLabel turns a kebab-case shader id into Title Case ("zoom-blur-pull" -> "Zoom Blur Pull").
func FormatShaderLabel(id string) string {
	parts := strings.Split(id, "-")
	for i, part := range parts {
		if len(part) == 0 {
			continue
		}
		runes := []rune(part)
		runes[0] = unicode.ToUpper(runes[0])
		parts[i] = string(runes)
	}
	return strings.Join(parts, " ")
}

// cloneFamilies returns a deep copy of the given transition families slice.
func cloneFamilies(families []TransitionFamily) []TransitionFamily {
	if families == nil {
		return nil
	}
	res := make([]TransitionFamily, len(families))
	for i, fam := range families {
		res[i] = fam
		if fam.Shaders != nil {
			res[i].Shaders = make([]TransitionItem, len(fam.Shaders))
			copy(res[i].Shaders, fam.Shaders)
		}
	}
	return res
}

// GetTransitionsCatalog returns a defensive copy of the cached transition families catalog.
// Steady-state reads are non-blocking (0ms). Subprocess discovery runs outside transitionCatalogMu.
func GetTransitionsCatalog() []TransitionFamily {
	transitionCatalogMu.RLock()
	if cachedTransitions != nil {
		res := cloneFamilies(cachedTransitions)
		transitionCatalogMu.RUnlock()
		return res
	}
	transitionCatalogMu.RUnlock()

	discoveryMu.Lock()
	defer discoveryMu.Unlock()

	transitionCatalogMu.RLock()
	if cachedTransitions != nil {
		res := cloneFamilies(cachedTransitions)
		transitionCatalogMu.RUnlock()
		return res
	}
	transitionCatalogMu.RUnlock()

	fresh := DiscoverTransitions()

	transitionCatalogMu.Lock()
	cachedTransitions = fresh
	res := cloneFamilies(cachedTransitions)
	transitionCatalogMu.Unlock()

	return res
}

// DiscoverTransitions probes skwd-paper-v2, merging discovered presets into the canonical catalog.
func DiscoverTransitions() []TransitionFamily {
	families := CanonicalFamilies()
	probePaperPresets(families)
	return families
}

func probePaperPresets(families []TransitionFamily) {
	if len(families) == 0 {
		return
	}

	binName := "skwd-paper-v2"
	binPath, err := exec.LookPath(binName)
	if err != nil {
		binName = "skwd-paper"
		binPath, err = exec.LookPath(binName)
	}
	if err != nil {
		return
	}

	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()

	out, err := exec.CommandContext(ctx, binPath, "transitions").Output()
	if err != nil {
		logger.Debugf("SKWD", "%s transitions probe failed: %v", binName, err)
		return
	}

	applyPaperPresets(families, out)
}

func applyPaperPresets(families []TransitionFamily, data []byte) {
	if len(families) == 0 || len(data) == 0 {
		return
	}

	var presets []struct {
		ID         string `json:"id"`
		Label      string `json:"label"`
		DurationMS uint64 `json:"duration_ms"`
	}
	if err := json.Unmarshal(data, &presets); err != nil {
		logger.Debugf("SKWD", "skwd-paper-v2 transitions JSON parse failed: %v", err)
		return
	}

	for _, preset := range presets {
		if preset.ID == "" {
			continue
		}
		label := preset.Label
		if label == "" {
			label = FormatShaderLabel(preset.ID)
		}

		// Update in studio family if exists, or append
		added := false
		for i := range families {
			if families[i].Key == "studio" {
				found := false
				for j := range families[i].Shaders {
					if families[i].Shaders[j].ID == preset.ID {
						families[i].Shaders[j].Label = label
						if preset.DurationMS > 0 {
							families[i].Shaders[j].DurationMS = preset.DurationMS
						}
						found = true
						break
					}
				}
				if !found {
					families[i].Shaders = append(families[i].Shaders, TransitionItem{
						ID:         preset.ID,
						Label:      label,
						DurationMS: preset.DurationMS,
					})
				}
				added = true
				break
			}
		}
		if !added && len(families) > 0 {
			families[0].Shaders = append(families[0].Shaders, TransitionItem{
				ID:         preset.ID,
				Label:      label,
				DurationMS: preset.DurationMS,
			})
		}
	}
}

// InvalidateTransitionsCache clears the cached transitions so the next read re-probes.
func InvalidateTransitionsCache() {
	transitionCatalogMu.Lock()
	cachedTransitions = nil
	transitionCatalogMu.Unlock()
}

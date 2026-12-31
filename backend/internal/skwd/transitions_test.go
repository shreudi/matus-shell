package skwd

import (
	"sync"
	"testing"
)

func TestCanonicalFamilies(t *testing.T) {
	families := CanonicalFamilies()
	if len(families) != 7 {
		t.Fatalf("expected 7 canonical families, got %d", len(families))
	}

	expectedKeys := map[string]string{
		"random": "Random",
		"fade":   "Fade",
		"wipe":   "Wipe",
		"warp":   "Warp",
		"break":  "Break up",
		"sand":   "Sand",
		"studio": "Studio",
	}

	totalShaders := 0
	foundKeys := make(map[string]bool)
	for _, f := range families {
		foundKeys[f.Key] = true
		expectedLabel, ok := expectedKeys[f.Key]
		if !ok {
			t.Errorf("unexpected family key: %s", f.Key)
		}
		if f.Label != expectedLabel {
			t.Errorf("family %s: expected label %s, got %s", f.Key, expectedLabel, f.Label)
		}
		if len(f.Shaders) == 0 {
			t.Errorf("family %s has no shaders", f.Key)
		}
		totalShaders += len(f.Shaders)

		for _, s := range f.Shaders {
			if s.ID == "" {
				t.Errorf("family %s has shader with empty ID", f.Key)
			}
			if s.Label == "" {
				t.Errorf("family %s has shader %s with empty label", f.Key, s.ID)
			}
		}
	}

	for k := range expectedKeys {
		if !foundKeys[k] {
			t.Errorf("missing expected family: %s", k)
		}
	}

	if totalShaders < 47 {
		t.Errorf("expected at least 47 shaders across all families, got %d", totalShaders)
	}

	wantStudio := map[string]uint64{
		"cloudburst":  3600,
		"rain-window": 3000,
	}
	for _, f := range families {
		if f.Key != "studio" {
			continue
		}
		foundStudio := make(map[string]uint64, len(f.Shaders))
		for _, s := range f.Shaders {
			foundStudio[s.ID] = s.DurationMS
		}
		for id, wantDur := range wantStudio {
			gotDur, ok := foundStudio[id]
			if !ok {
				t.Errorf("studio family missing %q", id)
			} else if gotDur != wantDur {
				t.Errorf("studio shader %q duration = %d, want %d", id, gotDur, wantDur)
			}
		}
	}
}

func TestFormatShaderLabel(t *testing.T) {
	tests := []struct {
		input    string
		expected string
	}{
		{"crossfade", "Crossfade"},
		{"zoom-blur-pull", "Zoom Blur Pull"},
		{"sand-galaxy", "Sand Galaxy"},
		{"photo-cutout", "Photo Cutout"},
		{"paper-heart", "Paper Heart"},
		{"glitch-displace", "Glitch Displace"},
		{"random", "Random"},
	}

	for _, tc := range tests {
		got := FormatShaderLabel(tc.input)
		if got != tc.expected {
			t.Errorf("FormatShaderLabel(%q) = %q, want %q", tc.input, got, tc.expected)
		}
	}
}

func TestGetTransitionsCatalog(t *testing.T) {
	InvalidateTransitionsCache()
	catalog := GetTransitionsCatalog()
	if len(catalog) != 7 {
		t.Fatalf("expected 7 families in catalog, got %d", len(catalog))
	}

	// Calling again should return cached result
	catalog2 := GetTransitionsCatalog()
	if len(catalog2) != len(catalog) {
		t.Fatalf("cached catalog length mismatch")
	}
}

func TestGetTransitionsCatalog_DefensiveCopy(t *testing.T) {
	InvalidateTransitionsCache()
	c1 := GetTransitionsCatalog()
	if len(c1) == 0 || len(c1[0].Shaders) == 0 {
		t.Fatalf("catalog or first family shaders empty")
	}

	origFamLabel := c1[0].Label
	origShaderLabel := c1[0].Shaders[0].Label
	origShaderCount := len(c1[0].Shaders)

	// Mutate caller's copy
	c1[0].Label = "MUTATED_FAMILY"
	c1[0].Shaders[0].Label = "MUTATED_SHADER"
	c1[0].Shaders = append(c1[0].Shaders, TransitionItem{ID: "injected", Label: "Injected"})

	// Fetch fresh copy from catalog
	c2 := GetTransitionsCatalog()
	if c2[0].Label != origFamLabel {
		t.Errorf("defensive copy failed: family label was mutated in cache: got %q, want %q", c2[0].Label, origFamLabel)
	}
	if c2[0].Shaders[0].Label != origShaderLabel {
		t.Errorf("defensive copy failed: shader label was mutated in cache: got %q, want %q", c2[0].Shaders[0].Label, origShaderLabel)
	}
	if len(c2[0].Shaders) != origShaderCount {
		t.Errorf("defensive copy failed: shader slice length was mutated in cache: got %d, want %d", len(c2[0].Shaders), origShaderCount)
	}
}

func TestGetTransitionsCatalog_Concurrency(t *testing.T) {
	InvalidateTransitionsCache()

	const goroutines = 30
	const iterations = 50

	var wg sync.WaitGroup
	wg.Add(goroutines)

	for g := 0; g < goroutines; g++ {
		go func(id int) {
			defer wg.Done()
			for i := 0; i < iterations; i++ {
				if id == 0 && i%10 == 0 {
					InvalidateTransitionsCache()
				}
				cat := GetTransitionsCatalog()
				if len(cat) != 7 {
					t.Errorf("goroutine %d iteration %d got %d families", id, i, len(cat))
					return
				}
			}
		}(g)
	}

	wg.Wait()
}

func TestProbePaperPresets(t *testing.T) {
	// Guard against empty or nil families
	probePaperPresets(nil)
	probePaperPresets([]TransitionFamily{})
	applyPaperPresets(nil, []byte(`[]`))
	applyPaperPresets([]TransitionFamily{}, []byte(`[]`))

	// Test malformed JSON does not corrupt catalog
	corrupted := CanonicalFamilies()
	origShaderCount := len(corrupted[0].Shaders)
	applyPaperPresets(corrupted, []byte("{bad-json"))
	if len(corrupted[0].Shaders) != origShaderCount {
		t.Errorf("malformed JSON altered catalog")
	}

	// Test that preset without duration_ms does not erase canonical duration
	freshFamilies := CanonicalFamilies()
	applyPaperPresets(freshFamilies, []byte(`[{"id": "photo-cutout", "label": "Preserved Duration"}]`))
	for _, s := range freshFamilies[6].Shaders {
		if s.ID == "photo-cutout" {
			if s.DurationMS != 3400 {
				t.Errorf("expected canonical duration 3400 to be preserved when preset omits duration_ms, got %d", s.DurationMS)
			}
			if s.Label != "Preserved Duration" {
				t.Errorf("expected label 'Preserved Duration', got %q", s.Label)
			}
		}
	}

	// Test updating existing preset in studio family and adding new preset
	families := CanonicalFamilies()
	testJSON := []byte(`[
		{"id": "photo-cutout", "label": "Custom Photo Cutout", "duration_ms": 9999},
		{"id": "new-studio-effect", "label": "New Studio Effect", "duration_ms": 1500}
	]`)

	applyPaperPresets(families, testJSON)

	var studioFam *TransitionFamily
	for i := range families {
		if families[i].Key == "studio" {
			studioFam = &families[i]
			break
		}
	}
	if studioFam == nil {
		t.Fatalf("studio family not found in canonical families")
	}

	var foundUpdated, foundNew bool
	for _, s := range studioFam.Shaders {
		if s.ID == "photo-cutout" {
			foundUpdated = true
			if s.Label != "Custom Photo Cutout" {
				t.Errorf("expected updated label 'Custom Photo Cutout', got %q", s.Label)
			}
			if s.DurationMS != 9999 {
				t.Errorf("expected updated duration 9999, got %d", s.DurationMS)
			}
		}
		if s.ID == "new-studio-effect" {
			foundNew = true
			if s.Label != "New Studio Effect" {
				t.Errorf("expected label 'New Studio Effect', got %q", s.Label)
			}
			if s.DurationMS != 1500 {
				t.Errorf("expected duration 1500, got %d", s.DurationMS)
			}
		}
	}

	if !foundUpdated {
		t.Errorf("updated preset 'photo-cutout' not found in studio family")
	}
	if !foundNew {
		t.Errorf("new preset 'new-studio-effect' not found in studio family")
	}

	// Test fallback when studio family is absent
	noStudioFamilies := []TransitionFamily{
		{Key: "other", Label: "Other", Shaders: []TransitionItem{}},
	}
	applyPaperPresets(noStudioFamilies, []byte(`[{"id": "fallback-test", "duration_ms": 2000}]`))
	if len(noStudioFamilies[0].Shaders) != 1 || noStudioFamilies[0].Shaders[0].ID != "fallback-test" {
		t.Errorf("expected preset to append to first family when studio is absent")
	}
}

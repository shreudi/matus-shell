package icontheme

import "strings"

const maxInheritDepth = 8

// Resolve walks themeID and its Inherits chain (up to 8 levels) returning a map
// of icon stem (and lowercase stem) to absolute file path.
func (s *Service) Resolve(themeID string) map[string]string {
	merged := make(map[string]string)
	visited := make(map[string]struct{})
	queue := []string{strings.TrimSpace(themeID)}

	for len(queue) > 0 && len(visited) < maxInheritDepth {
		tid := queue[0]
		queue = queue[1:]
		if tid == "" {
			continue
		}
		if _, seen := visited[tid]; seen {
			continue
		}
		if _, skip := skipThemes[strings.ToLower(tid)]; skip {
			continue
		}
		visited[tid] = struct{}{}

		folder := s.findThemeFolder(tid)
		if folder == "" {
			continue
		}
		meta := readThemeMeta(folder, true)
		if meta == nil {
			continue
		}
		icons, _ := indexThemeIcons(folder, meta, true)
		for k, v := range icons {
			if _, exists := merged[k]; !exists {
				merged[k] = v
			}
		}
		for _, parent := range meta.inherits {
			if _, seen := visited[parent]; seen {
				continue
			}
			if _, skip := skipThemes[strings.ToLower(parent)]; skip {
				continue
			}
			queue = append(queue, parent)
		}
	}

	return merged
}

// ResolveVariant resolves the dark/light sibling of themeID if installed.
// An empty themeID falls back to Papirus-Dark / Papirus-Light when installed,
// otherwise the detected system icon theme.
func (s *Service) ResolveVariant(themeID string, isDark bool) string {
	themeID = strings.TrimSpace(themeID)
	if themeID == "" {
		candidate := "Papirus-Light"
		if isDark {
			candidate = "Papirus-Dark"
		}
		if s.findThemeFolder(candidate) != "" {
			return candidate
		}
		if sys := s.detectSystemTheme(); sys != "" {
			return s.ResolveVariant(sys, isDark)
		}
		return candidate
	}

	type suffixPair struct {
		dark  string
		light string
	}
	pairs := []suffixPair{
		{dark: "-Dark", light: "-Light"},
		{dark: "-dark", light: "-light"},
	}

	for _, p := range pairs {
		if strings.HasSuffix(themeID, p.dark) {
			if isDark {
				return themeID
			}
			candidate := strings.TrimSuffix(themeID, p.dark) + p.light
			if s.findThemeFolder(candidate) != "" {
				return candidate
			}
			return themeID
		}
		if strings.HasSuffix(themeID, p.light) {
			if !isDark {
				return themeID
			}
			candidate := strings.TrimSuffix(themeID, p.light) + p.dark
			if s.findThemeFolder(candidate) != "" {
				return candidate
			}
			return themeID
		}
	}

	return themeID
}

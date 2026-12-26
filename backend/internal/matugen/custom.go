package matugen

import (
	"context"
	"embed"
	"encoding/json"
	"fmt"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"time"

	"matus/internal/logger"
)

//go:embed presets/*.json
var embeddedPresets embed.FS

// builtinPresetOrder controls display ordering for bundled custom palettes.
var builtinPresetOrder = []string{
	"tokyo-night",
	"gruvbox",
	"catppuccin-mocha",
	"catppuccin-macchiato",
	"catppuccin-frappe",
	"catppuccin-latte",
	"nord",
	"rose-pine",
	"dracula",
	"kanagawa",
	"everforest",
	"one-dark",
	"solarized",
	"oxocarbon",
	"monokai-pro",
	"amber-crt",
	"angel",
	"ayu",
	"bauhaus",
	"better-monochrome",
	"better-monochrome-darker",
	"blueprint",
	"braun",
	"cobalt2",
	"cursor",
	"flexoki",
	"game-boy",
	"github",
	"gruber-darker",
	"gruvbox-hard",
	"gruvbox-material",
	"gruvbox-soft",
	"hazard",
	"kodak",
	"legal-pad",
	"material-ocean",
	"matrix",
	"melange",
	"mercury",
	"nothing-os",
	"open-code",
	"orng",
	"osaka-jade",
	"poimandres",
	"sakura",
	"samurai",
	"synthwave84",
	"teenage-engineering",
	"thinkpad",
	"vercel",
	"vesper",
	"zen-burn",
	"zen-garden",
}

type customThemeFile struct {
	ID          string                       `json:"id"`
	Name        string                       `json:"name"`
	Description string                       `json:"description"`
	Colors      map[string]map[string]string `json:"colors"`
	Base16      map[string]map[string]string `json:"base16"`
}

type customTheme struct {
	ID          string
	Name        string
	Description string
	UserDefined bool
	Dark        map[string]string
	Light       map[string]string
	Base16Dark  map[string]string
	Base16Light map[string]string
}

func (t *customTheme) info() CustomSchemeInfo {
	var swatch CustomSchemeSwatch
	if len(t.Dark) > 0 {
		swatch.Dark = swatchTriple(t.Dark)
	}
	if len(t.Light) > 0 {
		swatch.Light = swatchTriple(t.Light)
	}
	return CustomSchemeInfo{
		ID:          t.ID,
		Name:        t.Name,
		Description: t.Description,
		HasDark:     len(t.Dark) > 0,
		HasLight:    len(t.Light) > 0,
		UserDefined: t.UserDefined,
		Swatch:      swatch,
	}
}

func swatchTriple(roles map[string]string) []string {
	p := roles["primary"]
	c := roles["primary_container"]
	s := roles["surface_container"]
	if s == "" {
		s = roles["surface"]
	}
	if p == "" || c == "" || s == "" {
		return nil
	}
	return []string{p, c, s}
}

func titleFromID(id string) string {
	parts := strings.FieldsFunc(id, func(r rune) bool {
		return r == '-' || r == '_' || r == ' '
	})
	for i, p := range parts {
		if len(p) > 0 {
			parts[i] = strings.ToUpper(p[:1]) + p[1:]
		}
	}
	if len(parts) == 0 {
		return id
	}
	return strings.Join(parts, " ")
}

func isLightHex(hexStr string) bool {
	if !hexColorRegex.MatchString(hexStr) {
		return false
	}
	r, err1 := strconv.ParseUint(hexStr[1:3], 16, 8)
	g, err2 := strconv.ParseUint(hexStr[3:5], 16, 8)
	b, err3 := strconv.ParseUint(hexStr[5:7], 16, 8)
	if err1 != nil || err2 != nil || err3 != nil {
		return false
	}
	// Perceived luminance (Rec. 601)
	luma := 0.299*float64(r) + 0.587*float64(g) + 0.114*float64(b)
	return luma >= 128.0
}

func cleanRoleMap(in map[string]string) map[string]string {
	if len(in) == 0 {
		return nil
	}
	out := make(map[string]string, len(in))
	for k, v := range in {
		v = strings.TrimSpace(v)
		if hexColorRegex.MatchString(v) {
			out[k] = strings.ToLower(v)
		}
	}
	if len(out) == 0 {
		return nil
	}
	return out
}

// parseCustomThemeJSON parses either Matushell's structured dual-mode schema
// or a flat Material 3 role JSON drop-in theme.
func parseCustomThemeJSON(fallbackID string, data []byte, userDefined bool) (*customTheme, error) {
	var structured customThemeFile
	if err := json.Unmarshal(data, &structured); err == nil && len(structured.Colors) > 0 {
		dark := cleanRoleMap(structured.Colors["dark"])
		light := cleanRoleMap(structured.Colors["light"])
		if len(dark) == 0 && len(light) == 0 {
			return nil, fmt.Errorf("theme %q has no valid dark or light colors", fallbackID)
		}
		id := strings.TrimSpace(structured.ID)
		if id == "" {
			id = fallbackID
		}
		name := strings.TrimSpace(structured.Name)
		if name == "" {
			name = titleFromID(id)
		}
		return &customTheme{
			ID:          id,
			Name:        name,
			Description: strings.TrimSpace(structured.Description),
			UserDefined: userDefined,
			Dark:        dark,
			Light:       light,
			Base16Dark:  cleanRoleMap(structured.Base16["dark"]),
			Base16Light: cleanRoleMap(structured.Base16["light"]),
		}, nil
	}

	// Fallback: flat key->hex Material 3 JSON.
	var flat map[string]any
	if err := json.Unmarshal(data, &flat); err != nil {
		return nil, fmt.Errorf("invalid theme JSON %q: %w", fallbackID, err)
	}
	roles := make(map[string]string, len(flat))
	for k, v := range flat {
		if str, ok := v.(string); ok && hexColorRegex.MatchString(strings.TrimSpace(str)) {
			roles[k] = strings.ToLower(strings.TrimSpace(str))
		}
	}
	if roles["background"] == "" && roles["surface"] == "" {
		return nil, fmt.Errorf("flat theme %q missing background/surface color", fallbackID)
	}
	if roles["background"] == "" {
		roles["background"] = roles["surface"]
	}
	if roles["surface"] == "" {
		roles["surface"] = roles["background"]
	}
	if roles["source_color"] == "" && roles["primary"] != "" {
		roles["source_color"] = roles["primary"]
	}

	theme := &customTheme{
		ID:          fallbackID,
		Name:        titleFromID(fallbackID),
		Description: "Custom theme",
		UserDefined: userDefined,
	}
	if isLightHex(roles["background"]) {
		theme.Light = roles
	} else {
		theme.Dark = roles
	}
	return theme, nil
}

func loadCustomThemesFromFS(fsys fs.FS, dir string, isUser bool, themes map[string]*customTheme) {
	entries, err := fs.ReadDir(fsys, dir)
	if err != nil {
		if !isUser {
			logger.Errorf("Matugen", "Failed to read embedded presets: %v", err)
		}
		return
	}

	kind := "embedded preset"
	if isUser {
		kind = "user theme"
	}

	for _, entry := range entries {
		if entry.IsDir() || !strings.HasSuffix(entry.Name(), ".json") {
			continue
		}
		fallbackID := strings.TrimSuffix(entry.Name(), ".json")
		filePath := entry.Name()
		if dir != "." && dir != "" {
			filePath = dir + "/" + entry.Name()
		}
		data, err := fs.ReadFile(fsys, filePath)
		if err != nil {
			logger.Warnf("Matugen", "Failed to read %s %s: %v", kind, entry.Name(), err)
			continue
		}
		theme, err := parseCustomThemeJSON(fallbackID, data, isUser)
		if err != nil {
			logger.Warnf("Matugen", "Skipping invalid %s %s: %v", kind, entry.Name(), err)
			continue
		}
		themes[theme.ID] = theme
	}
}

func (s *Service) loadCustomThemes() (map[string]*customTheme, []string) {
	themes := make(map[string]*customTheme)

	// 1. Load embedded presets.
	loadCustomThemesFromFS(embeddedPresets, "presets", false, themes)

	// 2. Merge user drop-in themes from ~/.config/matushell/themes/*.json.
	if s.themesDir != "" {
		loadCustomThemesFromFS(os.DirFS(s.themesDir), ".", true, themes)
	}

	// 3. Build deterministic order: curated built-ins, any remaining built-ins, then user drop-ins.
	seen := make(map[string]bool, len(themes))
	order := make([]string, 0, len(themes))
	for _, id := range builtinPresetOrder {
		if _, ok := themes[id]; ok {
			order = append(order, id)
			seen[id] = true
		}
	}
	var extra []string
	for id := range themes {
		if !seen[id] {
			extra = append(extra, id)
		}
	}
	sort.Strings(extra)
	order = append(order, extra...)

	return themes, order
}

// ListCustomSchemes scans embedded presets and user drop-in themes and returns summary info.
func (s *Service) ListCustomSchemes() []CustomSchemeInfo {
	themes, order := s.loadCustomThemes()
	out := make([]CustomSchemeInfo, 0, len(order))
	for _, id := range order {
		out = append(out, themes[id].info())
	}
	return out
}

type matugenColorLeaf struct {
	Color string `json:"color"`
}

type matugenInputDoc struct {
	Image  string                                 `json:"image"`
	Colors map[string]map[string]matugenColorLeaf `json:"colors"`
	Base16 map[string]map[string]matugenColorLeaf `json:"base16,omitempty"`
}

// materializeMatugenInput builds a matugen 4.x `--import-json` override document
// with `default` explicitly populated from the resolved dark/light mode, lowercase
// base16 keys (`base00`..`base0f`), and `image` for external templates.
func materializeMatugenInput(theme *customTheme, requestedMode string, imagePath string) ([]byte, string, string, error) {
	mode := strings.ToLower(strings.TrimSpace(requestedMode))
	if mode != "light" && mode != "dark" {
		if len(theme.Dark) > 0 {
			mode = "dark"
		} else {
			mode = "light"
		}
	}
	if mode == "dark" && len(theme.Dark) == 0 {
		mode = "light"
	} else if mode == "light" && len(theme.Light) == 0 {
		mode = "dark"
	}

	activeRoles := theme.Dark
	if mode == "light" {
		activeRoles = theme.Light
	}
	if len(activeRoles) == 0 {
		return nil, "", "", fmt.Errorf("custom theme %q has no colors for mode %q", theme.ID, mode)
	}

	seedHex := activeRoles["source_color"]
	if seedHex == "" {
		seedHex = activeRoles["primary"]
	}
	if seedHex == "" {
		seedHex = activeRoles["background"]
	}

	doc := matugenInputDoc{
		Image:  imagePath,
		Colors: buildMatugenLeafMap(theme.Dark, theme.Light, mode, false),
	}

	// Optional base16 mapping (matugen expects lowercase base00..base0f).
	if len(theme.Base16Dark) > 0 || len(theme.Base16Light) > 0 {
		doc.Base16 = buildMatugenLeafMap(theme.Base16Dark, theme.Base16Light, mode, true)
	}

	data, err := json.Marshal(doc)
	if err != nil {
		return nil, "", "", err
	}
	return data, mode, seedHex, nil
}

func buildMatugenLeafMap(darkMap, lightMap map[string]string, mode string, lowercaseKeys bool) map[string]map[string]matugenColorLeaf {
	indexMap := func(src map[string]string) map[string]string {
		if !lowercaseKeys {
			return src
		}
		dst := make(map[string]string, len(src))
		for k, v := range src {
			dst[strings.ToLower(k)] = v
		}
		return dst
	}

	darkIdx := indexMap(darkMap)
	lightIdx := indexMap(lightMap)

	keys := make(map[string]struct{}, len(darkIdx)+len(lightIdx))
	for k := range darkIdx {
		keys[k] = struct{}{}
	}
	for k := range lightIdx {
		keys[k] = struct{}{}
	}

	out := make(map[string]map[string]matugenColorLeaf, len(keys))
	for key := range keys {
		darkHex := darkIdx[key]
		lightHex := lightIdx[key]
		if darkHex == "" {
			darkHex = lightHex
		}
		if lightHex == "" {
			lightHex = darkHex
		}
		defHex := darkHex
		if mode == "light" {
			defHex = lightHex
		}
		out[key] = map[string]matugenColorLeaf{
			"dark":    {Color: darkHex},
			"light":   {Color: lightHex},
			"default": {Color: defHex},
		}
	}
	return out
}

// recolorCustom applies a custom colour palette via `matugen color hex --import-json`
// so matugen provides full native template context (`is_dark_mode`, `mode`, `palettes`)
// while overriding `colors`, `base16`, and `image` from the custom palette.
func (s *Service) recolorCustom(req RecolorRequest) error {
	schemeID := strings.TrimSpace(req.CustomScheme)
	if schemeID == "" {
		schemeID = builtinPresetOrder[0]
	}

	themes, _ := s.loadCustomThemes()
	theme, ok := themes[schemeID]
	if !ok {
		for id, candidate := range themes {
			if strings.EqualFold(id, schemeID) {
				theme = candidate
				ok = true
				break
			}
		}
	}
	if !ok {
		return fmt.Errorf("unknown custom colour scheme %q", schemeID)
	}

	requestedMode := req.Mode
	if req.Oled {
		if len(theme.Dark) == 0 {
			return fmt.Errorf("custom colour scheme %q is light-only and incompatible with OLED mode", schemeID)
		}
		requestedMode = "dark"
	}

	imagePath := CleanPath(req.Path)
	payload, resolvedMode, seedHex, err := materializeMatugenInput(theme, requestedMode, imagePath)
	if err != nil {
		return err
	}

	if err := func() error {
		s.recolorMu.Lock()
		defer s.recolorMu.Unlock()

		if err := writeAtomicBytes(s.customInputPath, payload); err != nil {
			return fmt.Errorf("failed to write custom matugen input: %w", err)
		}

		args := []string{"color", "hex", seedHex,
			"-m", resolvedMode,
			"--import-json", s.customInputPath,
			"-j", "hex",
			"--old-json-output",
			"-q",
		}
		if req.Oled {
			args = append(args, "--import-json-string", oledImportJSON)
		}

		ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
		defer cancel()
		cmd := exec.CommandContext(ctx, "matugen", args...)

		out, err := combinedOutputCapped(cmd)
		if err != nil {
			return fmt.Errorf("matugen custom execution failed: %w (%s)", err, string(out))
		}

		palette, err := s.parseMatugenRaw(out)
		if err != nil {
			return fmt.Errorf("failed to parse custom palette output: %w", err)
		}

		if err := writeAtomicJSON(s.colorsPath, palette); err != nil {
			return fmt.Errorf("failed to write palette file: %w", err)
		}
		return nil
	}(); err != nil {
		return err
	}

	logger.Infof("Matugen", "Custom recolor completed: %s (mode: %s, oled: %v)", theme.ID, resolvedMode, req.Oled)

	if s.srv != nil {
		s.srv.Broadcast("recolor_done", map[string]any{
			"source":       "custom",
			"customScheme": theme.ID,
			"mode":         resolvedMode,
			"success":      true,
		})
	}

	return nil
}

func writeAtomicBytes(filePath string, data []byte) error {
	dir := filepath.Dir(filePath)
	_ = os.MkdirAll(dir, 0755)

	tmp := fmt.Sprintf("%s.tmp.%d.%d", filePath, os.Getpid(), time.Now().UnixNano())
	if err := os.WriteFile(tmp, data, 0644); err != nil {
		return err
	}

	return os.Rename(tmp, filePath)
}

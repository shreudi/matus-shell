package input

import (
	"bufio"
	"os"
	"sort"
	"strings"
)

var defaultXkbRulesPaths = []string{
	"/usr/share/X11/xkb/rules/evdev.lst",
	"/usr/share/X11/xkb/rules/base.lst",
}

// ParseXkbLayouts parses the `! layout` section of an XKB rules .lst file into
// a sorted slice of base keyboard layouts.
func ParseXkbLayouts(content string) []XkbLayout {
	seen := make(map[string]struct{})
	out := make([]XkbLayout, 0)
	inLayout := false

	scanner := bufio.NewScanner(strings.NewReader(content))
	for scanner.Scan() {
		raw := scanner.Text()
		trimmed := strings.TrimSpace(raw)
		if strings.HasPrefix(trimmed, "!") {
			if trimmed == "! layout" {
				inLayout = true
				continue
			}
			if inLayout {
				break
			}
			continue
		}
		if !inLayout || trimmed == "" {
			continue
		}
		fields := strings.Fields(trimmed)
		if len(fields) < 2 {
			continue
		}
		code := fields[0]
		if _, dup := seen[code]; dup {
			continue
		}
		seen[code] = struct{}{}
		name := strings.TrimSpace(strings.TrimPrefix(trimmed, code))
		out = append(out, XkbLayout{
			Code: code,
			Name: name,
		})
	}

	sort.Slice(out, func(i, j int) bool {
		li := strings.ToLower(out[i].Name)
		lj := strings.ToLower(out[j].Name)
		if li != lj {
			return li < lj
		}
		return out[i].Code < out[j].Code
	})
	return out
}

// ListXkbLayouts reads the first readable XKB rules .lst file from paths.
func ListXkbLayouts(paths []string) ([]XkbLayout, error) {
	var lastErr error
	for _, p := range paths {
		data, err := os.ReadFile(p)
		if err != nil {
			lastErr = err
			continue
		}
		return ParseXkbLayouts(string(data)), nil
	}
	return []XkbLayout{}, lastErr
}

// ExtractSwitchOption returns the first grp:* option from kb_options, or "".
func ExtractSwitchOption(kbOptions string) string {
	for _, part := range strings.Split(kbOptions, ",") {
		opt := strings.TrimSpace(part)
		if strings.HasPrefix(opt, "grp:") {
			return opt
		}
	}
	return ""
}

// MergeSwitchOption replaces any grp:* entry in existingOpts with newSwitch
// while preserving all non-grp: options in order.
func MergeSwitchOption(existingOpts, newSwitch string) string {
	var kept []string
	for _, part := range strings.Split(existingOpts, ",") {
		opt := strings.TrimSpace(part)
		if opt == "" || strings.HasPrefix(opt, "grp:") {
			continue
		}
		kept = append(kept, opt)
	}
	if sw := strings.TrimSpace(newSwitch); sw != "" {
		kept = append(kept, sw)
	}
	return strings.Join(kept, ",")
}

// parseLayoutList splits a comma-separated kb_layout string into trimmed codes.
func parseLayoutList(raw string) []string {
	var out []string
	for _, part := range strings.Split(raw, ",") {
		code := strings.TrimSpace(part)
		if code != "" {
			out = append(out, code)
		}
	}
	if len(out) == 0 {
		return []string{"us"}
	}
	return out
}

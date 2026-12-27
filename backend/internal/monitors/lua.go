package monitors

import (
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
)

var (
	monitorEntryRe = regexp.MustCompile(`\["((?:\\.|[^"\\])*)"\]\s*=\s*\{([^}]*)\}`)
	luaFieldStrRe  = regexp.MustCompile(`([a-zA-Z_][a-zA-Z0-9_]*)\s*=\s*"((?:\\.|[^"\\])*)"`)
	luaFieldBoolRe = regexp.MustCompile(`([a-zA-Z_][a-zA-Z0-9_]*)\s*=\s*(true|false)`)
	luaFieldNumRe  = regexp.MustCompile(`([a-zA-Z_][a-zA-Z0-9_]*)\s*=\s*(-?\d+(?:\.\d+)?)`)
)

func defaultOverridePath() string {
	home, err := os.UserHomeDir()
	if err != nil {
		return ""
	}
	return filepath.Join(home, ".config", "matushell", "hypr", "shell-override.lua")
}

func quoteLua(s string) string {
	var b strings.Builder
	b.Grow(len(s) + 2)
	b.WriteByte('"')
	for _, r := range s {
		switch {
		case r == '\\':
			b.WriteString(`\\`)
		case r == '"':
			b.WriteString(`\"`)
		case r < 0x20:
			b.WriteByte(' ')
		default:
			b.WriteRune(r)
		}
	}
	b.WriteByte('"')
	return b.String()
}

var luaUnescaper = strings.NewReplacer(`\\`, `\`, `\"`, `"`)

func unquoteLua(s string) string {
	return luaUnescaper.Replace(s)
}

func formatLuaFloat(v float64) string {
	return strconv.FormatFloat(v, 'f', -1, 64)
}

func formatSpecTable(name string, s MonitorSpec, multiline bool) string {
	sep := ", "
	indent := ""
	end := " }"
	start := "{ "
	if multiline {
		sep = ",\n"
		indent = "            "
		end = "\n        }"
		start = "{\n"
	}

	outName := s.Output
	if outName == "" {
		outName = name
	}

	fields := make([]string, 0, 12)
	add := func(k, v string) {
		fields = append(fields, indent+k+" = "+v)
	}

	add("output", quoteLua(outName))
	if s.Mode != "" {
		add("mode", quoteLua(s.Mode))
	}
	if s.Position != "" {
		add("position", quoteLua(s.Position))
	}
	if s.Scale != nil {
		add("scale", formatLuaFloat(round6(*s.Scale)))
	}
	if s.Transform != nil {
		add("transform", strconv.Itoa(*s.Transform))
	}
	if s.Disabled != nil {
		add("disabled", strconv.FormatBool(*s.Disabled))
	}
	if s.Mirror != nil {
		add("mirror", quoteLua(*s.Mirror))
	}
	if s.Vrr != nil {
		add("vrr", strconv.Itoa(*s.Vrr))
	}
	if s.Bitdepth != nil {
		add("bitdepth", strconv.Itoa(*s.Bitdepth))
	}
	if s.CM != "" {
		add("cm", quoteLua(s.CM))
	}
	if s.SdrBrightness != nil {
		add("sdrbrightness", formatLuaFloat(round2(*s.SdrBrightness)))
	}
	if s.SdrSaturation != nil {
		add("sdrsaturation", formatLuaFloat(round2(*s.SdrSaturation)))
	}

	if multiline {
		return start + strings.Join(fields, sep) + "," + end
	}
	return start + strings.Join(fields, sep) + end
}

// SerializeOverrideLua renders the shell-override.lua file contents for the
// given connector-keyed monitor overrides.
func SerializeOverrideLua(monitors map[string]MonitorSpec) string {
	var b strings.Builder
	b.WriteString("-- Shell-managed Hyprland overrides written by matus.\n")
	b.WriteString("-- Loaded after hyprland.lua so Hub settings take precedence.\n")
	b.WriteString("local M = {\n")
	if len(monitors) == 0 {
		b.WriteString("    monitors = {},\n")
	} else {
		keys := make([]string, 0, len(monitors))
		for k := range monitors {
			keys = append(keys, k)
		}
		sort.Strings(keys)

		b.WriteString("    monitors = {\n")
		for _, k := range keys {
			b.WriteString("        [")
			b.WriteString(quoteLua(k))
			b.WriteString("] = ")
			b.WriteString(formatSpecTable(k, monitors[k], true))
			b.WriteString(",\n")
		}
		b.WriteString("    },\n")
	}
	b.WriteString("}\n\n")
	b.WriteString("for _, mon in pairs(M.monitors) do\n")
	b.WriteString("    hl.monitor(mon)\n")
	b.WriteString("end\n\n")
	b.WriteString("return M\n")
	return b.String()
}

// ParseOverrideLua extracts connector-keyed monitor overrides from a
// shell-override.lua file produced by SerializeOverrideLua.
func ParseOverrideLua(content string) map[string]MonitorSpec {
	out := make(map[string]MonitorSpec)
	idx := strings.Index(content, "monitors")
	if idx == -1 {
		return out
	}
	section := content[idx:]
	matches := monitorEntryRe.FindAllStringSubmatch(section, -1)
	for _, match := range matches {
		key := unquoteLua(match[1])
		body := match[2]
		spec := MonitorSpec{Output: key}

		for _, sm := range luaFieldStrRe.FindAllStringSubmatch(body, -1) {
			val := unquoteLua(sm[2])
			switch sm[1] {
			case "output":
				spec.Output = val
			case "mode":
				spec.Mode = val
			case "position":
				spec.Position = val
			case "mirror":
				v := val
				spec.Mirror = &v
			case "cm":
				spec.CM = val
			}
		}
		for _, bm := range luaFieldBoolRe.FindAllStringSubmatch(body, -1) {
			val := bm[2] == "true"
			if bm[1] == "disabled" {
				v := val
				spec.Disabled = &v
			}
		}
		for _, nm := range luaFieldNumRe.FindAllStringSubmatch(body, -1) {
			raw := nm[2]
			switch nm[1] {
			case "scale":
				if f, err := strconv.ParseFloat(raw, 64); err == nil {
					spec.Scale = &f
				}
			case "transform":
				if n, err := strconv.Atoi(raw); err == nil {
					spec.Transform = &n
				}
			case "vrr":
				if n, err := strconv.Atoi(raw); err == nil {
					spec.Vrr = &n
				}
			case "bitdepth":
				if n, err := strconv.Atoi(raw); err == nil {
					spec.Bitdepth = &n
				}
			case "sdrbrightness":
				if f, err := strconv.ParseFloat(raw, 64); err == nil {
					spec.SdrBrightness = &f
				}
			case "sdrsaturation":
				if f, err := strconv.ParseFloat(raw, 64); err == nil {
					spec.SdrSaturation = &f
				}
			}
		}

		out[key] = spec
	}
	return out
}

// BuildEvalScript generates a Hyprland Lua eval script applying all specs live.
func BuildEvalScript(specs map[string]MonitorSpec) string {
	keys := make([]string, 0, len(specs))
	for k := range specs {
		keys = append(keys, k)
	}
	sort.Strings(keys)

	parts := make([]string, 0, len(keys))
	for _, k := range keys {
		s := cloneSpec(specs[k])
		s.Output = k
		// Explicitly reset disabled/mirror so re-enabling or unmirroring takes effect live.
		if s.Disabled == nil {
			f := false
			s.Disabled = &f
		}
		if s.Mirror == nil {
			empty := ""
			s.Mirror = &empty
		}
		parts = append(parts, "hl.monitor("+formatSpecTable(k, s, false)+")")
	}
	return strings.Join(parts, " ")
}

func readOverrides(path string) (map[string]MonitorSpec, error) {
	if path == "" {
		return map[string]MonitorSpec{}, nil
	}
	data, err := os.ReadFile(path)
	if err != nil {
		if os.IsNotExist(err) {
			return map[string]MonitorSpec{}, nil
		}
		return nil, err
	}
	return ParseOverrideLua(string(data)), nil
}

func writeAtomic(path string, content string) error {
	if path == "" {
		return fmt.Errorf("override path is empty")
	}
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return fmt.Errorf("mkdir %s: %w", dir, err)
	}
	tmp, err := os.CreateTemp(dir, ".shell-override-*.lua.tmp")
	if err != nil {
		return fmt.Errorf("create temp override file: %w", err)
	}
	tmpName := tmp.Name()
	success := false
	defer func() {
		if !success {
			_ = os.Remove(tmpName)
		}
	}()

	if _, err := tmp.WriteString(content); err != nil {
		_ = tmp.Close()
		return fmt.Errorf("write temp override file: %w", err)
	}
	if err := tmp.Chmod(0o644); err != nil {
		_ = tmp.Close()
		return fmt.Errorf("chmod temp override file: %w", err)
	}
	if err := tmp.Close(); err != nil {
		return fmt.Errorf("close temp override file: %w", err)
	}
	if err := os.Rename(tmpName, path); err != nil {
		return fmt.Errorf("rename temp override file: %w", err)
	}
	success = true
	return nil
}

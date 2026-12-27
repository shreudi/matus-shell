package hyproverride

import (
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"sync"
)

var (
	fileMu sync.Mutex

	luaFieldStrRe  = regexp.MustCompile(`(?:\["([^"]+)"\]|([a-zA-Z_][a-zA-Z0-9_]*))\s*=\s*"((?:\\.|[^"\\])*)"`)
	luaFieldBoolRe = regexp.MustCompile(`(?:\["([^"]+)"\]|([a-zA-Z_][a-zA-Z0-9_]*))\s*=\s*(true|false)`)
	luaFieldNumRe  = regexp.MustCompile(`(?:\["([^"]+)"\]|([a-zA-Z_][a-zA-Z0-9_]*))\s*=\s*(-?\d+(?:\.\d+)?)`)

	luaUnescaper = strings.NewReplacer(`\\`, `\`, `\"`, `"`)
)

// DefaultPath returns the canonical shell-override.lua path.
func DefaultPath() string {
	home, err := os.UserHomeDir()
	if err != nil {
		return ""
	}
	return filepath.Join(home, ".config", "matushell", "hypr", "shell-override.lua")
}

// QuoteLua encodes s as a double-quoted Lua string literal.
func QuoteLua(s string) string {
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

// UnquoteLua decodes backslash escapes inside a double-quoted Lua string body.
func UnquoteLua(s string) string {
	return luaUnescaper.Replace(s)
}

func formatLuaFloat(v float64) string {
	return strconv.FormatFloat(v, 'f', -1, 64)
}

func fieldKey(match []string) string {
	if match[1] != "" {
		return match[1]
	}
	return match[2]
}

// FormatMonitorTable formats a single MonitorSpec as a Lua table literal.
func FormatMonitorTable(name string, s MonitorSpec, multiline bool) string {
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

	add("output", QuoteLua(outName))
	if s.Mode != "" {
		add("mode", QuoteLua(s.Mode))
	}
	if s.Position != "" {
		add("position", QuoteLua(s.Position))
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
		add("mirror", QuoteLua(*s.Mirror))
	}
	if s.Vrr != nil {
		add("vrr", strconv.Itoa(*s.Vrr))
	}
	if s.Bitdepth != nil {
		add("bitdepth", strconv.Itoa(*s.Bitdepth))
	}
	if s.CM != "" {
		add("cm", QuoteLua(s.CM))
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

func formatTouchpadTable(tp *TouchpadSpec, indent string, multiline bool) string {
	if tp.IsEmpty() {
		return "{}"
	}
	sep := ", "
	fieldIndent := ""
	start := "{ "
	end := " }"
	if multiline {
		sep = ",\n"
		fieldIndent = indent + "    "
		start = "{\n"
		end = "\n" + indent + "}"
	}

	fields := make([]string, 0, 4)
	add := func(k, v string) {
		fields = append(fields, fieldIndent+k+" = "+v)
	}
	if tp.TapToClick != nil {
		add(`["tap-to-click"]`, strconv.FormatBool(*tp.TapToClick))
	}
	if tp.NaturalScroll != nil {
		add("natural_scroll", strconv.FormatBool(*tp.NaturalScroll))
	}
	if tp.DisableWhileTyping != nil {
		add("disable_while_typing", strconv.FormatBool(*tp.DisableWhileTyping))
	}
	if tp.ScrollFactor != nil {
		add("scroll_factor", formatLuaFloat(round2(*tp.ScrollFactor)))
	}

	if multiline {
		return start + strings.Join(fields, sep) + "," + end
	}
	return start + strings.Join(fields, sep) + end
}

func formatInputTable(in InputSpec, indent string, multiline bool) string {
	if in.IsEmpty() {
		return "{}"
	}
	sep := ", "
	fieldIndent := ""
	start := "{ "
	end := " }"
	if multiline {
		sep = ",\n"
		fieldIndent = indent + "    "
		start = "{\n"
		end = "\n" + indent + "}"
	}

	fields := make([]string, 0, 10)
	add := func(k, v string) {
		fields = append(fields, fieldIndent+k+" = "+v)
	}
	if in.Sensitivity != nil {
		add("sensitivity", formatLuaFloat(round2(*in.Sensitivity)))
	}
	if in.AccelProfile != nil && *in.AccelProfile != "" {
		add("accel_profile", QuoteLua(*in.AccelProfile))
	}
	if in.NaturalScroll != nil {
		add("natural_scroll", strconv.FormatBool(*in.NaturalScroll))
	}
	if in.LeftHanded != nil {
		add("left_handed", strconv.FormatBool(*in.LeftHanded))
	}
	if in.KbLayout != nil {
		add("kb_layout", QuoteLua(*in.KbLayout))
	}
	if in.KbOptions != nil {
		add("kb_options", QuoteLua(*in.KbOptions))
	}
	if in.RepeatDelay != nil {
		add("repeat_delay", strconv.Itoa(*in.RepeatDelay))
	}
	if in.RepeatRate != nil {
		add("repeat_rate", strconv.Itoa(*in.RepeatRate))
	}
	if in.NumlockByDefault != nil {
		add("numlock_by_default", strconv.FormatBool(*in.NumlockByDefault))
	}
	if !in.Touchpad.IsEmpty() {
		add("touchpad", formatTouchpadTable(in.Touchpad, fieldIndent, multiline))
	}

	if multiline {
		return start + strings.Join(fields, sep) + "," + end
	}
	return start + strings.Join(fields, sep) + end
}

func formatCursorTable(c CursorSpec, indent string, multiline bool) string {
	if c.IsEmpty() {
		return "{}"
	}
	sep := ", "
	fieldIndent := ""
	start := "{ "
	end := " }"
	if multiline {
		sep = ",\n"
		fieldIndent = indent + "    "
		start = "{\n"
		end = "\n" + indent + "}"
	}

	fields := make([]string, 0, 3)
	add := func(k, v string) {
		fields = append(fields, fieldIndent+k+" = "+v)
	}
	if c.Theme != nil {
		add("theme", QuoteLua(*c.Theme))
	}
	if c.Size != nil {
		add("size", strconv.Itoa(*c.Size))
	}
	if c.InactiveTimeout != nil {
		add("inactive_timeout", strconv.Itoa(*c.InactiveTimeout))
	}

	if multiline {
		return start + strings.Join(fields, sep) + "," + end
	}
	return start + strings.Join(fields, sep) + end
}

// BuildInputEvalScript builds a Hyprland Lua eval script applying input overrides live.
func BuildInputEvalScript(in InputSpec) string {
	if in.IsEmpty() {
		return ""
	}
	return "hl.config({ input = " + formatInputTable(in, "", false) + " })"
}

// BuildCursorEvalScript builds a Hyprland Lua eval script applying cursor.inactive_timeout live.
func BuildCursorEvalScript(c CursorSpec) string {
	if c.InactiveTimeout == nil {
		return ""
	}
	return fmt.Sprintf("hl.config({ cursor = { inactive_timeout = %d } })", *c.InactiveTimeout)
}

// Serialize renders the shell-override.lua file contents for the given Config.
func Serialize(cfg Config) string {
	var b strings.Builder
	b.WriteString("-- Shell-managed Hyprland overrides written by matus.\n")
	b.WriteString("-- Loaded after hyprland.lua so Hub settings take precedence.\n")
	b.WriteString("local M = {\n")

	if len(cfg.Monitors) == 0 {
		b.WriteString("    monitors = {},\n")
	} else {
		keys := make([]string, 0, len(cfg.Monitors))
		for k := range cfg.Monitors {
			keys = append(keys, k)
		}
		sort.Strings(keys)

		b.WriteString("    monitors = {\n")
		for _, k := range keys {
			b.WriteString("        [")
			b.WriteString(QuoteLua(k))
			b.WriteString("] = ")
			b.WriteString(FormatMonitorTable(k, cfg.Monitors[k], true))
			b.WriteString(",\n")
		}
		b.WriteString("    },\n")
	}

	b.WriteString("    input = ")
	b.WriteString(formatInputTable(cfg.Input, "    ", true))
	b.WriteString(",\n")

	b.WriteString("    cursor = ")
	b.WriteString(formatCursorTable(cfg.Cursor, "    ", true))
	b.WriteString(",\n")

	b.WriteString("}\n\n")
	b.WriteString("for _, mon in pairs(M.monitors) do\n")
	b.WriteString("    hl.monitor(mon)\n")
	b.WriteString("end\n\n")
	b.WriteString("if next(M.input) ~= nil then\n")
	b.WriteString("    hl.config({ input = M.input })\n")
	b.WriteString("end\n\n")
	b.WriteString("if M.cursor.inactive_timeout ~= nil then\n")
	b.WriteString("    hl.config({ cursor = { inactive_timeout = M.cursor.inactive_timeout } })\n")
	b.WriteString("end\n\n")
	b.WriteString("return M\n")
	return b.String()
}

func isLuaIdentChar(ch byte) bool {
	return (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') || (ch >= '0' && ch <= '9') || ch == '_'
}

func skipLuaLongBracket(s string, start int) (int, bool) {
	if start >= len(s) || s[start] != '[' {
		return start, false
	}
	eq := 0
	i := start + 1
	for i < len(s) && s[i] == '=' {
		eq++
		i++
	}
	if i >= len(s) || s[i] != '[' {
		return start, false
	}
	closing := "]" + strings.Repeat("=", eq) + "]"
	if end := strings.Index(s[i+1:], closing); end >= 0 {
		return i + 1 + end + len(closing), true
	}
	return len(s), true
}

func skipLuaQuoted(s string, start int) int {
	quote := s[start]
	for i := start + 1; i < len(s); i++ {
		if s[i] == '\\' {
			i++
			continue
		}
		if s[i] == quote {
			return i + 1
		}
	}
	return len(s)
}

func skipLuaComment(s string, start int) int {
	if end, ok := skipLuaLongBracket(s, start+2); ok {
		return end
	}
	if nl := strings.IndexByte(s[start+2:], '\n'); nl >= 0 {
		return start + 2 + nl + 1
	}
	return len(s)
}

// findMatchingBrace returns the index of the '}' closing the '{' at braceStart,
// skipping Lua strings and comments.
func findMatchingBrace(s string, braceStart int) int {
	depth := 0
	for i := braceStart; i < len(s); {
		ch := s[i]
		if ch == '-' && i+1 < len(s) && s[i+1] == '-' {
			i = skipLuaComment(s, i)
			continue
		}
		if ch == '"' || ch == '\'' {
			i = skipLuaQuoted(s, i)
			continue
		}
		if ch == '[' {
			if end, ok := skipLuaLongBracket(s, i); ok {
				i = end
				continue
			}
		}
		if ch == '{' {
			depth++
		} else if ch == '}' {
			depth--
			if depth == 0 {
				return i
			}
		}
		i++
	}
	return -1
}

// extractTableBlock finds a top-level `<name> = { ... }` (ignoring Lua strings
// and comments) and returns its inner content plus the span of the assignment.
func extractTableBlock(content, name string) (inner string, start, end int, ok bool) {
	depth := 0
	for i := 0; i < len(content); {
		ch := content[i]
		if ch == '-' && i+1 < len(content) && content[i+1] == '-' {
			i = skipLuaComment(content, i)
			continue
		}
		if ch == '"' || ch == '\'' {
			i = skipLuaQuoted(content, i)
			continue
		}
		if ch == '[' {
			if endPos, isLong := skipLuaLongBracket(content, i); isLong {
				i = endPos
				continue
			}
		}
		if ch == '{' {
			depth++
			i++
			continue
		}
		if ch == '}' {
			if depth > 0 {
				depth--
			}
			i++
			continue
		}
		if depth == 0 && strings.HasPrefix(content[i:], name) {
			prevOK := i == 0 || !isLuaIdentChar(content[i-1])
			afterName := i + len(name)
			nextOK := afterName < len(content) && !isLuaIdentChar(content[afterName])
			if prevOK && nextOK {
				j := afterName
				for j < len(content) && (content[j] == ' ' || content[j] == '\t' || content[j] == '\r' || content[j] == '\n') {
					j++
				}
				if j < len(content) && content[j] == '=' {
					j++
					for j < len(content) && (content[j] == ' ' || content[j] == '\t' || content[j] == '\r' || content[j] == '\n') {
						j++
					}
					if j < len(content) && content[j] == '{' {
						braceEnd := findMatchingBrace(content, j)
						if braceEnd >= 0 {
							return content[j+1 : braceEnd], i, braceEnd + 1, true
						}
					}
				}
			}
		}
		i++
	}
	return "", 0, 0, false
}

type luaTableEntry struct {
	key  string
	body string
}

// extractMonitorEntries scans `["key"] = { ... }` entries while honoring Lua
// strings and comments so '}' inside quoted values cannot truncate an entry.
func extractMonitorEntries(section string) []luaTableEntry {
	var out []luaTableEntry
	for i := 0; i < len(section); {
		ch := section[i]
		if ch == '-' && i+1 < len(section) && section[i+1] == '-' {
			i = skipLuaComment(section, i)
			continue
		}
		if ch == '"' || ch == '\'' {
			i = skipLuaQuoted(section, i)
			continue
		}
		if ch == '[' && i+1 < len(section) && section[i+1] == '"' {
			keyEnd := skipLuaQuoted(section, i+1)
			if keyEnd < len(section) && section[keyEnd-1] == '"' && section[keyEnd] == ']' {
				rawKey := section[i+2 : keyEnd-1]
				j := keyEnd + 1
				for j < len(section) && (section[j] == ' ' || section[j] == '\t' || section[j] == '\r' || section[j] == '\n') {
					j++
				}
				if j < len(section) && section[j] == '=' {
					j++
					for j < len(section) && (section[j] == ' ' || section[j] == '\t' || section[j] == '\r' || section[j] == '\n') {
						j++
					}
					if j < len(section) && section[j] == '{' {
						braceEnd := findMatchingBrace(section, j)
						if braceEnd >= 0 {
							out = append(out, luaTableEntry{
								key:  UnquoteLua(rawKey),
								body: section[j+1 : braceEnd],
							})
							i = braceEnd + 1
							continue
						}
					}
				}
			}
		}
		i++
	}
	return out
}

// Parse extracts monitors, input, and cursor overrides from shell-override.lua.
func Parse(content string) Config {
	cfg := Config{
		Monitors: make(map[string]MonitorSpec),
	}

	if rootInner, _, _, ok := extractTableBlock(content, "M"); ok {
		content = rootInner
	}

	if monInner, _, _, ok := extractTableBlock(content, "monitors"); ok {
		cfg.Monitors = parseMonitors(monInner)
	}
	if inInner, _, _, ok := extractTableBlock(content, "input"); ok {
		cfg.Input = parseInput(inInner)
	}
	if curInner, _, _, ok := extractTableBlock(content, "cursor"); ok {
		cfg.Cursor = parseCursor(curInner)
	}

	return cfg
}

func parseMonitors(section string) map[string]MonitorSpec {
	out := make(map[string]MonitorSpec)
	for _, entry := range extractMonitorEntries(section) {
		key := entry.key
		body := entry.body
		spec := MonitorSpec{Output: key}

		for _, sm := range luaFieldStrRe.FindAllStringSubmatch(body, -1) {
			val := UnquoteLua(sm[3])
			switch fieldKey(sm) {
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
			val := bm[3] == "true"
			if fieldKey(bm) == "disabled" {
				v := val
				spec.Disabled = &v
			}
		}
		for _, nm := range luaFieldNumRe.FindAllStringSubmatch(body, -1) {
			raw := nm[3]
			switch fieldKey(nm) {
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

func parseInput(section string) InputSpec {
	var spec InputSpec

	if tpInner, tpStart, tpEnd, ok := extractTableBlock(section, "touchpad"); ok {
		tp := parseTouchpad(tpInner)
		if !tp.IsEmpty() {
			spec.Touchpad = tp
		}
		// Remove touchpad block so nested natural_scroll does not overwrite top-level input fields.
		section = section[:tpStart] + section[tpEnd:]
	}

	for _, sm := range luaFieldStrRe.FindAllStringSubmatch(section, -1) {
		val := UnquoteLua(sm[3])
		switch fieldKey(sm) {
		case "accel_profile":
			v := val
			spec.AccelProfile = &v
		case "kb_layout":
			v := val
			spec.KbLayout = &v
		case "kb_options":
			v := val
			spec.KbOptions = &v
		}
	}
	for _, bm := range luaFieldBoolRe.FindAllStringSubmatch(section, -1) {
		val := bm[3] == "true"
		switch fieldKey(bm) {
		case "natural_scroll":
			v := val
			spec.NaturalScroll = &v
		case "left_handed":
			v := val
			spec.LeftHanded = &v
		case "numlock_by_default":
			v := val
			spec.NumlockByDefault = &v
		}
	}
	for _, nm := range luaFieldNumRe.FindAllStringSubmatch(section, -1) {
		raw := nm[3]
		switch fieldKey(nm) {
		case "sensitivity":
			if f, err := strconv.ParseFloat(raw, 64); err == nil {
				spec.Sensitivity = &f
			}
		case "repeat_delay":
			if n, err := strconv.Atoi(raw); err == nil {
				spec.RepeatDelay = &n
			}
		case "repeat_rate":
			if n, err := strconv.Atoi(raw); err == nil {
				spec.RepeatRate = &n
			}
		}
	}

	return spec
}

func parseTouchpad(section string) *TouchpadSpec {
	tp := &TouchpadSpec{}
	for _, bm := range luaFieldBoolRe.FindAllStringSubmatch(section, -1) {
		val := bm[3] == "true"
		switch fieldKey(bm) {
		case "tap-to-click":
			v := val
			tp.TapToClick = &v
		case "natural_scroll":
			v := val
			tp.NaturalScroll = &v
		case "disable_while_typing":
			v := val
			tp.DisableWhileTyping = &v
		}
	}
	for _, nm := range luaFieldNumRe.FindAllStringSubmatch(section, -1) {
		if fieldKey(nm) == "scroll_factor" {
			if f, err := strconv.ParseFloat(nm[3], 64); err == nil {
				tp.ScrollFactor = &f
			}
		}
	}
	return tp
}

func parseCursor(section string) CursorSpec {
	var spec CursorSpec
	for _, sm := range luaFieldStrRe.FindAllStringSubmatch(section, -1) {
		if fieldKey(sm) == "theme" {
			v := UnquoteLua(sm[3])
			spec.Theme = &v
		}
	}
	for _, nm := range luaFieldNumRe.FindAllStringSubmatch(section, -1) {
		raw := nm[3]
		switch fieldKey(nm) {
		case "size":
			if n, err := strconv.Atoi(raw); err == nil {
				spec.Size = &n
			}
		case "inactive_timeout":
			if n, err := strconv.Atoi(raw); err == nil {
				spec.InactiveTimeout = &n
			}
		}
	}
	return spec
}

// Load reads and parses shell-override.lua under the package mutex.
// Missing files return an empty Config without error.
func Load(path string) (Config, error) {
	fileMu.Lock()
	defer fileMu.Unlock()
	return loadUnlocked(path)
}

func loadUnlocked(path string) (Config, error) {
	if path == "" {
		return Config{Monitors: map[string]MonitorSpec{}}, nil
	}
	data, err := os.ReadFile(path)
	if err != nil {
		if os.IsNotExist(err) {
			return Config{Monitors: map[string]MonitorSpec{}}, nil
		}
		return Config{Monitors: map[string]MonitorSpec{}}, err
	}
	return Parse(string(data)), nil
}

// Save serializes cfg and writes it atomically to path under the package mutex.
func Save(path string, cfg Config) error {
	fileMu.Lock()
	defer fileMu.Unlock()
	return writeAtomic(path, Serialize(cfg))
}

// Update atomically loads path, applies fn to the parsed Config, and writes the
// updated Config back under the package mutex so concurrent section writers never
// clobber each other.
func Update(path string, fn func(cfg *Config) error) (Config, error) {
	fileMu.Lock()
	defer fileMu.Unlock()

	cfg, err := loadUnlocked(path)
	if err != nil {
		return Config{Monitors: map[string]MonitorSpec{}}, err
	}
	if cfg.Monitors == nil {
		cfg.Monitors = make(map[string]MonitorSpec)
	}
	if err := fn(&cfg); err != nil {
		return cfg, err
	}
	if err := writeAtomic(path, Serialize(cfg)); err != nil {
		return cfg, err
	}
	return cfg, nil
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

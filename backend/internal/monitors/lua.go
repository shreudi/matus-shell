package monitors

import (
	"sort"
	"strings"

	"matus/internal/hyproverride"
)

func defaultOverridePath() string {
	return hyproverride.DefaultPath()
}

func quoteLua(s string) string {
	return hyproverride.QuoteLua(s)
}

func unquoteLua(s string) string {
	return hyproverride.UnquoteLua(s)
}

// SerializeOverrideLua renders the shell-override.lua file contents for the
// given connector-keyed monitor overrides.
func SerializeOverrideLua(monitors map[string]MonitorSpec) string {
	return hyproverride.Serialize(hyproverride.Config{
		Monitors: monitors,
	})
}

// ParseOverrideLua extracts connector-keyed monitor overrides from a
// shell-override.lua file produced by SerializeOverrideLua.
func ParseOverrideLua(content string) map[string]MonitorSpec {
	return hyproverride.Parse(content).Monitors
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
		parts = append(parts, "hl.monitor("+hyproverride.FormatMonitorTable(k, s, false)+")")
	}
	return strings.Join(parts, " ")
}

func readOverrides(path string) (map[string]MonitorSpec, error) {
	cfg, err := hyproverride.Load(path)
	if err != nil {
		return map[string]MonitorSpec{}, err
	}
	return cfg.Monitors, nil
}

func writeMonitorOverrides(path string, monitors map[string]MonitorSpec) error {
	_, err := hyproverride.Update(path, func(cfg *hyproverride.Config) error {
		cfg.Monitors = cloneSpecs(monitors)
		return nil
	})
	return err
}

package supervisor

import (
	"sort"
	"strings"
	"testing"
)

func TestChildEnvWithLoggingRule(t *testing.T) {
	const rule = "qt.qpa.wayland.textinput.warning=false"

	tests := []struct {
		name string
		env  []string
		want string
	}{
		{
			name: "no existing rules appends entry",
			env:  []string{"PATH=/usr/bin", "HOME=/home/marv"},
			want: "QT_LOGGING_RULES=" + rule,
		},
		{
			name: "existing rules are merged not clobbered",
			env:  []string{"PATH=/usr/bin", "QT_LOGGING_RULES=qt.foo.warning=false"},
			want: "QT_LOGGING_RULES=qt.foo.warning=false;" + rule,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			env := childEnvWithLoggingRule(append([]string(nil), tt.env...), rule)

			var got string
			for _, entry := range env {
				if strings.HasPrefix(entry, "QT_LOGGING_RULES=") {
					if got != "" {
						t.Fatalf("multiple QT_LOGGING_RULES entries in env: %v", env)
					}
					got = entry
				}
			}
			if got != tt.want {
				t.Fatalf("got %q, want %q", got, tt.want)
			}

			// Non-rule entries must survive untouched (the rule entry is
			// intentionally rewritten in place when merging)
			sort.Strings(tt.env)
			for _, base := range tt.env {
				if strings.HasPrefix(base, "QT_LOGGING_RULES=") {
					continue
				}
				found := false
				for _, entry := range env {
					if entry == base {
						found = true
						break
					}
				}
				if !found {
					t.Fatalf("base entry %q lost", base)
				}
			}
		})
	}
}

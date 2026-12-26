package setup

import (
	"slices"
	"strings"
	"testing"

	tea "github.com/charmbracelet/bubbletea"

	"matus/internal/cli/dots"
	"matus/internal/cli/hostenv"
)

func TestBuildSystemUpdateArgs(t *testing.T) {
	tests := []struct {
		name string
		pkg  string
		want []string
	}{
		{name: "stable package", pkg: "matus-shell", want: []string{"-Syu", "matus-shell"}},
		{name: "git package", pkg: "matus-shell-git", want: []string{"-Syu", "matus-shell-git"}},
		{name: "no package installed", pkg: "", want: []string{"-Syu"}},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := buildSystemUpdateArgs(tc.pkg)
			if !slices.Equal(got, tc.want) {
				t.Errorf("buildSystemUpdateArgs(%q) = %v, want %v", tc.pkg, got, tc.want)
			}
		})
	}
}

func TestBuildUpdatePlan(t *testing.T) {
	tests := []struct {
		name          string
		hasPacman     bool
		skipPkg       bool
		daemonRunning bool
		helper        string
		wantDots      string
		want          UpdatePlan
	}{
		{
			name:          "non-Arch auto-skips pkg but still restarts running daemon",
			hasPacman:     false,
			skipPkg:       false,
			daemonRunning: true,
			helper:        "paru",
			wantDots:      "",
			want: UpdatePlan{
				UpgradePackage: false,
				UpdateDots:     true,
				RestartDaemon:  true,
			},
		},
		{
			name:          "non-Arch with explicit --skip-pkg skips daemon restart",
			hasPacman:     false,
			skipPkg:       true,
			daemonRunning: true,
			helper:        "",
			wantDots:      "",
			want: UpdatePlan{
				UpgradePackage: false,
				UpdateDots:     true,
				RestartDaemon:  false,
			},
		},
		{
			name:          "non-Arch with --no-dots disables dots update",
			hasPacman:     false,
			skipPkg:       false,
			daemonRunning: false,
			helper:        "",
			wantDots:      "no",
			want: UpdatePlan{
				UpgradePackage: false,
				UpdateDots:     false,
				RestartDaemon:  false,
			},
		},
		{
			name:          "Arch with --dots upgrades pkg and restarts daemon",
			hasPacman:     true,
			skipPkg:       false,
			daemonRunning: true,
			helper:        "paru",
			wantDots:      "yes",
			want: UpdatePlan{
				UpgradePackage: true,
				UpdateDots:     true,
				RestartDaemon:  true,
			},
		},
		{
			name:          "Arch with --skip-pkg skips pkg and daemon restart",
			hasPacman:     true,
			skipPkg:       true,
			daemonRunning: true,
			helper:        "paru",
			wantDots:      "yes",
			want: UpdatePlan{
				UpgradePackage: false,
				UpdateDots:     true,
				RestartDaemon:  false,
			},
		},
		{
			name:          "Arch without AUR helper skips pkg upgrade",
			hasPacman:     true,
			skipPkg:       false,
			daemonRunning: true,
			helper:        "",
			wantDots:      "yes",
			want: UpdatePlan{
				UpgradePackage: false,
				UpdateDots:     true,
				RestartDaemon:  true,
			},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := buildUpdatePlan(tc.hasPacman, tc.skipPkg, tc.daemonRunning, tc.helper, tc.wantDots)
			if got != tc.want {
				t.Errorf("buildUpdatePlan() = %+v; want %+v", got, tc.want)
			}
		})
	}
}

func TestComponentIDsFromMissingDeps(t *testing.T) {
	missing := []dots.MissingDepInfo{
		{Package: "starship", ComponentIDs: []string{"fish", "kitty"}},
		{Package: "eza", ComponentIDs: []string{"fish"}},
		{Package: "bat", ComponentIDs: []string{"", "zsh"}},
	}
	want := []string{"fish", "kitty", "zsh"}
	if got := componentIDsFromMissingDeps(missing); !slices.Equal(got, want) {
		t.Errorf("componentIDsFromMissingDeps() = %v, want %v", got, want)
	}
}

func TestSetupAndUpdateHelpIncludeNoInstallDeps(t *testing.T) {
	if !strings.Contains(SetupHelp, "--no-install-deps") {
		t.Errorf("SetupHelp missing --no-install-deps:\n%s", SetupHelp)
	}
	if !strings.Contains(UpdateHelp, "--no-install-deps") {
		t.Errorf("UpdateHelp missing --no-install-deps:\n%s", UpdateHelp)
	}
}

func TestNonArchUpdateHint(t *testing.T) {
	nixHint := nonArchUpdateHint(true)
	if !strings.Contains(nixHint, "Nix install detected") || !strings.Contains(nixHint, "nix flake update matus-shell") {
		t.Errorf("nonArchUpdateHint(true) = %q; want Nix-specific hint", nixHint)
	}
	otherHint := nonArchUpdateHint(false)
	if !strings.Contains(otherHint, "Non-Arch system detected") || !strings.Contains(otherHint, "git pull && make build") {
		t.Errorf("nonArchUpdateHint(false) = %q; want non-Arch hint", otherHint)
	}
}

func TestUpdateModelViewAndUpdate(t *testing.T) {
	keyMsg := func(k string) tea.KeyMsg {
		switch k {
		case "up":
			return tea.KeyMsg{Type: tea.KeyUp}
		case "down":
			return tea.KeyMsg{Type: tea.KeyDown}
		case "enter":
			return tea.KeyMsg{Type: tea.KeyEnter}
		case "esc":
			return tea.KeyMsg{Type: tea.KeyEsc}
		case "ctrl+c":
			return tea.KeyMsg{Type: tea.KeyCtrlC}
		default:
			return tea.KeyMsg{Type: tea.KeyRunes, Runes: []rune(k)}
		}
	}

	t.Run("view shows logo and selected count", func(t *testing.T) {
		m := updateModel{
			width: 76,
			items: []updateItem{
				{label: "Update system", detail: "via paru -Syu", enabled: true, checked: true},
				{label: "Update matus-dots (optional)", detail: "git pull", enabled: true, checked: true},
			},
		}
		v := m.View()
		if !strings.Contains(v, "MATUSHELL UPDATE") || !strings.Contains(v, "2/2 steps selected") {
			t.Errorf("updateModel.View() missing expected elements:\n%s", v)
		}
	})

	t.Run("view handles empty items without NaN", func(t *testing.T) {
		v := (updateModel{width: 76}).View()
		if strings.Contains(v, "NaN") {
			t.Errorf("updateModel.View() contained NaN:\n%s", v)
		}
	})

	t.Run("move down and up, toggle enabled and disabled", func(t *testing.T) {
		m := updateModel{
			width: 76,
			items: []updateItem{
				{label: "Update system", enabled: true, checked: true},
				{label: "Update matus-dots", enabled: true, checked: true},
				{label: "Restart daemon", enabled: false, checked: false},
			},
		}
		next, _ := m.Update(keyMsg("down"))
		m = next.(updateModel)
		if m.cursor != 1 {
			t.Fatalf("cursor = %d; want 1", m.cursor)
		}
		next, _ = m.Update(keyMsg(" "))
		m = next.(updateModel)
		if m.items[1].checked {
			t.Fatalf("expected enabled item 1 to toggle off")
		}
		next, _ = m.Update(keyMsg("down"))
		m = next.(updateModel)
		next, _ = m.Update(keyMsg(" "))
		m = next.(updateModel)
		if m.cursor != 2 || m.items[2].checked {
			t.Fatalf("expected disabled item 2 to remain unchecked at cursor 2 (cursor=%d, checked=%v)", m.cursor, m.items[2].checked)
		}
		next, _ = m.Update(keyMsg("up"))
		m = next.(updateModel)
		if m.cursor != 1 {
			t.Fatalf("cursor = %d; want 1 after up", m.cursor)
		}
		next, cmd := m.Update(keyMsg("enter"))
		m = next.(updateModel)
		if !m.confirmed || m.cancelled || cmd == nil {
			t.Fatalf("expected confirmed=true, cancelled=false, quit cmd on enter (got confirmed=%v cancelled=%v cmd=%v)", m.confirmed, m.cancelled, cmd)
		}
	})

	for _, k := range []string{"q", "esc", "ctrl+c"} {
		t.Run("cancel on "+k, func(t *testing.T) {
			m := updateModel{
				width: 76,
				items: []updateItem{{label: "Update system", enabled: true, checked: true}},
			}
			next, cmd := m.Update(keyMsg(k))
			res := next.(updateModel)
			if !res.cancelled || res.confirmed || cmd == nil {
				t.Fatalf("expected cancelled=true, confirmed=false, quit cmd on %q (got cancelled=%v confirmed=%v cmd=%v)", k, res.cancelled, res.confirmed, cmd)
			}
		})
	}
}

func TestMutexGroupToggle(t *testing.T) {
	tests := []struct {
		name         string
		initial      map[string]bool
		cursor       int
		wantSelected map[string]bool
	}{
		{
			name:         "selecting second item deselects first in same mutex group",
			initial:      map[string]bool{"alpha": true, "beta": false},
			cursor:       1,
			wantSelected: map[string]bool{"alpha": false, "beta": true},
		},
		{
			name:         "deselecting active item leaves group unselected",
			initial:      map[string]bool{"alpha": true, "beta": false},
			cursor:       0,
			wantSelected: map[string]bool{"alpha": false, "beta": false},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			m := setupModel{
				components: []dots.Component{
					{ID: "alpha", MutexGroup: "group_a"},
					{ID: "beta", MutexGroup: "group_a"},
				},
				selected: tc.initial,
				cursor:   tc.cursor,
			}
			m.toggleCurrent()
			for id, want := range tc.wantSelected {
				if m.selected[id] != want {
					t.Errorf("selected[%q] = %v, want %v", id, m.selected[id], want)
				}
			}
		})
	}
}

func TestTUIViewsRenderCleanly(t *testing.T) {
	t.Run("setup view select and confirm stages", func(t *testing.T) {
		m := setupModel{
			title: "Matushell Setup",
			components: []dots.Component{
				{ID: "hypr", Name: "Hyprland", Category: "WM", Description: "Window manager", Target: "~/.config/hypr"},
			},
			selected: map[string]bool{"hypr": true},
			changed:  map[string]bool{"hypr": true},
			width:    76,
		}
		v1 := m.View()
		if !strings.Contains(v1, "Hyprland") || !strings.Contains(v1, "1/1 selected") || !strings.Contains(v1, "changed") {
			t.Errorf("setup select view missing expected elements:\n%s", v1)
		}
		m.stage = stageConfirm
		v2 := m.View()
		if !strings.Contains(v2, "Review & Conflict Preview") || !strings.Contains(v2, "reload once") {
			t.Errorf("setup confirm view missing expected elements:\n%s", v2)
		}
	})

	t.Run("apply view shows progress percentage", func(t *testing.T) {
		m := applyModel{
			chosen:  []dots.Component{{ID: "fish", Name: "Fish"}},
			summary: ApplySummary{Results: []dots.ApplyResult{{ComponentID: "fish", Copied: []string{"~/.config/fish"}}}},
			index:   1,
			done:    true,
			width:   76,
		}
		v := m.View()
		if !strings.Contains(v, "100%") || !strings.Contains(v, "1/1") {
			t.Errorf("apply view missing progress readout:\n%s", v)
		}
	})
}

func TestSetupTUIMissingDepsView(t *testing.T) {
	tests := []struct {
		name      string
		hasPacman bool
		aurHelper string
		isNixOS   bool
		wantSub   string
	}{
		{
			name:      "arch with paru notes auto install",
			hasPacman: true,
			aurHelper: "paru",
			wantSub:   "Will auto-install via paru -S --needed",
		},
		{
			name:      "arch without helper notes manual install",
			hasPacman: true,
			aurHelper: "",
			wantSub:   "No AUR helper found",
		},
		{
			name:    "nixos notes nix config option",
			isNixOS: true,
			wantSub: "programs.matus-shell.dots.components = [ ... ];",
		},
		{
			name:    "other non-arch notes distro package manager",
			wantSub: "your distro's package manager",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			m := setupModel{
				title: "Matushell Setup",
				components: []dots.Component{
					{ID: "fish", Name: "Fish Shell", Target: "~/.config/fish"},
				},
				selected:    map[string]bool{"fish": true},
				missingDeps: map[string][]string{"fish": {"starship"}},
				stage:       stageMissingDeps,
				env: &hostenv.Snapshot{
					HasPacman: tc.hasPacman,
					AURHelper: tc.aurHelper,
					IsNixOS:   tc.isNixOS,
				},
				width: 76,
			}
			v := m.View()
			flat := strings.Join(strings.Fields(strings.ReplaceAll(v, "│", " ")), " ")
			for _, want := range []string{"Missing Packages", "starship", "Fish Shell", tc.wantSub} {
				if !strings.Contains(flat, want) {
					t.Errorf("missingDeps view missing %q:\n%s", want, v)
				}
			}
		})
	}
}

func TestFormatOptionalInstallCmd(t *testing.T) {
	tests := []struct {
		name   string
		helper string
		pkgs   []string
		want   string
	}{
		{
			name:   "with paru helper",
			helper: "paru",
			pkgs:   []string{"starship", "eza"},
			want:   "paru -S --needed starship eza",
		},
		{
			name:   "without helper uses placeholder",
			helper: "",
			pkgs:   []string{"starship"},
			want:   "<paru|yay> -S --needed starship",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := formatOptionalInstallCmd(tc.helper, tc.pkgs); got != tc.want {
				t.Errorf("formatOptionalInstallCmd(%q, %v) = %q, want %q", tc.helper, tc.pkgs, got, tc.want)
			}
		})
	}
}

func TestSetupTUIMissingDepsTransitions(t *testing.T) {
	t.Run("confirm transitions to missing deps page when packages missing", func(t *testing.T) {
		m := setupModel{
			components:  []dots.Component{{ID: "fish", Name: "Fish Shell"}},
			selected:    map[string]bool{"fish": true},
			missingDeps: map[string][]string{"fish": {"starship"}},
			stage:       stageConfirm,
		}
		nextModel, _ := m.Update(keyEnter())
		next := nextModel.(setupModel)
		if next.stage != stageMissingDeps {
			t.Errorf("stage = %v, want stageMissingDeps", next.stage)
		}
		if next.confirmed {
			t.Errorf("expected confirmed = false on transition to stageMissingDeps")
		}

		// esc returns to component selection
		escModel, _ := next.Update(keyEsc())
		esc := escModel.(setupModel)
		if esc.stage != stageSelect {
			t.Errorf("stage after esc = %v, want stageSelect", esc.stage)
		}

		// enter on missing deps confirms
		confModel, _ := next.Update(keyEnter())
		conf := confModel.(setupModel)
		if !conf.confirmed {
			t.Errorf("expected confirmed = true on enter from stageMissingDeps")
		}
	})

	t.Run("confirm skips missing deps page when none missing", func(t *testing.T) {
		m := setupModel{
			components:  []dots.Component{{ID: "fish", Name: "Fish Shell"}},
			selected:    map[string]bool{"fish": true},
			missingDeps: map[string][]string{},
			stage:       stageConfirm,
		}
		nextModel, _ := m.Update(keyEnter())
		next := nextModel.(setupModel)
		if !next.confirmed {
			t.Errorf("expected confirmed = true when no missing deps")
		}
	})

	t.Run("standalone missing deps stage quits on esc instead of going back", func(t *testing.T) {
		m := setupModel{
			components:      []dots.Component{{ID: "fish", Name: "Fish Shell"}},
			selected:        map[string]bool{"fish": true},
			missingDeps:     map[string][]string{"fish": {"starship"}},
			stage:           stageMissingDeps,
			onlyMissingDeps: true,
			width:           76,
		}
		v := m.View()
		if !strings.Contains(v, "continue") || !strings.Contains(v, "skip") {
			t.Errorf("standalone missingDeps view missing continue/skip hints:\n%s", v)
		}
		escModel, _ := m.Update(keyEsc())
		esc := escModel.(setupModel)
		if !esc.cancelled {
			t.Errorf("expected cancelled = true on esc from standalone missingDeps")
		}
		if esc.stage != stageMissingDeps {
			t.Errorf("stage = %v, want stageMissingDeps", esc.stage)
		}
	})

	t.Run("method picker routes to select or tapes missing deps", func(t *testing.T) {
		m := setupModel{
			title:            "Matushell Setup",
			components:       []dots.Component{{ID: "fish", Name: "Fish Shell"}},
			selected:         map[string]bool{},
			missingDeps:      map[string][]string{"fish": {"starship"}},
			stage:            stageMethod,
			showMethodPicker: true,
			width:            76,
		}
		v := m.View()
		for _, want := range []string{"Install dots", "[recommended]", "Install dots with tapes", "[experimental]"} {
			if !strings.Contains(v, want) {
				t.Errorf("method picker view missing %q:\n%s", want, v)
			}
		}

		// Choosing recommended goes to stageSelect.
		nextModel, _ := m.Update(keyEnter())
		next := nextModel.(setupModel)
		if next.stage != stageSelect || next.useTapes {
			t.Errorf("expected stageSelect with useTapes=false, got stage=%v useTapes=%v", next.stage, next.useTapes)
		}

		// Esc from stageSelect goes back to stageMethod when method picker is active.
		backModel, _ := next.Update(keyEsc())
		back := backModel.(setupModel)
		if back.stage != stageMethod {
			t.Errorf("expected stageMethod after esc from stageSelect, got %v", back.stage)
		}

		// Choosing tapes goes to stageMissingDeps with useTapes=true.
		downModel, _ := back.Update(tea.KeyMsg{Type: tea.KeyDown})
		tapesModel, _ := downModel.(setupModel).Update(keyEnter())
		tapes := tapesModel.(setupModel)
		if tapes.stage != stageMissingDeps || !tapes.useTapes {
			t.Errorf("expected stageMissingDeps with useTapes=true, got stage=%v useTapes=%v", tapes.stage, tapes.useTapes)
		}

		// Esc from tapes stageMissingDeps returns to stageMethod.
		back2Model, _ := tapes.Update(keyEsc())
		back2 := back2Model.(setupModel)
		if back2.stage != stageMethod {
			t.Errorf("expected stageMethod after esc from tapes missingDeps, got %v", back2.stage)
		}
	})
}

func keyEnter() tea.KeyMsg { return tea.KeyMsg{Type: tea.KeyEnter} }
func keyEsc() tea.KeyMsg   { return tea.KeyMsg{Type: tea.KeyEsc} }

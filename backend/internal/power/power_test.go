package power

import (
	"os/exec"
	"testing"
	"time"
)

func TestGovernorMapping(t *testing.T) {
	if got := GovernorToProfile("powersave"); got != "power-saver" {
		t.Errorf("GovernorToProfile(powersave) = %q; want power-saver", got)
	}
	if got := GovernorToProfile("performance"); got != "performance" {
		t.Errorf("GovernorToProfile(performance) = %q; want performance", got)
	}
	if got := GovernorToProfile("schedutil"); got != "balanced" {
		t.Errorf("GovernorToProfile(schedutil) = %q; want balanced", got)
	}

	if got := ProfileToGovernor("power-saver"); got != "powersave" {
		t.Errorf("ProfileToGovernor(power-saver) = %q; want powersave", got)
	}
	if got := ProfileToGovernor("performance"); got != "performance" {
		t.Errorf("ProfileToGovernor(performance) = %q; want performance", got)
	}
	if got := ProfileToGovernor("balanced"); got != "ondemand" {
		t.Errorf("ProfileToGovernor(balanced) = %q; want ondemand", got)
	}
}

func TestSetProfileSysfsAsyncDoesNotBlock(t *testing.T) {
	svc := &Service{
		backend:       "sysfs",
		activeProfile: "balanced",
		profiles:      []string{"balanced", "performance", "power-saver"},
		quit:          make(chan struct{}),
		sysfsSet:      func(string) *exec.Cmd { return exec.Command("true") },
	}
	if err := svc.SetProfile("performance"); err != nil {
		t.Fatalf("SetProfile(sysfs) returned unexpected sync error: %v", err)
	}
}

type login1Call struct {
	method      string
	interactive bool
}

func TestSessionActionDispatchesLogin1Method(t *testing.T) {
	cases := []struct {
		action string
		method string
	}{
		{"poweroff", "PowerOff"},
		{"reboot", "Reboot"},
		{"suspend", "Suspend"},
		{"hibernate", "Hibernate"},
	}
	for _, tc := range cases {
		t.Run(tc.action, func(t *testing.T) {
			called := make(chan login1Call, 1)
			svc := &Service{
				quit: make(chan struct{}),
				login1Call: func(method string, interactive bool) error {
					called <- login1Call{method, interactive}
					return nil
				},
			}
			if err := svc.SessionAction(tc.action); err != nil {
				t.Fatalf("SessionAction(%q) returned unexpected error: %v", tc.action, err)
			}
			select {
			case got := <-called:
				if got.method != tc.method || got.interactive {
					t.Errorf("login1 call = (%q, interactive=%v); want (%q, false)", got.method, got.interactive, tc.method)
				}
			case <-time.After(2 * time.Second):
				t.Fatalf("SessionAction(%q) never dispatched the logind call", tc.action)
			}
		})
	}
}

func TestSessionActionRejectsUnknownAction(t *testing.T) {
	cases := []string{"", "logout", "lock", "PowerOff", " suspend", "poweroff "}
	for _, action := range cases {
		svc := &Service{
			quit: make(chan struct{}),
			login1Call: func(string, bool) error {
				t.Error("login1Call must not run for an unsupported action")
				return nil
			},
		}
		if err := svc.SessionAction(action); err == nil {
			t.Errorf("SessionAction(%q) should fail synchronously", action)
		}
	}
}

func TestDefaultLogin1CallNeedsBus(t *testing.T) {
	svc := &Service{}
	if err := svc.defaultLogin1Call("Suspend", false); err == nil {
		t.Fatal("defaultLogin1Call without a bus connection should fail")
	}
}

func TestSetProfileSysfsRejectsUnknownProfile(t *testing.T) {
	svc := &Service{
		backend:  "sysfs",
		profiles: []string{"performance", "power-saver"},
		sysfsSet: func(string) *exec.Cmd {
			t.Error("sysfsSet must not run for an unoffered profile")
			return nil
		},
	}
	if err := svc.SetProfile("balanced"); err == nil {
		t.Fatal("SetProfile(balanced) should fail synchronously when not offered")
	}
}

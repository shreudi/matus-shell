package power

import (
	"encoding/json"
	"fmt"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"

	"github.com/godbus/dbus/v5"

	"matus/internal/logger"
	"matus/internal/server"
)

const (
	modernDest  = "org.freedesktop.UPower.PowerProfiles"
	modernPath  = "/org/freedesktop/UPower/PowerProfiles"
	modernIface = "org.freedesktop.UPower.PowerProfiles"

	legacyDest  = "net.hadess.PowerProfiles"
	legacyPath  = "/net/hadess/PowerProfiles"
	legacyIface = "net.hadess.PowerProfiles"

	login1Dest  = "org.freedesktop.login1"
	login1Path  = "/org/freedesktop/login1"
	login1Iface = "org.freedesktop.login1.Manager"
)

// Service manages power profiles via system D-Bus with sysfs cpufreq fallback.
type Service struct {
	srv           *server.Server
	bus           *dbus.Conn
	backend       string
	dbusDest      string
	dbusPath      dbus.ObjectPath
	dbusIface     string
	activeProfile string
	profiles      []string
	sysfsPolicy   string

	// sysfsSet is injectable for tests; nil uses pkexec+cpupower.
	sysfsSet func(gov string) *exec.Cmd

	// login1Call performs a logind Manager call; injectable for tests,
	// nil uses the private system bus connection.
	login1Call func(method string, interactive bool) error

	mu   sync.RWMutex
	quit chan struct{}
}

// New creates and initializes the Power Service.
func New(srv *server.Server) *Service {
	s := &Service{
		srv:           srv,
		backend:       "none",
		activeProfile: "balanced",
		profiles:      []string{"balanced"},
		quit:          make(chan struct{}),
	}

	s.registerHandlers()
	s.init()

	return s
}

// Close disconnects D-Bus connection.
func (s *Service) Close() {
	close(s.quit)
	if s.bus != nil {
		_ = s.bus.Close()
	}
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("get_power_profile", func(client net.Conn, raw []byte) error {
		return s.srv.Reply(client, "power", s.Data())
	})

	s.srv.RegisterHandler("set_power_profile", func(client net.Conn, raw []byte) error {
		var req SetProfileRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		return s.SetProfile(req.Profile)
	})

	s.srv.RegisterHandler("session_action", func(client net.Conn, raw []byte) error {
		var req SessionActionRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		return s.SessionAction(req.SessionAction)
	})
}

// Data returns a snapshot of power profile state.
func (s *Service) Data() PowerData {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return PowerData{
		Available:     s.backend != "none",
		Backend:       s.backend,
		ActiveProfile: s.activeProfile,
		Profiles:      s.profiles,
	}
}

func (s *Service) broadcast() {
	if s.srv != nil {
		s.srv.Broadcast("power", s.Data())
	}
}

func (s *Service) init() {
	// 1. Try private D-Bus connection (safe to close in Close() without affecting global singleton)
	conn, err := dbus.ConnectSystemBus()
	if err == nil {
		s.bus = conn

		// Check modern interface first
		if s.tryDbusInterface(modernDest, modernPath, modernIface) {
			s.listenDbusSignals()
			return
		}

		// Check legacy interface
		if s.tryDbusInterface(legacyDest, legacyPath, legacyIface) {
			s.listenDbusSignals()
			return
		}
	}

	// 2. Fallback to sysfs cpufreq
	s.initSysfs()
}

func (s *Service) tryDbusInterface(dest, path, iface string) bool {
	obj := s.bus.Object(dest, dbus.ObjectPath(path))
	variant, err := obj.GetProperty(iface + ".ActiveProfile")
	if err != nil {
		return false
	}

	active, ok := variant.Value().(string)
	if !ok || active == "" {
		return false
	}

	var profilesList []string
	profilesVar, errP := obj.GetProperty(iface + ".Profiles")
	if errP == nil {
		if rawProfiles, ok := profilesVar.Value().([]map[string]dbus.Variant); ok {
			for _, p := range rawProfiles {
				if profVar, exists := p["Profile"]; exists {
					if profName, ok := profVar.Value().(string); ok {
						profilesList = append(profilesList, profName)
					}
				}
			}
		}
	}

	if len(profilesList) == 0 {
		profilesList = []string{"power-saver", "balanced", "performance"}
	}

	s.mu.Lock()
	s.backend = "dbus"
	s.dbusDest = dest
	s.dbusPath = dbus.ObjectPath(path)
	s.dbusIface = iface
	s.activeProfile = active
	s.profiles = profilesList
	s.mu.Unlock()

	logger.Infof("Power", "Connected via D-Bus (%s): active=%s, profiles=%v", dest, active, profilesList)
	s.broadcast()
	return true
}

func (s *Service) listenDbusSignals() {
	rule := fmt.Sprintf("type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path='%s'", s.dbusPath)
	s.bus.BusObject().Call("org.freedesktop.DBus.AddMatch", 0, rule)

	signals := make(chan *dbus.Signal, 10)
	s.bus.Signal(signals)

	go func() {
		for {
			select {
			case sig, ok := <-signals:
				if !ok {
					return
				}
				if len(sig.Body) >= 2 {
					if changed, ok := sig.Body[1].(map[string]dbus.Variant); ok {
						if activeVar, exists := changed["ActiveProfile"]; exists {
							if newProfile, ok := activeVar.Value().(string); ok && newProfile != "" {
								s.mu.Lock()
								if s.activeProfile != newProfile {
									s.activeProfile = newProfile
									s.mu.Unlock()
									logger.Infof("Power", "D-Bus signal: active profile changed to %s", newProfile)
									s.broadcast()
								} else {
									s.mu.Unlock()
								}
							}
						}
					}
				}
			case <-s.quit:
				return
			}
		}
	}()
}

func (s *Service) initSysfs() {
	matches, err := filepath.Glob("/sys/devices/system/cpu/cpufreq/policy*/scaling_available_governors")
	if err != nil || len(matches) == 0 {
		s.mu.Lock()
		s.backend = "none"
		s.mu.Unlock()
		logger.Infof("Power", "No power profiles or cpufreq governors found")
		s.broadcast()
		return
	}

	data, err := os.ReadFile(matches[0])
	if err != nil {
		s.mu.Lock()
		s.backend = "none"
		s.mu.Unlock()
		return
	}

	policyDir := filepath.Dir(matches[0])
	governors := strings.Fields(string(data))
	var profiles []string
	for _, g := range governors {
		p := GovernorToProfile(g)
		if !contains(profiles, p) {
			profiles = append(profiles, p)
		}
	}

	if len(profiles) == 0 {
		profiles = []string{"balanced"}
	}

	active := "balanced"
	if govData, err := os.ReadFile(filepath.Join(policyDir, "scaling_governor")); err == nil {
		active = GovernorToProfile(strings.TrimSpace(string(govData)))
	}

	s.mu.Lock()
	s.backend = "sysfs"
	s.sysfsPolicy = policyDir
	s.profiles = profiles
	s.activeProfile = active
	s.mu.Unlock()

	logger.Infof("Power", "Initialized sysfs cpufreq backend: active=%s, profiles=%v", active, profiles)
	s.broadcast()
}

// SetProfile updates active power profile via D-Bus or sysfs.
func (s *Service) SetProfile(profile string) error {
	s.mu.RLock()
	backend := s.backend
	dest := s.dbusDest
	path := s.dbusPath
	iface := s.dbusIface
	s.mu.RUnlock()

	if backend == "dbus" && s.bus != nil {
		obj := s.bus.Object(dest, path)
		call := obj.Call("org.freedesktop.DBus.Properties.Set", 0, iface, "ActiveProfile", dbus.MakeVariant(profile))
		if call.Err != nil {
			return fmt.Errorf("dbus set profile failed: %w", call.Err)
		}
		s.mu.Lock()
		s.activeProfile = profile
		s.mu.Unlock()
		s.broadcast()
		return nil
	}

	if backend == "sysfs" {
		// Validate synchronously so the IPC caller sees an immediate error
		// instead of a success ack for a profile the backend can never apply.
		s.mu.RLock()
		offered := contains(s.profiles, profile)
		s.mu.RUnlock()
		if !offered {
			return fmt.Errorf("profile %q not offered by sysfs backend (available: %v)", profile, s.profiles)
		}
		gov := ProfileToGovernor(profile)
		run := func() {
			set := s.sysfsSet
			if set == nil {
				set = defaultSysfsSet
			}
			if err := set(gov).Run(); err != nil {
				logger.Warnf("Power", "sysfs set governor %q failed: %v", gov, err)
				s.broadcast() // re-sync clients to the unchanged (truthful) state
				return
			}
			s.mu.Lock()
			s.activeProfile = profile
			s.mu.Unlock()
			s.broadcast()
		}
		if s.srv != nil {
			s.srv.Go(run)
		} else {
			go run()
		}
		return nil
	}

	return fmt.Errorf("no power profile backend available")
}

// SessionActionRequest describes an incoming logind session action.
// The wire key is "sessionAction", not "action": the IPC envelope already
// uses "action" for the verb ("session_action"), and MatusDaemonService.send
// merges params over it, so a second "action" key would clobber the verb.
type SessionActionRequest struct {
	SessionAction string `json:"sessionAction"`
}

// login1Methods maps session actions to org.freedesktop.login1.Manager methods.
var login1Methods = map[string]string{
	"poweroff":  "PowerOff",
	"reboot":    "Reboot",
	"suspend":   "Suspend",
	"hibernate": "Hibernate",
}

// SessionAction requests a logind power action (non-interactive, no polkit
// agent prompt). Validation is synchronous; the D-Bus call runs async via
// srv.Go so the client's read loop never blocks on it, and no mutex is held
// across the call. Failures are logged only — there is no systemctl fallback.
func (s *Service) SessionAction(action string) error {
	method, ok := login1Methods[action]
	if !ok {
		return fmt.Errorf("unsupported session action %q", action)
	}
	run := func() {
		call := s.login1Call
		if call == nil {
			call = s.defaultLogin1Call
		}
		if err := call(method, false); err != nil {
			logger.Errorf("Power", "logind %s failed: %v", method, err)
			return
		}
		logger.Infof("Power", "logind %s requested", method)
	}
	if s.srv != nil {
		s.srv.Go(run)
	} else {
		go run()
	}
	return nil
}

// defaultLogin1Call issues a Manager call on the private system bus
// connection (never the shared dbus.SystemBus() singleton).
func (s *Service) defaultLogin1Call(method string, interactive bool) error {
	if s.bus == nil {
		return fmt.Errorf("no system bus connection")
	}
	obj := s.bus.Object(login1Dest, login1Path)
	call := obj.Call(login1Iface+"."+method, 0, interactive)
	return call.Err
}

// GovernorToProfile maps Linux cpufreq governor to Matushell profile name.
func GovernorToProfile(gov string) string {
	switch strings.ToLower(strings.TrimSpace(gov)) {
	case "powersave":
		return "power-saver"
	case "performance":
		return "performance"
	default:
		return "balanced"
	}
}

// ProfileToGovernor maps Matushell profile name to Linux cpufreq governor.
func ProfileToGovernor(profile string) string {
	switch profile {
	case "power-saver":
		return "powersave"
	case "performance":
		return "performance"
	default:
		// shortcut: "ondemand" is absent on modern intel_pstate/amd-pstate
		// (only performance|powersave); balanced normally goes through the
		// D-Bus power-profiles-daemon path, and sysfs balanced fails the
		// offered-profile validation unless the kernel offers ondemand.
		// Revisit if sysfs ever becomes the primary backend.
		return "ondemand"
	}
}

// defaultSysfsSet builds the privileged governor-set command.
func defaultSysfsSet(gov string) *exec.Cmd {
	return exec.Command("pkexec", "cpupower", "frequency-set", "-g", gov)
}

func contains(slice []string, val string) bool {
	for _, item := range slice {
		if item == val {
			return true
		}
	}
	return false
}

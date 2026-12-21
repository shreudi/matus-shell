package display

import (
	"bytes"
	"context"
	"encoding/binary"
	"encoding/json"
	"fmt"
	"math"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/godbus/dbus/v5"
	"golang.org/x/sys/unix"

	"matus/internal/logger"
	"matus/internal/server"
)

var (
	i2cBusRegex = regexp.MustCompile(`I2C bus:\s*/dev/i2c-([0-9]+)`)
)

const (
	ddcutilTimeout  = 30 * time.Second // I2C detects/writes are slow; still bounded
	shortTimeout    = 5 * time.Second
	maxCaptureBytes = 64 << 10 // ddcutil/asdbctl replies are a few lines at most
)

// cappedBuffer drains a pipe without retaining more than max bytes, so a
// flooding subprocess neither blocks on a full pipe nor grows daemon RSS.
type cappedBuffer struct {
	mu    sync.Mutex
	buf   []byte
	total int
	max   int
}

func (b *cappedBuffer) Write(p []byte) (int, error) {
	b.mu.Lock()
	defer b.mu.Unlock()
	b.total += len(p)
	if room := b.max - len(b.buf); room > 0 {
		b.buf = append(b.buf, p[:min(room, len(p))]...)
	}
	return len(p), nil
}

func (b *cappedBuffer) exceeded() bool {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.total > b.max
}

func (b *cappedBuffer) Bytes() []byte {
	b.mu.Lock()
	defer b.mu.Unlock()
	return append([]byte(nil), b.buf...)
}

func outputWithTimeout(timeout time.Duration, name string, args ...string) ([]byte, error) {
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, name, args...)
	buf := &cappedBuffer{max: maxCaptureBytes}
	cmd.Stdout = buf
	err := cmd.Run()
	if buf.exceeded() {
		return nil, fmt.Errorf("%s output exceeds %d bytes", name, maxCaptureBytes)
	}
	return buf.Bytes(), err
}

func runWithTimeout(timeout time.Duration, name string, args ...string) error {
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	return exec.CommandContext(ctx, name, args...).Run()
}

// Service coordinates display brightness probing, logind D-Bus / sysfs writes, debounced DDC writes, and state broadcast.
type Service struct {
	srv             *server.Server
	backend         string
	available       bool
	brightness      int
	backlightDevice string
	backlightMax    int
	ddcBus          string
	dbusConn        *dbus.Conn
	stopFd          int
	mu              sync.RWMutex
	ddcQueue        chan int
	quit            chan struct{}
	closeOnce       sync.Once
	wg              sync.WaitGroup
}

// New creates and initializes the Display Service.
func New(srv *server.Server) *Service {
	stopFd, err := unix.Eventfd(0, unix.EFD_NONBLOCK|unix.EFD_CLOEXEC)
	if err != nil {
		logger.Warnf("Display", "Failed to create stop eventfd: %v", err)
		stopFd = -1
	}

	var dbusConn *dbus.Conn
	if conn, err := dbus.ConnectSystemBus(); err == nil {
		dbusConn = conn
	} else {
		logger.Debugf("Display", "System D-Bus unavailable: %v", err)
	}

	s := &Service{
		srv:      srv,
		backend:  "none",
		dbusConn: dbusConn,
		stopFd:   stopFd,
		ddcQueue: make(chan int, 10),
		quit:     make(chan struct{}),
	}

	s.registerHandlers()
	s.startDDCWorker()

	// Fast-path sysfs backlight probe first (<1ms, no forks); fall back to
	// slow external probes (asdbctl / ddcutil) asynchronously.
	if !s.probeSysfsBacklight() {
		go s.probeExternal()
	}

	// Start sysfs inotify watcher for hardware backlight changes
	s.wg.Add(1)
	go s.watchSysfsBacklight()

	return s
}

// Close terminates background workers and D-Bus connections cleanly.
func (s *Service) Close() {
	s.closeOnce.Do(func() {
		close(s.quit)

		// Wake up polling goroutines via stopFd
		if s.stopFd >= 0 {
			var b [8]byte
			binary.LittleEndian.PutUint64(b[:], 1)
			_, _ = unix.Write(s.stopFd, b[:])
		}

		s.wg.Wait()

		if s.stopFd >= 0 {
			_ = unix.Close(s.stopFd)
		}

		if s.dbusConn != nil {
			_ = s.dbusConn.Close()
		}
	})
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("get_display", func(client net.Conn, raw []byte) error {
		return s.srv.Reply(client, "display", s.Data())
	})

	s.srv.RegisterHandler("set_brightness", func(client net.Conn, raw []byte) error {
		var req SetBrightnessRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.SetBrightness(req.Percent)
		return nil
	})
}

// Data returns a snapshot of current display state.
func (s *Service) Data() DisplayData {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return DisplayData{
		Available:  s.available,
		Backend:    s.backend,
		Brightness: s.brightness,
	}
}

func (s *Service) broadcast() {
	if s.srv != nil {
		s.srv.Broadcast("display", s.Data())
	}
}

func (s *Service) probeExternal() {
	// Try asdbctl (Apple Studio Display)
	if out, err := outputWithTimeout(shortTimeout, "asdbctl", "get"); err == nil {
		trimmed := strings.TrimSpace(string(out))
		if val, err := strconv.Atoi(trimmed); err == nil && val >= 0 {
			pct := int(math.Round(float64(val) * 100.0 / 101.0))
			s.mu.Lock()
			s.backend = "asdbctl"
			s.available = true
			s.brightness = pct
			s.mu.Unlock()
			logger.Infof("Display", "Probed backend: asdbctl (brightness: %d%%)", pct)
			s.broadcast()
			return
		}
	}

	// Try ddcutil (external DDC/CI monitor)
	if out, err := outputWithTimeout(ddcutilTimeout, "ddcutil", "detect", "--brief"); err == nil {
		matches := i2cBusRegex.FindSubmatch(out)
		if len(matches) > 1 {
			bus := string(matches[1])
			s.mu.Lock()
			s.backend = "ddcutil"
			s.ddcBus = bus
			s.mu.Unlock()

			// Read current brightness
			if vcpOut, err := outputWithTimeout(ddcutilTimeout, "ddcutil", "-b", bus, "getvcp", "10", "--brief"); err == nil {
				if cur, max, ok := ParseDDCBrightness(vcpOut); ok {
					pct := RawToPercent(cur, max)
					s.mu.Lock()
					s.available = true
					s.brightness = pct
					s.mu.Unlock()
					logger.Infof("Display", "Probed backend: ddcutil (bus %s, brightness: %d%%)", bus, pct)
					s.broadcast()
					return
				}
			}
		}
	}

	s.mu.Lock()
	s.backend = "none"
	s.available = false
	s.brightness = 0
	s.mu.Unlock()
	logger.Infof("Display", "No supported brightness backend found")
	s.broadcast()
}

func (s *Service) probeSysfsBacklight() bool {
	backlightDir := "/sys/class/backlight"
	entries, err := os.ReadDir(backlightDir)
	if err != nil || len(entries) == 0 {
		return false
	}

	for _, entry := range entries {
		device := entry.Name()
		devPath := filepath.Join(backlightDir, device)
		maxData, errMax := os.ReadFile(filepath.Join(devPath, "max_brightness"))
		if errMax != nil {
			continue
		}

		maxVal, errAtoi := strconv.Atoi(strings.TrimSpace(string(maxData)))
		if errAtoi != nil || maxVal <= 0 {
			continue
		}

		curVal, errCur := readBacklightCurrent(devPath)
		if errCur != nil {
			curVal = maxVal
		}

		pct := RawToPercent(curVal, maxVal)
		s.mu.Lock()
		s.backend = "backlight"
		s.backlightDevice = device
		s.backlightMax = maxVal
		s.brightness = pct
		s.available = true
		s.mu.Unlock()

		logger.Infof("Display", "Probed backend: backlight (dev %s, max %d, brightness: %d%%)", device, maxVal, pct)
		s.broadcast()
		return true
	}

	return false
}

func readBacklightCurrent(devPath string) (int, error) {
	// Prefer actual_brightness if present, otherwise brightness
	data, err := os.ReadFile(filepath.Join(devPath, "actual_brightness"))
	if err != nil {
		data, err = os.ReadFile(filepath.Join(devPath, "brightness"))
		if err != nil {
			return 0, err
		}
	}
	return strconv.Atoi(strings.TrimSpace(string(data)))
}

func (s *Service) startDDCWorker() {
	s.wg.Add(1)
	go func() {
		defer s.wg.Done()
		lastQueued := -1
		var timer *time.Timer
		var timerC <-chan time.Time

		for {
			select {
			case val := <-s.ddcQueue:
				lastQueued = val
				if timer == nil {
					timer = time.NewTimer(400 * time.Millisecond)
					timerC = timer.C
				} else {
					if !timer.Stop() {
						select {
						case <-timer.C:
						default:
						}
					}
					timer.Reset(400 * time.Millisecond)
					timerC = timer.C
				}
			case <-timerC:
				timer = nil
				timerC = nil
				if lastQueued >= 0 {
					s.mu.RLock()
					bus := s.ddcBus
					s.mu.RUnlock()
					if bus != "" {
						_ = runWithTimeout(ddcutilTimeout, "ddcutil", "-b", bus, "setvcp", "10", strconv.Itoa(lastQueued))
					}
					lastQueued = -1
				}
			case <-s.quit:
				if timer != nil {
					timer.Stop()
				}
				return
			}
		}
	}()
}

// SetBrightness updates brightness and issues commands to the appropriate backend.
func (s *Service) SetBrightness(percent int) {
	if percent < 1 {
		percent = 1
	} else if percent > 100 {
		percent = 100
	}

	s.mu.Lock()
	if s.brightness == percent || !s.available {
		s.mu.Unlock()
		return
	}
	s.brightness = percent
	backend := s.backend
	device := s.backlightDevice
	maxVal := s.backlightMax
	s.mu.Unlock()

	s.broadcast()

	switch backend {
	case "asdbctl":
		go func() {
			_ = runWithTimeout(shortTimeout, "asdbctl", "set", strconv.Itoa(percent))
		}()
	case "ddcutil":
		select {
		case s.ddcQueue <- percent:
		default:
			// Drain old item and update with newest
			select {
			case <-s.ddcQueue:
			default:
			}
			s.ddcQueue <- percent
		}
	case "backlight":
		go s.setBacklightBrightness(device, maxVal, percent)
	}
}

func (s *Service) setBacklightBrightness(device string, maxVal, percent int) {
	raw := PercentToRaw(percent, maxVal)

	// 1. Primary: logind D-Bus (unprivileged, 0 forks)
	if s.dbusConn != nil {
		obj := s.dbusConn.Object("org.freedesktop.login1", "/org/freedesktop/login1/session/auto")
		call := obj.Call("org.freedesktop.login1.Session.SetBrightness", 0, "backlight", device, uint32(raw))
		if call.Err == nil {
			logger.Debugf("Display", "logind SetBrightness(%s, %d) succeeded", device, raw)
			return
		}
		logger.Debugf("Display", "logind SetBrightness failed: %v; falling back to direct write", call.Err)
	}

	// 2. Secondary: direct sysfs write
	devPath := filepath.Join("/sys/class/backlight", device, "brightness")
	if err := os.WriteFile(devPath, []byte(strconv.Itoa(raw)), 0644); err == nil {
		logger.Debugf("Display", "Direct sysfs write to %s succeeded", devPath)
		return
	}

	// 3. Tertiary fallback: brightnessctl — pass absolute raw (never %) so its own rounding can't land on 0 and kill the panel
	if err := runWithTimeout(shortTimeout, "brightnessctl", "s", strconv.Itoa(raw)); err != nil {
		logger.Warnf("Display", "brightnessctl fallback failed: %v", err)
	}
}

func (s *Service) watchSysfsBacklight() {
	defer s.wg.Done()

	backlightDir := "/sys/class/backlight"
	inotifyFd, err := unix.InotifyInit1(unix.IN_CLOEXEC | unix.IN_NONBLOCK)
	if err != nil {
		logger.Debugf("Display", "Failed to initialize inotify for backlight: %v", err)
		inotifyFd = -1
	} else {
		defer func() {
			_ = unix.Close(inotifyFd)
		}()
		// Watch /sys/class/backlight for creation/removal
		_, _ = unix.InotifyAddWatch(inotifyFd, backlightDir, unix.IN_CREATE|unix.IN_DELETE|unix.IN_MODIFY)
	}

	pollFds := []unix.PollFd{}
	if inotifyFd >= 0 {
		pollFds = append(pollFds, unix.PollFd{Fd: int32(inotifyFd), Events: unix.POLLIN})
	}
	if s.stopFd >= 0 {
		pollFds = append(pollFds, unix.PollFd{Fd: int32(s.stopFd), Events: unix.POLLIN})
	}

	buf := make([]byte, 4096)

	for {
		select {
		case <-s.quit:
			return
		default:
		}

		// Block indefinitely (-1) when not using sysfs backlight (0 idle wakeups/sec).
		// Only poll at 500ms when a sysfs backlight device is active.
		s.mu.RLock()
		isBacklight := s.backend == "backlight"
		s.mu.RUnlock()

		timeout := -1
		if isBacklight {
			timeout = 500
		}

		nEvents, err := unix.Poll(pollFds, timeout)
		if err != nil {
			if err == unix.EINTR {
				continue
			}
			return
		}

		if nEvents == 0 {
			if isBacklight {
				s.checkSysfsBrightnessChange()
			}
			continue
		}

		// Check stop notification
		if s.stopFd >= 0 {
			for _, p := range pollFds {
				if p.Fd == int32(s.stopFd) && (p.Revents&unix.POLLIN) != 0 {
					return
				}
			}
		}

		if inotifyFd >= 0 {
			for _, p := range pollFds {
				if p.Fd == int32(inotifyFd) && (p.Revents&unix.POLLIN) != 0 {
					n, err := unix.Read(inotifyFd, buf)
					if err == nil && n > 0 {
						s.checkSysfsBrightnessChange()
					}
				}
			}
		}
	}
}

func (s *Service) checkSysfsBrightnessChange() {
	s.mu.RLock()
	backend := s.backend
	device := s.backlightDevice
	maxVal := s.backlightMax
	curPct := s.brightness
	s.mu.RUnlock()

	if backend != "backlight" || device == "" || maxVal <= 0 {
		// If no backlight device probed yet, check if one appeared
		if backend == "none" {
			_ = s.probeSysfsBacklight()
		}
		return
	}

	devPath := filepath.Join("/sys/class/backlight", device)
	raw, err := readBacklightCurrent(devPath)
	if err != nil {
		return
	}

	newPct := RawToPercent(raw, maxVal)
	if newPct != curPct {
		s.mu.Lock()
		s.brightness = newPct
		s.mu.Unlock()
		logger.Debugf("Display", "External backlight change detected on %s: %d%%", device, newPct)
		s.broadcast()
	}
}

// PercentToRaw converts a 1-100 percentage to a raw backlight integer.
func PercentToRaw(percent, maxBrightness int) int {
	if maxBrightness <= 0 {
		return percent
	}
	if percent < 1 {
		percent = 1
	}
	if percent >= 100 {
		return maxBrightness
	}
	raw := int(math.Round(float64(percent) / 100.0 * float64(maxBrightness)))
	if raw < 1 {
		raw = 1
	}
	if raw > maxBrightness {
		raw = maxBrightness
	}
	return raw
}

// RawToPercent converts a raw backlight integer to a 1-100 percentage.
func RawToPercent(raw, maxBrightness int) int {
	if maxBrightness <= 0 {
		return raw
	}
	if raw <= 0 {
		return 1
	}
	if raw >= maxBrightness {
		return 100
	}
	pct := int(math.Round(float64(raw) / float64(maxBrightness) * 100.0))
	if pct < 1 {
		pct = 1
	}
	if pct > 100 {
		pct = 100
	}
	return pct
}

// ParseDDCDetectBus extracts the I2C bus number from ddcutil detect brief output.
func ParseDDCDetectBus(output []byte) string {
	matches := i2cBusRegex.FindSubmatch(output)
	if len(matches) > 1 {
		return string(matches[1])
	}
	return ""
}

// ParseDDCBrightness extracts current and max values from ddcutil getvcp brief output.
func ParseDDCBrightness(output []byte) (cur, max int, ok bool) {
	fields := bytes.Fields(output)
	if len(fields) >= 5 {
		c, errC := strconv.Atoi(string(fields[3]))
		m, errM := strconv.Atoi(string(fields[4]))
		if errC == nil && errM == nil && m > 0 {
			return c, m, true
		}
	}
	return 0, 0, false
}

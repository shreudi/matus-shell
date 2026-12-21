package keyboard

import (
	"encoding/binary"
	"net"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"syscall"
	"time"
	"unsafe"

	"golang.org/x/sys/unix"

	"matus/internal/logger"
	"matus/internal/server"
)

const (
	evKeyType     = 0x01
	evLedType     = 0x11
	keyCapslock   = 58
	keyNumlock    = 69
	ledNumLock    = 0x00
	ledCaps       = 0x01
	keyStatePress = 1

	// some delay so it doesnt detect multiple presses from the same physical keypress on multiple devices
	toggleDedupeWindow = 80 * time.Millisecond

	// sysfsFallbackPollMs is the epoll timeout used only when no evdev devices are open.
	sysfsFallbackPollMs = 350

	// Linux ioctl constants for evdev
	ioctlEvBit0      = 0x80044520 // EVIOCGBIT(0, 4)
	ioctlLedBit      = 0x80014519 // EVIOCGLED(1)
	ioctlLedBitQuery = 0x80014531 // EVIOCGBIT(EV_LED, 1)
)

func ioctl(fd int, req uint, arg unsafe.Pointer) error {
	_, _, errno := syscall.Syscall(syscall.SYS_IOCTL, uintptr(fd), uintptr(req), uintptr(arg))
	if errno != 0 {
		return errno
	}
	return nil
}

// Service monitors hardware keyboard lock states via a single epoll loop over evdev/inotify,
// falling back to cached sysfs LED polling only when no evdev devices are open.
type Service struct {
	srv          *server.Server
	sysfsPath    string
	available    bool
	capsLock     bool
	numLock      bool
	devices      map[string]*os.File
	fdToPath     map[int]string
	devicePaths  map[string]bool
	lastToggle   map[uint16]time.Time
	epollFd      int
	stopFd       int
	sysfsCacheMu sync.Mutex
	sysfsCached  bool
	capsLedPaths []string
	numLedPaths  []string
	mu           sync.RWMutex
	quit         chan struct{}
	closeOnce    sync.Once
	wg           sync.WaitGroup
}

// New creates and starts the Keyboard Lock Service.
func New(srv *server.Server) *Service {
	stopFd, err := unix.Eventfd(0, unix.EFD_NONBLOCK|unix.EFD_CLOEXEC)
	if err != nil {
		logger.Warnf("Keyboard", "Failed to create stop eventfd: %v", err)
		stopFd = -1
	}

	epollFd, err := unix.EpollCreate1(unix.EPOLL_CLOEXEC)
	if err != nil {
		logger.Errorf("Keyboard", "Failed to create epoll fd: %v; keyboard monitoring disabled (no polling fallback)", err)
		epollFd = -1
	}

	s := &Service{
		srv:         srv,
		sysfsPath:   "/sys/class/leds",
		devices:     make(map[string]*os.File),
		fdToPath:    make(map[int]string),
		devicePaths: make(map[string]bool),
		lastToggle:  make(map[uint16]time.Time),
		epollFd:     epollFd,
		stopFd:      stopFd,
		quit:        make(chan struct{}),
	}

	s.registerHandlers()
	s.init()

	return s
}

// Close stops the epoll event loop and closes all file descriptors cleanly.
func (s *Service) Close() {
	s.closeOnce.Do(func() {
		close(s.quit)

		// Wake up the epoll loop via stopFd
		if s.stopFd >= 0 {
			var b [8]byte
			binary.LittleEndian.PutUint64(b[:], 1)
			_, _ = unix.Write(s.stopFd, b[:])
		}

		s.wg.Wait()

		if s.stopFd >= 0 {
			_ = unix.Close(s.stopFd)
		}
		if s.epollFd >= 0 {
			_ = unix.Close(s.epollFd)
		}
	})
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("get_keyboard_locks", func(client net.Conn, raw []byte) error {
		return s.srv.Reply(client, "keyboard_locks", s.Data())
	})
}

// Data returns a snapshot of current keyboard lock states.
func (s *Service) Data() KeyboardLocksData {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return KeyboardLocksData{
		Available: s.available,
		CapsLock:  s.capsLock,
		NumLock:   s.numLock,
	}
}

func (s *Service) broadcast() {
	if s.srv != nil {
		s.srv.Broadcast("keyboard_locks", s.Data())
	}
}

func (s *Service) updateLocks(caps, num bool) {
	s.mu.Lock()
	changed := (s.capsLock != caps) || (s.numLock != num) || !s.available
	s.capsLock = caps
	s.numLock = num
	s.available = true
	s.mu.Unlock()

	if changed {
		logger.Infof("Keyboard", "Lock states updated: CapsLock=%v, NumLock=%v", caps, num)
		s.broadcast()
	}
}

func (s *Service) updateCapsLock(caps bool) {
	s.mu.Lock()
	changed := (s.capsLock != caps) || !s.available
	s.capsLock = caps
	s.available = true
	num := s.numLock
	s.mu.Unlock()

	if changed {
		logger.Infof("Keyboard", "Lock states updated: CapsLock=%v, NumLock=%v", caps, num)
		s.broadcast()
	}
}

func (s *Service) updateNumLock(num bool) {
	s.mu.Lock()
	changed := (s.numLock != num) || !s.available
	s.numLock = num
	s.available = true
	caps := s.capsLock
	s.mu.Unlock()

	if changed {
		logger.Infof("Keyboard", "Lock states updated: CapsLock=%v, NumLock=%v", caps, num)
		s.broadcast()
	}
}

func (s *Service) init() {
	// 1. Initial query from evdev or sysfs
	caps, num, ok := s.probeInitialState()
	if ok {
		s.mu.Lock()
		s.available = true
		s.capsLock = caps
		s.numLock = num
		s.mu.Unlock()
		logger.Infof("Keyboard", "Initial lock state: CapsLock=%v, NumLock=%v", caps, num)
		s.broadcast()
	}

	// 2. Scan and register evdev devices on epollFd
	s.scanAndMonitorEvdev()

	// 3. Start single epoll event loop (evdev + inotify hotplug + sysfs fallback when 0 devices)
	if s.epollFd >= 0 {
		s.wg.Add(1)
		go s.eventLoop()
	}
}

// claimToggle admits one optimistic toggle per lock key within the dedupe
// window so the same physical press can arrive on several evdev nodes at once.
func (s *Service) claimToggle(code uint16) bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	now := time.Now()
	if now.Sub(s.lastToggle[code]) < toggleDedupeWindow {
		return false
	}
	s.lastToggle[code] = now
	return true
}

func (s *Service) probeCurrentState() (caps, num, ok bool) {
	// 1. Try reading LED state from open evdev devices
	s.mu.RLock()
	defer s.mu.RUnlock()

	for _, f := range s.devices {
		// Only trust nodes that actually expose the caps/num LED bits, otherwise a
		// random LED-less device (map order) reports false state every probe.
		var ledBits byte
		if err := ioctl(int(f.Fd()), ioctlLedBitQuery, unsafe.Pointer(&ledBits)); err != nil {
			continue
		}
		if ledBits&(1<<ledCaps) == 0 && ledBits&(1<<ledNumLock) == 0 {
			continue
		}
		var ledByte byte
		if err := ioctl(int(f.Fd()), ioctlLedBit, unsafe.Pointer(&ledByte)); err == nil {
			return (ledByte & (1 << ledCaps)) != 0, (ledByte & (1 << ledNumLock)) != 0, true
		}
	}

	// 2. Fallback to sysfs
	return s.readSysfsState()
}

func (s *Service) probeInitialState() (caps, num, ok bool) {
	return s.probeCurrentState()
}

func (s *Service) invalidateSysfsCache() {
	s.sysfsCacheMu.Lock()
	s.sysfsCached = false
	s.capsLedPaths = nil
	s.numLedPaths = nil
	s.sysfsCacheMu.Unlock()
}

func (s *Service) getSysfsLedPaths(forceRefresh bool) (capsPaths, numPaths []string) {
	basePath := s.sysfsPath
	if basePath == "" {
		basePath = "/sys/class/leds"
	}

	s.sysfsCacheMu.Lock()
	defer s.sysfsCacheMu.Unlock()

	if !s.sysfsCached || forceRefresh {
		s.capsLedPaths, _ = filepath.Glob(filepath.Join(basePath, "*::capslock/brightness"))
		s.numLedPaths, _ = filepath.Glob(filepath.Join(basePath, "*::numlock/brightness"))
		s.sysfsCached = true
	}
	return s.capsLedPaths, s.numLedPaths
}

func (s *Service) readSysfsState() (caps, num, ok bool) {
	capsPaths, numPaths := s.getSysfsLedPaths(false)
	caps, num, ok, hadErr := readSysfsPaths(capsPaths, numPaths)
	if hadErr {
		// Re-glob once on read error (e.g., hotplugged/removed LED path).
		capsPaths, numPaths = s.getSysfsLedPaths(true)
		caps, num, ok, _ = readSysfsPaths(capsPaths, numPaths)
	}
	return caps, num, ok
}

func readSysfsPaths(capsPaths, numPaths []string) (caps, num, found, hadErr bool) {
	for _, p := range capsPaths {
		data, err := os.ReadFile(p)
		if err != nil {
			hadErr = true
			continue
		}
		found = true
		if strings.TrimSpace(string(data)) == "1" {
			caps = true
			break
		}
	}

	for _, p := range numPaths {
		data, err := os.ReadFile(p)
		if err != nil {
			hadErr = true
			continue
		}
		found = true
		if strings.TrimSpace(string(data)) == "1" {
			num = true
			break
		}
	}

	return caps, num, found, hadErr
}

func (s *Service) scanAndMonitorEvdev() {
	if s.epollFd < 0 {
		return
	}
	select {
	case <-s.quit:
		return
	default:
	}

	matches, err := filepath.Glob("/dev/input/event*")
	if err != nil {
		return
	}

	for _, devPath := range matches {
		select {
		case <-s.quit:
			return
		default:
		}

		s.mu.Lock()
		if s.devicePaths[devPath] {
			s.mu.Unlock()
			continue
		}
		s.devicePaths[devPath] = true
		s.mu.Unlock()

		f, err := os.Open(devPath)
		if err != nil {
			s.mu.Lock()
			delete(s.devicePaths, devPath)
			s.mu.Unlock()
			continue
		}

		var evBits uint32
		if err := ioctl(int(f.Fd()), ioctlEvBit0, unsafe.Pointer(&evBits)); err != nil {
			_ = f.Close()
			s.mu.Lock()
			delete(s.devicePaths, devPath)
			s.mu.Unlock()
			continue
		}

		hasKey := (evBits & (1 << evKeyType)) != 0
		if !hasKey {
			_ = f.Close()
			s.mu.Lock()
			delete(s.devicePaths, devPath)
			s.mu.Unlock()
			continue
		}

		fd := int(f.Fd())
		if err := unix.SetNonblock(fd, true); err != nil {
			_ = f.Close()
			s.mu.Lock()
			delete(s.devicePaths, devPath)
			s.mu.Unlock()
			continue
		}

		ev := &unix.EpollEvent{
			Events: unix.EPOLLIN,
			Fd:     int32(fd),
		}
		if err := unix.EpollCtl(s.epollFd, unix.EPOLL_CTL_ADD, fd, ev); err != nil {
			_ = f.Close()
			s.mu.Lock()
			delete(s.devicePaths, devPath)
			s.mu.Unlock()
			continue
		}

		s.mu.Lock()
		select {
		case <-s.quit:
			s.mu.Unlock()
			_ = unix.EpollCtl(s.epollFd, unix.EPOLL_CTL_DEL, fd, nil)
			_ = f.Close()
			return
		default:
		}
		s.devices[devPath] = f
		s.fdToPath[fd] = devPath
		s.mu.Unlock()
	}
}

func (s *Service) removeDeviceByFd(fd int) {
	_ = unix.EpollCtl(s.epollFd, unix.EPOLL_CTL_DEL, fd, nil)

	s.mu.Lock()
	devPath, ok := s.fdToPath[fd]
	if ok {
		delete(s.fdToPath, fd)
		if f, exists := s.devices[devPath]; exists {
			delete(s.devices, devPath)
			_ = f.Close()
		}
		delete(s.devicePaths, devPath)
	}
	s.mu.Unlock()
}

func (s *Service) closeAllDevices() {
	s.mu.Lock()
	for fd, devPath := range s.fdToPath {
		_ = unix.EpollCtl(s.epollFd, unix.EPOLL_CTL_DEL, fd, nil)
		if f, exists := s.devices[devPath]; exists {
			_ = f.Close()
			delete(s.devices, devPath)
		}
		delete(s.devicePaths, devPath)
		delete(s.fdToPath, fd)
	}
	s.mu.Unlock()
}

func (s *Service) handleEvdevReadable(fd int, buf []byte, eventSize, timeValSize int) {
	for {
		n, err := unix.Read(fd, buf)
		if err != nil {
			if err == unix.EAGAIN || err == unix.EWOULDBLOCK {
				return
			}
			if err == unix.EINTR {
				continue
			}
			s.removeDeviceByFd(fd)
			return
		}
		if n == 0 {
			s.removeDeviceByFd(fd)
			return
		}

		for i := 0; i+eventSize <= n; i += eventSize {
			offset := i + timeValSize
			evType := binary.LittleEndian.Uint16(buf[offset : offset+2])
			evCode := binary.LittleEndian.Uint16(buf[offset+2 : offset+4])
			evVal := int32(binary.LittleEndian.Uint32(buf[offset+4 : offset+8]))

			if evType == evKeyType && evVal == keyStatePress {
				switch evCode {
				case keyCapslock:
					if !s.claimToggle(evCode) {
						continue
					}
					// Immediate optimistic toggle for 0ms latency; Do NOT reconcile
					// with a delayed probe: with several LED-capable keyboards the
					// probe can read the wrong device's LED and flip the state back.
					s.mu.RLock()
					next := !s.capsLock
					s.mu.RUnlock()
					s.updateCapsLock(next)
				case keyNumlock:
					if !s.claimToggle(evCode) {
						continue
					}
					s.mu.RLock()
					next := !s.numLock
					s.mu.RUnlock()
					s.updateNumLock(next)
				}
			} else if evType == evLedType {
				switch evCode {
				case ledCaps:
					s.updateCapsLock(evVal != 0)
				case ledNumLock:
					s.updateNumLock(evVal != 0)
				}
			}
		}
	}
}

func (s *Service) eventLoop() {
	defer func() {
		s.closeAllDevices()
		s.wg.Done()
	}()

	if s.stopFd >= 0 {
		_ = unix.EpollCtl(s.epollFd, unix.EPOLL_CTL_ADD, s.stopFd, &unix.EpollEvent{
			Events: unix.EPOLLIN,
			Fd:     int32(s.stopFd),
		})
	}

	inotifyFd, err := unix.InotifyInit1(unix.IN_CLOEXEC | unix.IN_NONBLOCK)
	if err != nil {
		logger.Warnf("Keyboard", "Failed to initialize inotify: %v", err)
		inotifyFd = -1
	} else {
		defer func() {
			_ = unix.EpollCtl(s.epollFd, unix.EPOLL_CTL_DEL, inotifyFd, nil)
			_ = unix.Close(inotifyFd)
		}()
		_, _ = unix.InotifyAddWatch(inotifyFd, "/dev/input", unix.IN_CREATE|unix.IN_DELETE)
		_ = unix.EpollCtl(s.epollFd, unix.EPOLL_CTL_ADD, inotifyFd, &unix.EpollEvent{
			Events: unix.EPOLLIN,
			Fd:     int32(inotifyFd),
		})
	}

	// Event struct sizing: 24 bytes on 64-bit, 16 bytes on 32-bit
	var timeVal syscall.Timeval
	timeValSize := int(unsafe.Sizeof(timeVal))
	eventSize := timeValSize + 2 + 2 + 4
	evBuf := make([]byte, eventSize*16)
	inotifyBuf := make([]byte, 4096)
	events := make([]unix.EpollEvent, 32)

	for {
		select {
		case <-s.quit:
			return
		default:
		}

		// Block indefinitely (-1) when evdev devices are open (0 idle wakeups/sec).
		// Fall back to periodic sysfs polling only when no evdev devices are open.
		s.mu.RLock()
		hasDevices := len(s.devices) > 0
		s.mu.RUnlock()

		timeout := -1
		if !hasDevices {
			timeout = sysfsFallbackPollMs
		}

		n, err := unix.EpollWait(s.epollFd, events, timeout)
		if err != nil {
			if err == unix.EINTR {
				continue
			}
			return
		}

		if n == 0 {
			// Timeout reached while in sysfs fallback mode (no evdev devices open).
			if caps, num, ok := s.readSysfsState(); ok {
				s.updateLocks(caps, num)
			}
			continue
		}

		for i := 0; i < n; i++ {
			fd := int(events[i].Fd)
			revents := events[i].Events

			if s.stopFd >= 0 && fd == s.stopFd {
				return
			}

			if inotifyFd >= 0 && fd == inotifyFd {
				for {
					rn, rerr := unix.Read(inotifyFd, inotifyBuf)
					if rerr != nil || rn <= 0 {
						break
					}
				}
				s.invalidateSysfsCache()
				s.scanAndMonitorEvdev()
				if caps, num, ok := s.readSysfsState(); ok {
					s.updateLocks(caps, num)
				}
				continue
			}

			if (revents & (unix.EPOLLERR | unix.EPOLLHUP)) != 0 {
				s.removeDeviceByFd(fd)
				continue
			}

			if (revents & unix.EPOLLIN) != 0 {
				s.handleEvdevReadable(fd, evBuf, eventSize, timeValSize)
			}
		}
	}
}

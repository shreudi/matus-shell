package cava

import (
	"bufio"
	"encoding/json"
	"fmt"
	"math"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"time"

	"matus/internal/logger"
	"matus/internal/server"
)

const (
	smoothFactor = 0.10
)

// Service supervises the Cava process, parses audio bar frames, and streams data.
type Service struct {
	srv            *server.Server
	configPath     string
	bars           int
	fps            int
	source         string
	refCount       int
	cmd            *exec.Cmd
	prevData       []float64
	rawScratch     []float64
	nextScratch    []float64
	prevBroadcast  []float64
	frameBuf       []byte
	silenceCounter int
	isSilent       bool
	active         bool
	silenceTimer   *time.Timer
	mu             sync.RWMutex
	quit           chan struct{}
}

// New creates and initializes the Cava Service.
func New(srv *server.Server) *Service {
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}

	cacheDir := filepath.Join(home, ".cache", "matushell")
	_ = os.MkdirAll(cacheDir, 0755)
	configPath := filepath.Join(cacheDir, "cava.conf")

	s := &Service{
		srv:           srv,
		configPath:    configPath,
		bars:          32,
		fps:           60,
		source:        "auto",
		isSilent:      true,
		active:        false,
		rawScratch:    make([]float64, 0, 128),
		nextScratch:   make([]float64, 32),
		prevData:      make([]float64, 32),
		prevBroadcast: make([]float64, 32),
		frameBuf:      make([]byte, 0, 512),
		quit:          make(chan struct{}),
	}

	s.registerHandlers()
	return s
}

// Close stops cava process on daemon shutdown.
func (s *Service) Close() {
	s.mu.Lock()
	if s.cmd != nil && s.cmd.Process != nil {
		_ = s.cmd.Process.Kill()
		s.cmd = nil
	}
	if s.silenceTimer != nil {
		s.silenceTimer.Stop()
	}
	s.mu.Unlock()
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("get_cava", func(client net.Conn, raw []byte) error {
		return s.srv.Reply(client, "cava_state", s.State())
	})

	s.srv.RegisterHandler("cava_retain", func(client net.Conn, raw []byte) error {
		s.Retain()
		return nil
	})

	s.srv.RegisterHandler("cava_release", func(client net.Conn, raw []byte) error {
		s.Release()
		return nil
	})

	s.srv.RegisterHandler("cava_configure", func(client net.Conn, raw []byte) error {
		var req CavaConfig
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.Configure(req)
		return nil
	})
}

// State returns current active and silence flags.
func (s *Service) State() CavaState {
	s.mu.RLock()
	defer s.mu.RUnlock()
	var bars []float64
	if len(s.prevData) > 0 {
		bars = make([]float64, len(s.prevData))
		copy(bars, s.prevData)
	}
	return CavaState{
		Bars:     bars,
		IsSilent: s.isSilent,
		Active:   s.active,
	}
}

// Configure updates bar count, framerate, or source audio device.
func (s *Service) Configure(cfg CavaConfig) {
	s.mu.Lock()
	reconfig := false
	if cfg.Bars > 0 && cfg.Bars != s.bars {
		s.bars = cfg.Bars
		reconfig = true
	}
	if cfg.FPS > 0 && cfg.FPS != s.fps {
		s.fps = cfg.FPS
		reconfig = true
	}
	if cfg.Source != "" {
		cleanSource := strings.TrimSpace(strings.ReplaceAll(strings.ReplaceAll(cfg.Source, "\n", ""), "\r", ""))
		if cleanSource != "" && cleanSource != s.source {
			s.source = cleanSource
			reconfig = true
		}
	}
	running := s.refCount > 0
	s.mu.Unlock()

	if reconfig && running {
		s.restart()
	}
}

// Retain increments client ref count and launches Cava if needed.
func (s *Service) Retain() {
	s.mu.Lock()
	s.refCount++
	rc := s.refCount
	s.mu.Unlock()

	logger.Debugf("Cava", "Retain -> refCount=%d", rc)
	if rc == 1 {
		s.start()
	}
}

// Release decrements client ref count and kills Cava if zero.
func (s *Service) Release() {
	s.mu.Lock()
	if s.refCount > 0 {
		s.refCount--
	}
	rc := s.refCount
	s.mu.Unlock()

	logger.Debugf("Cava", "Release -> refCount=%d", rc)
	if rc == 0 {
		s.stop()
	}
}

func (s *Service) writeConfig() error {
	s.mu.RLock()
	bars := s.bars
	if bars%2 != 0 {
		bars++
	}
	fps := s.fps
	source := strings.TrimSpace(strings.ReplaceAll(strings.ReplaceAll(s.source, "\n", ""), "\r", ""))
	s.mu.RUnlock()

	src := "auto"
	if source != "auto" && source != "" {
		src = source + ".monitor"
	}

	content := fmt.Sprintf(`[general]
bars = %d
framerate = %d
autosens = 1

[input]
method = pipewire
source = %s

[output]
method = raw
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 1000
bar_delimiter = 59

[smoothing]
monstercat = 1.5
waves = 0
gravity = 110
noise_reduction = 0.30
`, bars, fps, src)

	return os.WriteFile(s.configPath, []byte(content), 0644)
}

func (s *Service) start() {
	s.mu.Lock()
	if s.cmd != nil && s.cmd.Process != nil {
		s.mu.Unlock()
		return
	}
	s.mu.Unlock()

	if err := s.writeConfig(); err != nil {
		logger.Errorf("Cava", "Failed to write config: %v", err)
		return
	}

	cmd := exec.Command("cava", "-p", s.configPath)
	stdout, err := cmd.StdoutPipe()
	if err != nil {
		logger.Errorf("Cava", "Failed to create stdout pipe: %v", err)
		return
	}

	if err := cmd.Start(); err != nil {
		logger.Errorf("Cava", "Failed to start cava: %v", err)
		return
	}

	s.mu.Lock()
	s.cmd = cmd
	s.mu.Unlock()
	logger.Infof("Cava", "Started cava process (PID %d)", cmd.Process.Pid)

	go s.readLoop(cmd, stdout)
}

func (s *Service) restart() {
	s.stop()
	s.start()
}

func (s *Service) stop() {
	s.mu.Lock()
	if s.cmd != nil && s.cmd.Process != nil {
		_ = s.cmd.Process.Kill()
		s.cmd = nil
	}
	if s.silenceTimer != nil {
		s.silenceTimer.Stop()
		s.silenceTimer = nil
	}
	for i := range s.prevData {
		s.prevData[i] = 0
	}
	for i := range s.prevBroadcast {
		s.prevBroadcast[i] = 0
	}
	s.isSilent = true
	s.active = false
	s.mu.Unlock()

	logger.Infof("Cava", "Stopped cava process")
}

func (s *Service) readLoop(cmd *exec.Cmd, stdout ioReader) {
	scanner := bufio.NewScanner(stdout)

	for scanner.Scan() {
		line := scanner.Bytes()
		if len(line) == 0 {
			continue
		}

		s.processFrame(line)
	}

	// Reap the child so it doesn't linger as a zombie (safe once reads are done).
	_ = cmd.Wait()

	s.mu.Lock()
	if s.cmd == cmd {
		s.cmd = nil
	}
	s.mu.Unlock()
}

type ioReader interface {
	Read(p []byte) (n int, err error)
}

func framesEqual(a, b []float64, threshold float64) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if math.Abs(a[i]-b[i]) > threshold {
			return false
		}
	}
	return true
}

func (s *Service) processFrame(line []byte) {
	s.mu.Lock()
	s.rawScratch = s.rawScratch[:0]
	acc := 0
	has := false

	for i := 0; i < len(line); i++ {
		c := line[i]
		if c >= '0' && c <= '9' {
			acc = acc*10 + int(c-'0')
			has = true
		} else if c == ';' {
			if has {
				v := float64(acc) / 1000.0
				if v > 1.0 {
					v = 1.0
				}
				s.rawScratch = append(s.rawScratch, v)
				acc = 0
				has = false
			}
		}
	}
	if has {
		v := float64(acc) / 1000.0
		if v > 1.0 {
			v = 1.0
		}
		s.rawScratch = append(s.rawScratch, v)
	}

	if len(s.rawScratch) == 0 {
		s.mu.Unlock()
		return
	}

	numBars := len(s.rawScratch)
	if len(s.nextScratch) != numBars {
		s.nextScratch = make([]float64, numBars)
	}
	if len(s.prevData) != numBars {
		s.prevData = make([]float64, numBars)
	}
	if len(s.prevBroadcast) != numBars {
		s.prevBroadcast = make([]float64, numBars)
	}

	maxVal := 0.0
	for i, v := range s.rawScratch {
		val := s.prevData[i] + (v-s.prevData[i])*smoothFactor
		rounded := math.Round(val*1000) / 1000
		s.nextScratch[i] = rounded
		if val > maxVal {
			maxVal = val
		}
	}
	copy(s.prevData, s.nextScratch)

	// Silence detection with 10-frame hysteresis
	stateChanged := false
	if maxVal < 0.02 {
		if s.silenceCounter < 30 {
			s.silenceCounter++
		}
		if s.silenceCounter >= 10 && !s.isSilent {
			s.isSilent = true
			stateChanged = true
			if s.silenceTimer == nil {
				s.silenceTimer = time.AfterFunc(5*time.Second, func() {
					// Snapshot under the lock and broadcast after unlocking —
					// broadcastState() re-locks, which would self-deadlock here.
					s.mu.Lock()
					if !s.isSilent {
						s.mu.Unlock()
						return
					}
					s.active = false
					bars := make([]float64, len(s.prevData))
					copy(bars, s.prevData)
					state := CavaState{Bars: bars, IsSilent: true, Active: false}
					s.mu.Unlock()
					if s.srv != nil {
						s.srv.Broadcast("cava_state", state)
					}
				})
			}
		}
	} else {
		s.silenceCounter = 0
		if s.isSilent {
			s.isSilent = false
			s.active = true
			stateChanged = true
			if s.silenceTimer != nil {
				s.silenceTimer.Stop()
				s.silenceTimer = nil
			}
		}
	}

	rc := s.refCount
	shouldBroadcast := rc > 0 && !s.isSilent && (stateChanged || !framesEqual(s.nextScratch, s.prevBroadcast, 0.002))
	var payload []byte
	if shouldBroadcast {
		copy(s.prevBroadcast, s.nextScratch)
		buf := append(s.frameBuf[:0], `{"type":"cava","data":[`...)
		for i, v := range s.nextScratch {
			if i > 0 {
				buf = append(buf, ',')
			}
			buf = strconv.AppendFloat(buf, v, 'f', 4, 64)
		}
		buf = append(buf, "]}\n"...)
		s.frameBuf = buf
		payload = buf
	}
	s.mu.Unlock()

	if stateChanged {
		s.broadcastState()
	}

	if len(payload) > 0 && s.srv != nil {
		// Safe only because readLoop is the sole processFrame caller — the
		// frameBuf slice must not be rebuilt while a broadcast is in flight.
		s.srv.BroadcastRaw(payload)
	}
}

func (s *Service) broadcastState() {
	if s.srv != nil {
		s.srv.Broadcast("cava_state", s.State())
	}
}

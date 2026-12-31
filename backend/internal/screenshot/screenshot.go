package screenshot

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"image"
	"image/png"
	"io"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"
	"time"

	"github.com/duxlabs-dev/dux-go/wayland/client"

	"matus/internal/logger"
	"matus/internal/proto/wlr_screencopy"
	"matus/internal/server"
)

func DefaultSnipDir() string {
	if runtimeDir := os.Getenv("XDG_RUNTIME_DIR"); runtimeDir != "" {
		return filepath.Join(runtimeDir, "matushell", "snip")
	}
	return filepath.Join("/tmp", "matushell", "snip")
}

// snipDir points at the snip staging dir; a var so tests can redirect it.
var snipDir = DefaultSnipDir()

const (
	defaultCropFile = "crop.png"

	formatARGB8888 uint32 = 0
	formatXRGB8888 uint32 = 1
	formatABGR8888 uint32 = 0x34324241
	formatXBGR8888 uint32 = 0x34324258

	// holdTTL bounds how long a snip_arm freeze frame may be consumed after
	// arming.
	// snip_arm is the backstop that reclaims buffers after a missed snip_disarm.
	holdTTL = 30 * time.Second
)

type outputTarget struct {
	wlOutput *client.Output
	name     string
}

// heldFrame is a frozen output capture stored by snip_arm while the area
// picker overlays are open.
type heldFrame struct {
	buf       *ShmBuffer
	format    uint32
	yInverted bool
	armedAt   time.Time
}

// Service handles native Wayland screencopy, in-memory cropping, PNG encoding, and clipboard delivery.
type Service struct {
	srv        *server.Server
	mu         sync.Mutex
	display    *client.Display
	ctx        *client.Context
	reg        *client.Registry
	shm        *client.Shm
	screencopy *wlr_screencopy.ZwlrScreencopyManagerV1
	outputs    map[uint32]*outputTarget
	holds      map[string]*heldFrame
	quit       chan struct{}
}

// New creates and registers the Screenshot Service with the socket server.
func New(srv *server.Server) *Service {
	s := &Service{
		srv:     srv,
		outputs: make(map[uint32]*outputTarget),
		holds:   make(map[string]*heldFrame),
		quit:    make(chan struct{}),
	}
	s.registerHandlers()

	// Pre-warm Wayland connection in background so first snip is instant (<5ms)
	go func() {
		s.mu.Lock()
		defer s.mu.Unlock()
		if err := s.ensureConnected(); err != nil {
			logger.Debugf("Screenshot", "Initial Wayland connect deferred: %v", err)
		} else {
			logger.Debugf("Screenshot", "Wayland screencopy client initialized (outputs: %d)", len(s.outputs))
		}
	}()

	return s
}

// Close cleans up Wayland connections and resources.
func (s *Service) Close() {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.releaseHolds()
	select {
	case <-s.quit:
	default:
		close(s.quit)
	}
	s.cleanup()
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("snip_region", func(client net.Conn, raw []byte) error {
		var req SnipRegionRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			data, err := s.SnipRegion(req)
			if err != nil {
				logger.Errorf("Screenshot", "snip_region failed: %v", err)
				return
			}
			s.srv.Broadcast("snip_done", data)
		})
		return nil
	})

	s.srv.RegisterHandler("snip_fullscreen", func(client net.Conn, raw []byte) error {
		var req SnipFullscreenRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			data, err := s.SnipFullscreen(req)
			if err != nil {
				logger.Errorf("Screenshot", "snip_fullscreen failed: %v", err)
				return
			}
			s.srv.Broadcast("snip_done", data)
		})
		return nil
	})

	s.srv.RegisterHandler("snip_arm", func(client net.Conn, raw []byte) error {
		var req SnipArmRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			if err := s.SnipArm(); err != nil {
				logger.Errorf("Screenshot", "snip_arm failed: %v", err)
			}
		})
		return nil
	})

	s.srv.RegisterHandler("snip_disarm", func(client net.Conn, raw []byte) error {
		var req SnipDisarmRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			s.SnipDisarm()
		})
		return nil
	})

	s.srv.RegisterHandler("snip_finish", func(client net.Conn, raw []byte) error {
		var req SnipFinishRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		// shortcut: no ack reply — QML dismisses unconditionally and nothing consumes snip_finished; re-add a reply (before notify) when error surfacing lands.
		s.srv.Go(func() {
			if err := s.SnipFinish(req); err != nil {
				logger.Errorf("Screenshot", "snip_finish failed: %v", err)
			}
		})
		return nil
	})

	s.srv.RegisterHandler("pick_color", func(client net.Conn, raw []byte) error {
		var req PickColorRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			data, err := s.PickColor(req)
			if err != nil {
				logger.Errorf("ColorPicker", "pick_color failed: %v", err)
				return
			}
			s.srv.Broadcast("color_picked", data)
		})
		return nil
	})

	s.srv.RegisterHandler("snip_ocr", func(client net.Conn, raw []byte) error {
		var req SnipOcrRequest
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		s.srv.Go(func() {
			data := s.SnipOcr(req)
			if !data.Ok {
				logger.Errorf("OCR", "snip_ocr failed: %s", data.Error)
			}
			s.srv.Broadcast("ocr_done", data)
		})
		return nil
	})
}

func (s *Service) ensureConnected() error {
	select {
	case <-s.quit:
		return errors.New("service closed")
	default:
	}

	if s.display != nil && s.screencopy != nil && s.shm != nil {
		return nil
	}

	s.cleanup()

	display, err := client.Connect("")
	if err != nil {
		return fmt.Errorf("connect wayland display: %w", err)
	}

	ctx := display.Context()
	reg, err := display.GetRegistry()
	if err != nil {
		_ = display.Destroy()
		return fmt.Errorf("get registry: %w", err)
	}

	s.display = display
	s.ctx = ctx
	s.reg = reg
	s.outputs = make(map[uint32]*outputTarget)

	reg.SetGlobalHandler(func(e client.RegistryGlobalEvent) {
		switch e.Interface {
		case client.ShmInterfaceName:
			s.shm = client.NewShm(ctx)
			_ = reg.Bind(e.Name, e.Interface, min(e.Version, 1), s.shm)
		case client.OutputInterfaceName:
			out := client.NewOutput(ctx)
			info := &outputTarget{wlOutput: out}
			s.outputs[e.Name] = info
			out.SetNameHandler(func(ev client.OutputNameEvent) {
				info.name = ev.Name
			})
			_ = reg.Bind(e.Name, e.Interface, min(e.Version, 4), out)
		case wlr_screencopy.ZwlrScreencopyManagerV1InterfaceName:
			s.screencopy = wlr_screencopy.NewZwlrScreencopyManagerV1(ctx)
			_ = reg.Bind(e.Name, e.Interface, min(e.Version, 3), s.screencopy)
		}
	})

	reg.SetGlobalRemoveHandler(func(e client.RegistryGlobalRemoveEvent) {
		delete(s.outputs, e.Name)
	})

	if err := roundtrip(s.display, s.ctx); err != nil {
		s.cleanup()
		return fmt.Errorf("roundtrip globals: %w", err)
	}
	if err := roundtrip(s.display, s.ctx); err != nil {
		s.cleanup()
		return fmt.Errorf("roundtrip outputs: %w", err)
	}

	if s.screencopy == nil || s.shm == nil {
		s.cleanup()
		return fmt.Errorf("compositor missing required screencopy or shm interfaces")
	}

	return nil
}

func (s *Service) cleanup() {
	if s.display != nil {
		_ = s.display.Destroy()
		s.display = nil
	}
	s.ctx = nil
	s.reg = nil
	s.shm = nil
	s.screencopy = nil
	s.outputs = make(map[uint32]*outputTarget)
}

func (s *Service) captureOutput(monitorName string) (*ShmBuffer, uint32, bool, error) {
	if err := s.ensureConnected(); err != nil {
		return nil, 0, false, err
	}

	var target *outputTarget
	if monitorName != "" {
		for _, out := range s.outputs {
			if out.name == monitorName {
				target = out
				break
			}
		}
	}
	if target == nil {
		for _, out := range s.outputs {
			target = out
			break
		}
	}
	if target == nil || target.wlOutput == nil {
		return nil, 0, false, fmt.Errorf("no output found to capture (%s)", monitorName)
	}

	frame, err := s.screencopy.CaptureOutput(0, target.wlOutput)
	if err != nil {
		s.cleanup()
		return nil, 0, false, fmt.Errorf("screencopy capture output: %w", err)
	}

	var shmBuf *ShmBuffer
	var pool *client.ShmPool
	var wlBuf *client.Buffer
	var format uint32
	var yInverted bool
	ready := false
	failed := false

	type bufferCandidate struct {
		format uint32
		width  int
		height int
		stride int
	}
	var candidates []bufferCandidate

	frame.SetBufferHandler(func(e wlr_screencopy.ZwlrScreencopyFrameV1BufferEvent) {
		candidates = append(candidates, bufferCandidate{
			format: e.Format,
			width:  int(e.Width),
			height: int(e.Height),
			stride: int(e.Stride),
		})
	})

	frame.SetFlagsHandler(func(e wlr_screencopy.ZwlrScreencopyFrameV1FlagsEvent) {
		yInverted = (e.Flags & 1) != 0
	})

	frame.SetBufferDoneHandler(func(e wlr_screencopy.ZwlrScreencopyFrameV1BufferDoneEvent) {
		if len(candidates) == 0 {
			failed = true
			return
		}

		// Prefer recognized 32-bit pixel formats
		chosen := candidates[0]
		preferred := []uint32{formatARGB8888, formatXRGB8888, formatABGR8888, formatXBGR8888}
		foundPreferred := false
		for _, pref := range preferred {
			for _, cand := range candidates {
				if cand.format == pref {
					chosen = cand
					foundPreferred = true
					break
				}
			}
			if foundPreferred {
				break
			}
		}

		format = chosen.format
		var bErr error
		shmBuf, bErr = CreateShmBuffer(chosen.width, chosen.height, chosen.stride)
		if bErr != nil {
			logger.Errorf("Screenshot", "create shm buffer failed: %v", bErr)
			failed = true
			return
		}
		shmBuf.Format = format

		var pErr error
		pool, pErr = s.shm.CreatePool(shmBuf.Fd(), int32(shmBuf.Size()))
		if pErr != nil {
			logger.Errorf("Screenshot", "create shm pool failed: %v", pErr)
			failed = true
			return
		}

		var bufErr error
		wlBuf, bufErr = pool.CreateBuffer(0, int32(shmBuf.Width), int32(shmBuf.Height), int32(shmBuf.Stride), format)
		if bufErr != nil {
			logger.Errorf("Screenshot", "create wl_buffer failed: %v", bufErr)
			failed = true
			return
		}

		if err := frame.Copy(wlBuf); err != nil {
			logger.Errorf("Screenshot", "frame copy failed: %v", err)
			failed = true
		}
	})

	frame.SetReadyHandler(func(e wlr_screencopy.ZwlrScreencopyFrameV1ReadyEvent) {
		ready = true
	})

	frame.SetFailedHandler(func(e wlr_screencopy.ZwlrScreencopyFrameV1FailedEvent) {
		logger.Errorf("Screenshot", "screencopy frame signaled failure")
		failed = true
	})

	_ = s.ctx.SetReadDeadline(time.Now().Add(4 * time.Second))
	defer func() {
		if s.ctx != nil {
			_ = s.ctx.SetReadDeadline(time.Time{})
		}
	}()

	for !ready && !failed {
		if err := s.ctx.Dispatch(); err != nil {
			logger.Errorf("Screenshot", "screencopy dispatch failed: %v", err)
			failed = true
			break
		}
	}

	_ = frame.Destroy()
	if wlBuf != nil {
		_ = wlBuf.Destroy()
	}
	if pool != nil {
		_ = pool.Destroy()
	}

	if failed || shmBuf == nil {
		if shmBuf != nil {
			_ = shmBuf.Close()
		}
		s.cleanup()
		return nil, 0, false, fmt.Errorf("screencopy frame capture failed")
	}

	return shmBuf, format, yInverted, nil
}

// storeHold keeps a freshly captured freeze frame for monitor, releasing any
// previous hold. Callers must hold s.mu.
func (s *Service) storeHold(monitor string, h *heldFrame) {
	if old, ok := s.holds[monitor]; ok {
		_ = old.buf.Close()
	}
	s.holds[monitor] = h
}

// takeHold consumes the held frame for monitor, returning nil when absent or
// stale. Callers must hold s.mu.
func (s *Service) takeHold(monitor string) *heldFrame {
	h, ok := s.holds[monitor]
	if !ok {
		return nil
	}
	delete(s.holds, monitor)
	if time.Since(h.armedAt) > holdTTL {
		_ = h.buf.Close()
		return nil
	}
	return h
}

// releaseHolds closes and clears every held freeze frame. Callers must hold s.mu.
func (s *Service) releaseHolds() {
	for name, h := range s.holds {
		_ = h.buf.Close()
		delete(s.holds, name)
	}
}

// purgeExpiredHolds closes and drops holds past their TTL, reclaiming full-frame
// buffers left behind by a missed snip_disarm. Callers must hold s.mu.
func (s *Service) purgeExpiredHolds() {
	for name, h := range s.holds {
		if time.Since(h.armedAt) > holdTTL {
			_ = h.buf.Close()
			delete(s.holds, name)
		}
	}
}

// SnipArm captures every output once and holds the frames in memory so
// confirm-time operations (frozen: true) crop from a frame grabbed at arm
// time, near-simultaneous with, but not literally the same capture as, the
// overlays' own ScreencopyView backdrops
func (s *Service) SnipArm() error {
	s.mu.Lock()
	defer s.mu.Unlock()

	if err := s.ensureConnected(); err != nil {
		return fmt.Errorf("screencopy connect: %w", err)
	}

	// Backstop for a missed snip_disarm: reclaim stale full-frame buffers.
	s.purgeExpiredHolds()

	start := time.Now()
	held := 0
	for _, out := range s.outputs {
		if out.name == "" || out.wlOutput == nil {
			continue
		}
		buf, format, yInverted, err := s.captureOutput(out.name)
		if err != nil {
			logger.Warnf("Screenshot", "snip_arm capture %s failed: %v", out.name, err)
			break
		}
		s.storeHold(out.name, &heldFrame{buf: buf, format: format, yInverted: yInverted, armedAt: time.Now()})
		held++
	}

	if held == 0 {
		return fmt.Errorf("snip_arm captured no outputs")
	}
	logger.Debugf("Screenshot", "snip_arm holds %d frame(s) (took %v)", held, time.Since(start))
	return nil
}

// SnipDisarm releases all held freeze frames.
func (s *Service) SnipDisarm() {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.releaseHolds()
}

// frameFor returns the pixels to crop or sample from: the held freeze frame
// when frozen is requested and available, otherwise a fresh capture. The
// returned buffer is owned by the caller (Close it when done). Callers must
// hold s.mu.
func (s *Service) frameFor(monitor string, frozen bool) (*ShmBuffer, uint32, bool, error) {
	if frozen {
		if h := s.takeHold(monitor); h != nil {
			logger.Debugf("Screenshot", "using held freeze frame for %s", monitor)
			return h.buf, h.format, h.yInverted, nil
		}
		logger.Warnf("Screenshot", "no freeze frame held for %s, capturing fresh", monitor)
	}
	return s.captureOutput(monitor)
}

// SnipRegion captures an output, crops the specified rectangle in memory, writes PNG, and copies to clipboard.
func (s *Service) SnipRegion(req SnipRegionRequest) (*SnipDoneData, error) {
	start := time.Now()
	s.mu.Lock()
	shmBuf, format, yInverted, err := s.frameFor(req.Monitor, req.Frozen)
	s.mu.Unlock()
	if err != nil {
		return nil, fmt.Errorf("screencopy capture: %w", err)
	}
	defer func() {
		_ = shmBuf.Close()
	}()

	cropRect := image.Rect(req.X, req.Y, req.X+req.Width, req.Y+req.Height)
	pngBytes, actualW, actualH, err := cropAndEncodePNG(shmBuf, format, yInverted, cropRect)
	if err != nil {
		return nil, fmt.Errorf("crop and encode png: %w", err)
	}

	dstPath := req.Path
	if dstPath == "" {
		dstPath = filepath.Join(snipDir, defaultCropFile)
	}

	if err := saveAndCopy(pngBytes, dstPath); err != nil {
		return nil, fmt.Errorf("save and copy: %w", err)
	}

	logger.Infof("Screenshot", "Snip region done: %dx%d (took %v) -> %s", actualW, actualH, time.Since(start), dstPath)

	return &SnipDoneData{
		Path:   dstPath,
		Width:  actualW,
		Height: actualH,
		Copied: true,
		Saved:  req.Save,
	}, nil
}

// SnipFullscreen captures a full output without cropping, writes PNG, and copies to clipboard.
func (s *Service) SnipFullscreen(req SnipFullscreenRequest) (*SnipDoneData, error) {
	start := time.Now()
	s.mu.Lock()
	shmBuf, format, yInverted, err := s.frameFor(req.Monitor, req.Frozen)
	s.mu.Unlock()
	if err != nil {
		return nil, fmt.Errorf("screencopy capture: %w", err)
	}
	defer func() {
		_ = shmBuf.Close()
	}()

	cropRect := image.Rect(0, 0, shmBuf.Width, shmBuf.Height)
	pngBytes, actualW, actualH, err := cropAndEncodePNG(shmBuf, format, yInverted, cropRect)
	if err != nil {
		return nil, fmt.Errorf("crop and encode png: %w", err)
	}

	dstPath := req.Path
	if dstPath == "" {
		dstPath = filepath.Join(snipDir, defaultCropFile)
	}

	if err := saveAndCopy(pngBytes, dstPath); err != nil {
		return nil, fmt.Errorf("save and copy: %w", err)
	}

	logger.Infof("Screenshot", "Snip fullscreen done: %dx%d (took %v) -> %s", actualW, actualH, time.Since(start), dstPath)

	return &SnipDoneData{
		Path:   dstPath,
		Width:  actualW,
		Height: actualH,
		Copied: true,
		Saved:  req.Save,
	}, nil
}

// PickColor captures an output, samples the pixel at the requested coordinate, copies hex to clipboard, and returns color data.
func (s *Service) PickColor(req PickColorRequest) (*ColorPickedData, error) {
	start := time.Now()
	s.mu.Lock()
	shmBuf, format, yInverted, err := s.frameFor(req.Monitor, req.Frozen)
	s.mu.Unlock()
	if err != nil {
		return nil, fmt.Errorf("screencopy capture: %w", err)
	}
	defer func() {
		_ = shmBuf.Close()
	}()

	r, g, b, err := samplePixel(shmBuf, format, yInverted, req.X, req.Y)
	if err != nil {
		return nil, fmt.Errorf("sample pixel: %w", err)
	}

	hexLower := fmt.Sprintf("#%02x%02x%02x", r, g, b)
	hexUpper := fmt.Sprintf("#%02X%02X%02X", r, g, b)

	copied := req.Copy
	if copied {
		cmd := exec.Command("wl-copy", hexLower)
		if err := cmd.Run(); err != nil {
			logger.Warnf("ColorPicker", "wl-copy color failed: %v", err)
		}
	}

	logger.Infof("ColorPicker", "Pick color done: %s (took %v) at (%d, %d)", hexLower, time.Since(start), req.X, req.Y)

	return &ColorPickedData{
		Hex:      hexLower,
		HexUpper: hexUpper,
		R:        r,
		G:        g,
		B:        b,
		Copied:   copied,
	}, nil
}

func samplePixel(buf *ShmBuffer, format uint32, yInverted bool, x, y int) (r, g, b uint8, err error) {
	if buf == nil || buf.Width <= 0 || buf.Height <= 0 || buf.Stride <= 0 || len(buf.Data()) == 0 {
		return 0, 0, 0, fmt.Errorf("invalid or empty buffer")
	}

	if x < 0 {
		x = 0
	} else if x >= buf.Width {
		x = buf.Width - 1
	}

	if y < 0 {
		y = 0
	} else if y >= buf.Height {
		y = buf.Height - 1
	}

	srcY := y
	if yInverted {
		srcY = buf.Height - 1 - y
	}

	off := srcY*buf.Stride + x*4
	data := buf.Data()
	if off < 0 || off+4 > len(data) {
		return 0, 0, 0, fmt.Errorf("offset out of bounds: %d (buf len %d)", off, len(data))
	}

	swapRB := format == formatARGB8888 || format == formatXRGB8888
	if swapRB {
		r = data[off+2]
		g = data[off+1]
		b = data[off+0]
	} else {
		r = data[off+0]
		g = data[off+1]
		b = data[off+2]
	}

	return r, g, b, nil
}

func roundtrip(display *client.Display, ctx *client.Context) error {
	cb, err := display.Sync()
	if err != nil {
		return err
	}
	done := false
	cb.SetDoneHandler(func(_ client.CallbackDoneEvent) {
		done = true
	})
	_ = ctx.SetReadDeadline(time.Now().Add(3 * time.Second))
	defer func() {
		_ = ctx.SetReadDeadline(time.Time{})
	}()
	for !done {
		if err := ctx.Dispatch(); err != nil {
			return err
		}
	}
	return nil
}

func cropAndEncodePNG(buf *ShmBuffer, format uint32, yInverted bool, crop image.Rectangle) ([]byte, int, int, error) {
	srcW := buf.Width
	srcH := buf.Height

	if crop.Empty() || crop.Dx() <= 0 || crop.Dy() <= 0 {
		crop = image.Rect(0, 0, srcW, srcH)
	}

	// Clamp crop bounds within buffer
	minX := max(0, min(crop.Min.X, srcW))
	minY := max(0, min(crop.Min.Y, srcH))
	maxX := max(minX, min(crop.Max.X, srcW))
	maxY := max(minY, min(crop.Max.Y, srcH))

	dstW := maxX - minX
	dstH := maxY - minY
	if dstW <= 0 || dstH <= 0 {
		return nil, 0, 0, fmt.Errorf("empty crop area (%dx%d)", dstW, dstH)
	}

	img := image.NewRGBA(image.Rect(0, 0, dstW, dstH))
	srcData := buf.Data()

	rowBytes := dstW * 4
	swapRB := format == formatARGB8888 || format == formatXRGB8888
	forceOpaque := format == formatXRGB8888 || format == formatXBGR8888

	for row := 0; row < dstH; row++ {
		srcY := minY + row
		if yInverted {
			srcY = srcH - 1 - (minY + row)
		}
		if srcY < 0 || srcY >= srcH {
			continue
		}

		srcRowOff := srcY*buf.Stride + minX*4
		dstRowOff := row * img.Stride

		if srcRowOff+rowBytes > len(srcData) || dstRowOff+rowBytes > len(img.Pix) {
			continue
		}

		srcRow := srcData[srcRowOff : srcRowOff+rowBytes : srcRowOff+rowBytes]
		dstRow := img.Pix[dstRowOff : dstRowOff+rowBytes : dstRowOff+rowBytes]

		switch {
		case swapRB && forceOpaque:
			for i := 0; i < rowBytes; i += 4 {
				dstRow[i+0] = srcRow[i+2] // R
				dstRow[i+1] = srcRow[i+1] // G
				dstRow[i+2] = srcRow[i+0] // B
				dstRow[i+3] = 255         // A
			}
		case swapRB:
			for i := 0; i < rowBytes; i += 4 {
				dstRow[i+0] = srcRow[i+2] // R
				dstRow[i+1] = srcRow[i+1] // G
				dstRow[i+2] = srcRow[i+0] // B
				dstRow[i+3] = srcRow[i+3] // A
			}
		case forceOpaque:
			for i := 0; i < rowBytes; i += 4 {
				dstRow[i+0] = srcRow[i+0] // R
				dstRow[i+1] = srcRow[i+1] // G
				dstRow[i+2] = srcRow[i+2] // B
				dstRow[i+3] = 255         // A
			}
		default:
			copy(dstRow, srcRow)
		}
	}

	var out bytes.Buffer
	out.Grow(min(dstW*dstH, 1<<20))
	// BestSpeed keeps encoding fast while shrinking PNGs well below cliphist's 5 MiB store limit
	// (NoCompression produces >5 MiB payloads on large regions/fullscreen that cliphist silently drops).
	enc := png.Encoder{CompressionLevel: png.BestSpeed}
	if err := enc.Encode(&out, img); err != nil {
		return nil, 0, 0, fmt.Errorf("encode png: %w", err)
	}

	return out.Bytes(), dstW, dstH, nil
}

func saveAndCopy(pngBytes []byte, dstPath string) error {
	dir := filepath.Dir(dstPath)
	if err := os.MkdirAll(dir, 0755); err != nil {
		return fmt.Errorf("mkdir %s: %w", dir, err)
	}

	tmpFile := filepath.Join(dir, fmt.Sprintf(".crop.tmp.%d", os.Getpid()))
	if err := os.WriteFile(tmpFile, pngBytes, 0644); err != nil {
		return fmt.Errorf("write temp png: %w", err)
	}
	if err := os.Rename(tmpFile, dstPath); err != nil {
		_ = os.Remove(tmpFile)
		return fmt.Errorf("rename to %s: %w", dstPath, err)
	}

	cmd := exec.Command("wl-copy", "--type", "image/png")
	cmd.Stdin = bytes.NewReader(pngBytes)
	if err := cmd.Run(); err != nil {
		logger.Warnf("Screenshot", "wl-copy failed: %v", err)
	}

	return nil
}

// SnipFinish completes a finished snip off the QML thread: save copies the
// staged crop to its destination and notifies with View/Folder actions.
// No shell — the socket is the interface.
func (s *Service) SnipFinish(req SnipFinishRequest) error {
	switch req.Mode {
	case "save":
		if req.DestPath == "" {
			return fmt.Errorf("snip_finish save: destPath required")
		}
		if err := copyFile(req.SrcPath, req.DestPath); err != nil {
			return fmt.Errorf("save snip: %w", err)
		}
		fileName := req.FileName
		if fileName == "" {
			fileName = filepath.Base(req.DestPath)
		}
		notifySaved(req.DestPath, fileName)
		return nil
	default:
		return fmt.Errorf("snip_finish: invalid mode %q", req.Mode)
	}
}

func copyFile(srcPath, destPath string) error {
	if srcPath == "" || destPath == "" {
		return fmt.Errorf("copyFile: src and dest paths required")
	}
	dir := filepath.Dir(destPath)
	if err := os.MkdirAll(dir, 0755); err != nil {
		return fmt.Errorf("mkdir %s: %w", dir, err)
	}
	in, err := os.Open(srcPath)
	if err != nil {
		return fmt.Errorf("open %s: %w", srcPath, err)
	}
	defer func() { _ = in.Close() }()
	out, err := os.Create(destPath)
	if err != nil {
		return fmt.Errorf("create %s: %w", destPath, err)
	}
	if _, err := io.Copy(out, in); err != nil {
		_ = out.Close()
		return fmt.Errorf("copy %s -> %s: %w", srcPath, destPath, err)
	}
	if err := out.Close(); err != nil {
		return fmt.Errorf("close %s: %w", destPath, err)
	}
	return nil
}

// notifySaved shows the actionable "Screenshot saved" toast; a View/Folder
// action opens the file (or its directory) via xdg-open. Blocks up to the
// 10s context (the toast itself expires at 6s) — callers run it in s.srv.Go.
func notifySaved(destPath, fileName string) {
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	out, err := exec.CommandContext(ctx, "notify-send",
		"-a", "ScreenSnip",
		"-i", "file://"+destPath,
		"-h", "string:image-path:file://"+destPath,
		"-A", "view=View",
		"-A", "folder=Folder",
		"-t", "6000",
		"Screenshot saved", fileName).Output()
	if err != nil {
		// Toast expires at 6s but that doesn't end notify-send; the 10s kill just means no action was clicked, not a failure.
		if ctx.Err() == nil {
			logger.Warnf("Screenshot", "notify-send saved failed: %v", err)
		}
		return
	}
	var target string
	switch strings.TrimSpace(string(out)) {
	case "view":
		target = destPath
	case "folder":
		target = filepath.Dir(destPath)
	default:
		return
	}
	openCtx, openCancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer openCancel()
	cmd := exec.CommandContext(openCtx, "xdg-open", target)
	if err := cmd.Run(); err != nil {
		logger.Warnf("Screenshot", "xdg-open %s failed: %v", target, err)
	}
}

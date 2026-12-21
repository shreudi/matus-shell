package metrics

import (
	"encoding/json"
	"net"
	"sync"
	"time"

	"matus/internal/logger"
	"matus/internal/server"
)

// MetricsData combines all subsystem metrics into a consolidated payload.
type MetricsData struct {
	CPU     CPUData  `json:"cpu"`
	Memory  MemData  `json:"memory"`
	Disk    DiskData `json:"disk"`
	Network NetData  `json:"network"`
	GPU     GPUData  `json:"gpu"`
}

// pausedTickPeriod replaces the ticker period while paused: long enough
// that a paused collector effectively never wakes, short enough that
// Reset-based resume needs no extra signalling channel.
const pausedTickPeriod = time.Hour

// Collector orchestrates all metric collectors and handles periodic broadcasts.
type Collector struct {
	cpu      *CPUCollector
	mem      *MemCollector
	disk     *DiskCollector
	net      *NetworkCollector
	gpu      *GPUCollector
	srv      *server.Server
	interval time.Duration
	ticker   *time.Ticker
	quit     chan struct{}
	wg       sync.WaitGroup
	lastData MetricsData
	sampled  bool
	paused   bool
	samples  int
	mu       sync.RWMutex
}

// New creates a new Collector tied to the server.
func New(srv *server.Server, interval time.Duration) *Collector {
	if interval <= 0 {
		interval = 2 * time.Second
	}

	c := &Collector{
		cpu:      NewCPUCollector(),
		mem:      NewMemCollector(),
		disk:     NewDiskCollector("/"),
		net:      NewNetworkCollector(),
		gpu:      NewGPUCollector(),
		srv:      srv,
		interval: interval,
		quit:     make(chan struct{}),
	}

	c.registerHandlers()
	return c
}

// registerHandlers registers socket action callbacks.
func (c *Collector) registerHandlers() {
	if c.srv == nil {
		return
	}

	// Immediate metrics request — return cached sample if available so
	// on-demand queries never skew CPU/network delta intervals. While
	// paused the cache may be arbitrarily stale, so sample fresh once.
	c.srv.RegisterHandler("get_metrics", func(client net.Conn, raw []byte) error {
		c.mu.RLock()
		paused := c.paused
		sampled := c.sampled
		data := c.lastData
		c.mu.RUnlock()
		if paused || !sampled {
			data = c.Sample()
		}
		return c.srv.Reply(client, "metrics", data)
	})

	// GPU Selection request
	c.srv.RegisterHandler("set_gpu_selection", func(client net.Conn, raw []byte) error {
		var req struct {
			Index int `json:"index"`
		}
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		if c.gpu.SetSelectedIndex(req.Index) {
			// Immediately broadcast updated metrics with new GPU selection
			c.Broadcast()
		}
		return nil
	})

	// Metrics interval adjustment request. intervalMs==0 pauses periodic
	// sampling (demand-driven: no consumer is looking); non-zero values
	// keep the 250ms floor.
	c.srv.RegisterHandler("set_metrics_interval", func(client net.Conn, raw []byte) error {
		var req struct {
			IntervalMs int `json:"intervalMs"`
		}
		if err := json.Unmarshal(raw, &req); err != nil {
			return err
		}
		switch {
		case req.IntervalMs == 0:
			c.SetInterval(0)
		case req.IntervalMs >= 250:
			c.SetInterval(time.Duration(req.IntervalMs) * time.Millisecond)
		}
		return nil
	})
}

// SetInterval updates the polling interval dynamically. A non-positive
// duration pauses periodic sampling: the ticker is parked on a long
// period (no per-tick wakes) until a positive interval resumes it, at
// which point one catch-up broadcast fires so consumers are not blank
// for a whole interval.
func (c *Collector) SetInterval(d time.Duration) {
	c.mu.Lock()
	wasPaused := c.paused
	started := c.ticker != nil
	if d <= 0 {
		c.paused = true
		if c.ticker != nil {
			c.ticker.Reset(pausedTickPeriod)
		}
	} else {
		c.paused = false
		c.interval = d
		if c.ticker != nil {
			c.ticker.Reset(d)
		}
	}
	nowPaused := c.paused
	c.mu.Unlock()

	switch {
	case nowPaused && !wasPaused:
		logger.Infof("Metrics", "Collector paused (no consumers)")
	case !nowPaused && wasPaused:
		logger.Infof("Metrics", "Collector resumed (interval: %v)", d)
		if started && (c.srv == nil || c.srv.ClientCount() > 0) {
			c.Broadcast()
		}
	}
}

// isPaused reports whether periodic sampling is paused.
func (c *Collector) isPaused() bool {
	c.mu.RLock()
	defer c.mu.RUnlock()
	return c.paused
}

// Sample immediately samples all metrics and caches the result.
func (c *Collector) Sample() MetricsData {
	data := MetricsData{
		CPU:     c.cpu.Sample(),
		Memory:  c.mem.Sample(),
		Disk:    c.disk.Sample(),
		Network: c.net.Sample(),
		GPU:     c.gpu.Sample(),
	}

	c.mu.Lock()
	c.lastData = data
	c.sampled = true
	c.samples++
	c.mu.Unlock()

	return data
}

// Broadcast samples and broadcasts the metrics payload to all socket clients.
func (c *Collector) Broadcast() {
	data := c.Sample()
	if c.srv != nil {
		c.srv.Broadcast("metrics", data)
	}
}

// Start begins the periodic metrics collection and broadcast loop.
func (c *Collector) Start() {
	c.mu.Lock()
	interval := c.interval
	period := interval
	if c.paused {
		period = pausedTickPeriod
	}
	c.ticker = time.NewTicker(period)
	ticker := c.ticker
	paused := c.paused
	c.mu.Unlock()

	// Initial sample & broadcast — skipped while paused, and while no
	// client is connected (nobody to broadcast to). A nil server (tests)
	// keeps the sample-only behaviour.
	if !paused && (c.srv == nil || c.srv.ClientCount() > 0) {
		c.Broadcast()
	}

	c.wg.Add(1)
	go func() {
		defer c.wg.Done()
		for {
			select {
			case <-ticker.C:
				// Parked ticks (paused, or an in-flight tick racing a
				// pause) and ticks with nobody listening cost no sample.
				if c.isPaused() {
					continue
				}
				if c.srv != nil && c.srv.ClientCount() == 0 {
					continue
				}
				c.Broadcast()
			case <-c.quit:
				return
			}
		}
	}()

	logger.Infof("Metrics", "Collector started (interval: %v, paused: %v)", interval, paused)
}

// Stop terminates the metrics collection loop.
func (c *Collector) Stop() {
	c.mu.Lock()
	if c.ticker != nil {
		c.ticker.Stop()
	}
	c.mu.Unlock()

	close(c.quit)
	c.wg.Wait()
	c.cpu.Close()
	c.mem.Close()
	c.net.Close()
	c.gpu.Close()
	logger.Infof("Metrics", "Collector stopped")
}

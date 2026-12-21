package metrics

import (
	"net"
	"path/filepath"
	"testing"
	"time"

	"matus/internal/server"
)

func TestMetricsCollectorsSampling(t *testing.T) {
	cpu := NewCPUCollector()
	cpuData := cpu.Sample()
	if cpuData.Usage < 0 || cpuData.Usage > 100 {
		t.Errorf("Unexpected CPU usage: %d", cpuData.Usage)
	}

	mem := NewMemCollector()
	memData := mem.Sample()
	if memData.TotalMb <= 0 {
		t.Errorf("Expected MemTotal > 0, got %d", memData.TotalMb)
	}

	disk := NewDiskCollector("/")
	diskData := disk.Sample()
	if diskData.TotalGb <= 0 {
		t.Errorf("Expected Disk TotalGb > 0, got %f", diskData.TotalGb)
	}

	net := NewNetworkCollector()
	netData := net.Sample()
	if netData.DownSpeed < 0 || netData.UpSpeed < 0 {
		t.Errorf("Unexpected net speeds: down=%f, up=%f", netData.DownSpeed, netData.UpSpeed)
	}

	gpu := NewGPUCollector()
	gpuData := gpu.Sample()
	if gpuData.Usage < 0 || gpuData.Usage > 100 {
		t.Errorf("Unexpected GPU usage: %d", gpuData.Usage)
	}

	collector := New(nil, 0)
	allMetrics := collector.Sample()
	if allMetrics.Memory.TotalMb <= 0 {
		t.Errorf("Consolidated metrics sample failed: %+v", allMetrics)
	}
}

func sampleCount(c *Collector) int {
	c.mu.RLock()
	defer c.mu.RUnlock()
	return c.samples
}

func waitForSamples(t *testing.T, c *Collector, want int) {
	t.Helper()
	deadline := time.Now().Add(2 * time.Second)
	for time.Now().Before(deadline) {
		if sampleCount(c) >= want {
			return
		}
		time.Sleep(5 * time.Millisecond)
	}
	t.Fatalf("timed out waiting for >= %d samples (got %d)", want, sampleCount(c))
}

func TestCollectorPauseResume(t *testing.T) {
	c := New(nil, 20*time.Millisecond)
	c.Start()
	defer c.Stop()

	// Ticking normally (initial broadcast + ticker samples).
	waitForSamples(t, c, 2)

	// Pause: after letting any in-flight tick land, the sample count
	// must stay frozen across many would-be tick periods.
	c.SetInterval(0)
	if !c.isPaused() {
		t.Fatal("expected collector to be paused after SetInterval(0)")
	}
	time.Sleep(60 * time.Millisecond)
	frozen := sampleCount(c)
	time.Sleep(150 * time.Millisecond)
	if got := sampleCount(c); got != frozen {
		t.Errorf("samples while paused: got %d, want frozen %d", got, frozen)
	}

	// Resume: a catch-up broadcast samples immediately.
	c.SetInterval(20 * time.Millisecond)
	if c.isPaused() {
		t.Fatal("expected collector to resume after positive SetInterval")
	}
	waitForSamples(t, c, frozen+1)
}

func TestCollectorPausedBeforeStart(t *testing.T) {
	c := New(nil, 20*time.Millisecond)
	c.SetInterval(0)
	c.Start()
	defer c.Stop()

	time.Sleep(100 * time.Millisecond)
	if got := sampleCount(c); got != 0 {
		t.Errorf("samples while paused-from-start: got %d, want 0", got)
	}

	c.SetInterval(20 * time.Millisecond)
	waitForSamples(t, c, 1)
}

// Ticks with zero connected clients must not sample; once a client
// connects sampling resumes, and disconnecting stops it again.
func TestCollectorSkipsSamplingWithoutClients(t *testing.T) {
	sockPath := filepath.Join(t.TempDir(), "matus.sock")
	srv := server.New(sockPath)
	if err := srv.Start(); err != nil {
		t.Fatalf("server start: %v", err)
	}
	defer srv.Close()

	c := New(srv, 20*time.Millisecond)
	c.Start()
	defer c.Stop()

	time.Sleep(150 * time.Millisecond)
	if got := sampleCount(c); got != 0 {
		t.Fatalf("samples with no clients: got %d, want 0", got)
	}

	conn, err := net.Dial("unix", sockPath)
	if err != nil {
		t.Fatalf("dial: %v", err)
	}
	defer conn.Close()

	waitForSamples(t, c, 1)

	if err := conn.Close(); err != nil {
		t.Fatalf("conn close: %v", err)
	}
	deadline := time.Now().Add(2 * time.Second)
	for srv.ClientCount() != 0 && time.Now().Before(deadline) {
		time.Sleep(5 * time.Millisecond)
	}
	if got := srv.ClientCount(); got != 0 {
		t.Fatalf("client count after disconnect: got %d, want 0", got)
	}
	time.Sleep(60 * time.Millisecond)
	frozen := sampleCount(c)
	time.Sleep(150 * time.Millisecond)
	if got := sampleCount(c); got != frozen {
		t.Errorf("samples after disconnect: got %d, want frozen %d", got, frozen)
	}
}

// Start must not read interval outside the lock while a client flips
// pause/resume concurrently (exercises the race detector).
func TestCollectorStartConcurrentSetInterval(t *testing.T) {
	c := New(nil, 20*time.Millisecond)
	done := make(chan struct{})
	go func() {
		defer close(done)
		for i := 0; i < 50; i++ {
			if i%2 == 0 {
				c.SetInterval(0)
			} else {
				c.SetInterval(20 * time.Millisecond)
			}
			time.Sleep(time.Millisecond)
		}
	}()
	c.Start()
	<-done
	c.Stop()
}

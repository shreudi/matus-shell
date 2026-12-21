package cava

import (
	"testing"

	"matus/internal/server"
)

func TestCavaConfig(t *testing.T) {
	s := New(nil)
	s.Configure(CavaConfig{
		Bars: 64,
		FPS:  30,
	})

	if s.bars != 64 || s.fps != 30 {
		t.Errorf("unexpected config: bars=%d, fps=%d", s.bars, s.fps)
	}
}

func TestFramesEqual(t *testing.T) {
	f1 := []float64{0.1, 0.2, 0.3}
	f2 := []float64{0.101, 0.201, 0.301}
	f3 := []float64{0.11, 0.2, 0.3}

	if !framesEqual(f1, f2, 0.002) {
		t.Errorf("expected framesEqual true within threshold")
	}
	if framesEqual(f1, f3, 0.002) {
		t.Errorf("expected framesEqual false when delta exceeds threshold")
	}
	if framesEqual(f1, []float64{0.1}, 0.002) {
		t.Errorf("expected framesEqual false for mismatched lengths")
	}
}

func TestProcessFrame(t *testing.T) {
	s := New(nil)
	s.processFrame([]byte("100;200;300;400;"))

	if len(s.prevData) != 4 {
		t.Fatalf("expected 4 bars, got %d", len(s.prevData))
	}
	if s.isSilent {
		t.Errorf("expected not silent for positive values")
	}
}

func BenchmarkProcessFrame(b *testing.B) {
	srv := server.New("")
	s := New(srv)
	s.refCount = 1
	frameA := []byte("100;250;500;750;900;600;400;200;150;300;450;600;750;850;950;500;100;250;500;750;900;600;400;200;150;300;450;600;750;850;950;500;")
	frameB := []byte("900;750;500;250;100;400;600;800;850;700;550;400;250;150;50;500;900;750;500;250;100;400;600;800;850;700;550;400;250;150;50;500;")

	// Warm up state transition (silent -> active) and scratch slices.
	s.processFrame(frameA)
	s.processFrame(frameB)

	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		if i&1 == 0 {
			s.processFrame(frameA)
		} else {
			s.processFrame(frameB)
		}
	}
}

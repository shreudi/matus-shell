package common

import (
	"fmt"
	"os/exec"
	"sync"
)

// cappedBuffer drains a pipe without retaining more than max bytes, so a
// flooding subprocess neither blocks on a full pipe nor grows daemon RSS.
// The mutex makes one buffer safe as both Stdout and Stderr, whose copying
// goroutines write concurrently.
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

func (b *cappedBuffer) bytes() []byte {
	b.mu.Lock()
	defer b.mu.Unlock()
	return append([]byte(nil), b.buf...)
}

// CombinedOutputCapped runs cmd and returns combined stdout+stderr bounded to
// maxBytes retained. Returns an error if output exceeds maxBytes.
func CombinedOutputCapped(cmd *exec.Cmd, maxBytes int) ([]byte, error) {
	buf := &cappedBuffer{max: maxBytes}
	cmd.Stdout = buf
	cmd.Stderr = buf
	err := cmd.Run()
	if buf.exceeded() {
		return buf.bytes(), fmt.Errorf("output exceeds %d bytes", maxBytes)
	}
	return buf.bytes(), err
}

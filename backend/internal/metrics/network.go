package metrics

import (
	"bytes"
	"os"
	"sync"
	"time"
)

// NetData contains network throughput and cumulative transfer metrics.
type NetData struct {
	DownSpeed float64 `json:"downSpeed"` // Bytes per second
	UpSpeed   float64 `json:"upSpeed"`   // Bytes per second
	DownTotal float64 `json:"downTotal"` // Cumulative bytes downloaded
	UpTotal   float64 `json:"upTotal"`   // Cumulative bytes uploaded
}

// NetworkCollector parses /proc/net/dev to calculate network throughput deltas.
type NetworkCollector struct {
	lastRx     float64
	lastTx     float64
	lastTime   time.Time
	downTotal  float64
	upTotal    float64
	netdevFile *os.File
	buf        [4096]byte
	mu         sync.Mutex
}

// Close releases persistent file descriptors held by NetworkCollector.
func (n *NetworkCollector) Close() {
	n.mu.Lock()
	defer n.mu.Unlock()
	if n.netdevFile != nil {
		_ = n.netdevFile.Close()
		n.netdevFile = nil
	}
}

// NewNetworkCollector creates a new NetworkCollector.
func NewNetworkCollector() *NetworkCollector {
	return &NetworkCollector{
		lastRx: -1,
		lastTx: -1,
	}
}

// Sample reads /proc/net/dev and calculates current transfer speeds.
func (n *NetworkCollector) Sample() NetData {
	n.mu.Lock()
	defer n.mu.Unlock()

	readBytes, err := readFileAt0(&n.netdevFile, "/proc/net/dev", n.buf[:])
	if err != nil || readBytes <= 0 {
		return NetData{}
	}

	data := n.buf[:readBytes]
	var rxTotal, txTotal float64
	lineNum := 0

	for len(data) > 0 {
		lineEnd := bytes.IndexByte(data, '\n')
		var line []byte
		if lineEnd >= 0 {
			line = data[:lineEnd]
			data = data[lineEnd+1:]
		} else {
			line = data
			data = nil
		}

		lineNum++
		if lineNum <= 2 {
			continue // Skip headers
		}

		colonIdx := bytes.IndexByte(line, ':')
		if colonIdx < 0 {
			continue
		}

		iface := bytes.TrimSpace(line[:colonIdx])
		if bytes.Equal(iface, []byte("lo")) {
			continue
		}

		pos := colonIdx + 1
		rx, okRx := scanNextUint(line, &pos)
		if !okRx {
			continue
		}

		// Skip 7 intermediate fields (packets, errs, drop, fifo, frame, compressed, multicast)
		okSkip := true
		for i := 0; i < 7; i++ {
			if _, ok := scanNextUint(line, &pos); !ok {
				okSkip = false
				break
			}
		}
		if !okSkip {
			continue
		}

		tx, okTx := scanNextUint(line, &pos)
		if !okTx {
			continue
		}

		rxTotal += float64(rx)
		txTotal += float64(tx)
	}

	now := time.Now()

	if n.lastRx < 0 {
		n.lastRx = rxTotal
		n.lastTx = txTotal
		n.lastTime = now
		return NetData{}
	}

	elapsed := now.Sub(n.lastTime).Seconds()
	if elapsed <= 0 {
		return NetData{
			DownTotal: n.downTotal,
			UpTotal:   n.upTotal,
		}
	}

	var rxDelta, txDelta float64
	if rxTotal >= n.lastRx {
		rxDelta = rxTotal - n.lastRx
	}
	if txTotal >= n.lastTx {
		txDelta = txTotal - n.lastTx
	}

	n.downTotal += rxDelta
	n.upTotal += txDelta

	downSpeed := rxDelta / elapsed
	upSpeed := txDelta / elapsed

	n.lastRx = rxTotal
	n.lastTx = txTotal
	n.lastTime = now

	return NetData{
		DownSpeed: downSpeed,
		UpSpeed:   upSpeed,
		DownTotal: n.downTotal,
		UpTotal:   n.upTotal,
	}
}

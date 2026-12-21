package metrics

import (
	"bytes"
	"os"
	"sync"
)

// MemData contains RAM and Swap usage values.
type MemData struct {
	Usage   int `json:"usage"`   // Percentage (0-100)
	UsedMb  int `json:"usedMb"`  // Used RAM in MiB
	TotalMb int `json:"totalMb"` // Total RAM in MiB
}

// MemCollector reads /proc/meminfo to calculate memory statistics.
type MemCollector struct {
	meminfoFile *os.File
	buf         [1024]byte
	mu          sync.Mutex
}

// Close releases persistent file descriptors held by MemCollector.
func (m *MemCollector) Close() {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.meminfoFile != nil {
		_ = m.meminfoFile.Close()
		m.meminfoFile = nil
	}
}

// NewMemCollector creates a new MemCollector.
func NewMemCollector() *MemCollector {
	return &MemCollector{}
}

// Sample reads /proc/meminfo and calculates current memory metrics.
func (m *MemCollector) Sample() MemData {
	m.mu.Lock()
	defer m.mu.Unlock()

	n, err := readFileAt0(&m.meminfoFile, "/proc/meminfo", m.buf[:])
	if err != nil || n <= 0 {
		return MemData{}
	}

	data := m.buf[:n]
	var totalKb, availableKb uint64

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

		if bytes.HasPrefix(line, []byte("MemTotal:")) {
			pos := len("MemTotal:")
			totalKb, _ = scanNextUint(line, &pos)
		} else if bytes.HasPrefix(line, []byte("MemAvailable:")) {
			pos := len("MemAvailable:")
			availableKb, _ = scanNextUint(line, &pos)
		}

		if totalKb > 0 && availableKb > 0 {
			break
		}
	}

	if totalKb == 0 {
		return MemData{}
	}

	usedKb := totalKb - availableKb
	usagePct := int(float64(usedKb) / float64(totalKb) * 100.0)
	if usagePct < 0 {
		usagePct = 0
	} else if usagePct > 100 {
		usagePct = 100
	}

	return MemData{
		Usage:   usagePct,
		UsedMb:  int(usedKb / 1024),
		TotalMb: int(totalKb / 1024),
	}
}

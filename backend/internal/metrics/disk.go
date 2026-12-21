package metrics

import (
	"syscall"
)

// DiskData contains root filesystem usage metrics.
type DiskData struct {
	Usage   int     `json:"usage"`   // Percentage (0-100)
	UsedGb  float64 `json:"usedGb"`  // Used space in GiB
	TotalGb float64 `json:"totalGb"` // Total space in GiB
}

// DiskCollector queries filesystem statistics via statfs.
type DiskCollector struct {
	path string
}

// NewDiskCollector creates a new DiskCollector for the specified path (defaults to "/").
func NewDiskCollector(path string) *DiskCollector {
	if path == "" {
		path = "/"
	}
	return &DiskCollector{path: path}
}

// Sample queries statfs and returns current disk usage stats.
func (d *DiskCollector) Sample() DiskData {
	var stat syscall.Statfs_t
	if err := syscall.Statfs(d.path, &stat); err != nil {
		return DiskData{}
	}

	bsize := uint64(stat.Bsize)
	totalBytes := stat.Blocks * bsize
	freeBytes := stat.Bfree * bsize
	usedBytes := totalBytes - freeBytes

	if totalBytes == 0 {
		return DiskData{}
	}

	const gib = float64(1024 * 1024 * 1024)
	totalGb := float64(totalBytes) / gib
	usedGb := float64(usedBytes) / gib

	usagePct := int(float64(usedBytes) / float64(totalBytes) * 100.0)
	if usagePct < 0 {
		usagePct = 0
	} else if usagePct > 100 {
		usagePct = 100
	}

	return DiskData{
		Usage:   usagePct,
		UsedGb:  usedGb,
		TotalGb: totalGb,
	}
}

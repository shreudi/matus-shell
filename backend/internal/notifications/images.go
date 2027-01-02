package notifications

import (
	"crypto/sha256"
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"image"
	_ "image/gif"
	_ "image/jpeg"
	"image/png"
	"os"
	"path/filepath"
	"strings"
	"sync"

	"matus/internal/logger"
)

// MaxImageDim is the maximum width or height of cached notification images.
const MaxImageDim = 128

// ImageCache deduplicates and stores downscaled notification images as PNGs.
type ImageCache struct {
	dir        string
	mu         sync.Mutex
	knownFiles map[string]struct{}
}

// NewImageCache creates an ImageCache rooted at dir.
func NewImageCache(dir string) *ImageCache {
	_ = os.MkdirAll(dir, 0o755)
	c := &ImageCache{
		dir:        dir,
		knownFiles: make(map[string]struct{}),
	}
	c.loadKnownFiles()
	return c
}

// Dir returns the cache directory path.
func (c *ImageCache) Dir() string {
	return c.dir
}

func (c *ImageCache) loadKnownFiles() {
	entries, err := os.ReadDir(c.dir)
	if err != nil {
		return
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	for _, e := range entries {
		if !e.IsDir() {
			c.knownFiles[e.Name()] = struct{}{}
		}
	}
}

// CacheHintImage decodes raw DBus image-data / icon_data pixels, downscales to
// at most MaxImageDim x MaxImageDim, content-hashes with SHA-256, and writes a PNG.
func (c *ImageCache) CacheHintImage(hint *ImageDataHint) (string, error) {
	if hint == nil || hint.Width <= 0 || hint.Height <= 0 || len(hint.Data) == 0 {
		return "", fmt.Errorf("empty image-data hint")
	}
	if hint.BitsPerSample != 8 {
		return "", fmt.Errorf("unsupported bits_per_sample: %d", hint.BitsPerSample)
	}
	if hint.Channels != 3 && hint.Channels != 4 {
		return "", fmt.Errorf("unsupported channels: %d", hint.Channels)
	}

	w := int(hint.Width)
	h := int(hint.Height)
	stride := int(hint.Rowstride)
	ch := int(hint.Channels)
	minRow := w * ch
	if stride < minRow {
		stride = minRow
	}
	if len(hint.Data) < (h-1)*stride+minRow {
		return "", fmt.Errorf("image-data buffer too short: got %d, need %d", len(hint.Data), (h-1)*stride+minRow)
	}

	src := image.NewNRGBA(image.Rect(0, 0, w, h))
	for y := 0; y < h; y++ {
		rowStart := y * stride
		dstStart := y * src.Stride
		for x := 0; x < w; x++ {
			si := rowStart + x*ch
			di := dstStart + x*4
			src.Pix[di+0] = hint.Data[si+0]
			src.Pix[di+1] = hint.Data[si+1]
			src.Pix[di+2] = hint.Data[si+2]
			if hint.HasAlpha && ch == 4 {
				src.Pix[di+3] = hint.Data[si+3]
			} else {
				src.Pix[di+3] = 255
			}
		}
	}

	return c.saveDownscaled(src)
}

// CacheFileImage opens a local image file synchronously, downscales to at most
// MaxImageDim x MaxImageDim, content-hashes with SHA-256, and writes a PNG.
func (c *ImageCache) CacheFileImage(rawPath string) (string, error) {
	path := strings.TrimSpace(rawPath)
	if path == "" {
		return "", nil
	}
	path = strings.TrimPrefix(path, "file://")
	if !strings.HasPrefix(path, "/") {
		return "", nil
	}
	if strings.HasPrefix(path, c.dir+"/") {
		return "file://" + path, nil
	}

	f, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer f.Close()

	decoded, _, err := image.Decode(f)
	if err != nil {
		return "", err
	}

	return c.saveDownscaled(toNRGBA(decoded))
}

func (c *ImageCache) saveDownscaled(src *image.NRGBA) (string, error) {
	dst := downscaleNRGBA(src, MaxImageDim)
	hash := hashNRGBA(dst)
	filename := hash + ".png"
	targetPath := filepath.Join(c.dir, filename)

	c.mu.Lock()
	_, known := c.knownFiles[filename]
	c.mu.Unlock()
	if known {
		if _, err := os.Stat(targetPath); err == nil {
			return "file://" + targetPath, nil
		}
	}

	if err := os.MkdirAll(c.dir, 0o755); err != nil {
		return "", err
	}

	tmp, err := os.CreateTemp(c.dir, ".notif-*.png.tmp")
	if err != nil {
		return "", err
	}
	tmpPath := tmp.Name()
	encErr := png.Encode(tmp, dst)
	closeErr := tmp.Close()
	if encErr != nil || closeErr != nil {
		_ = os.Remove(tmpPath)
		if encErr != nil {
			return "", encErr
		}
		return "", closeErr
	}

	if err := os.Rename(tmpPath, targetPath); err != nil {
		_ = os.Remove(tmpPath)
		return "", err
	}

	c.mu.Lock()
	c.knownFiles[filename] = struct{}{}
	c.mu.Unlock()

	return "file://" + targetPath, nil
}

// SweepOrphans deletes cached PNG files in dir that are not present in keepNames.
func (c *ImageCache) SweepOrphans(keepNames map[string]struct{}) int {
	entries, err := os.ReadDir(c.dir)
	if err != nil {
		return 0
	}

	removed := 0
	c.mu.Lock()
	defer c.mu.Unlock()

	for _, e := range entries {
		if e.IsDir() {
			continue
		}
		name := e.Name()
		if strings.HasPrefix(name, ".") {
			continue
		}
		if _, keep := keepNames[name]; keep {
			continue
		}
		if err := os.Remove(filepath.Join(c.dir, name)); err == nil {
			delete(c.knownFiles, name)
			removed++
		} else if !os.IsNotExist(err) {
			logger.Warnf("Notifications", "failed to remove orphan image %s: %v", name, err)
		}
	}
	return removed
}

// FilenameFromURL extracts the cache filename if url points inside this cache directory.
func (c *ImageCache) FilenameFromURL(url string) string {
	p := strings.TrimPrefix(url, "file://")
	prefix := c.dir + "/"
	if !strings.HasPrefix(p, prefix) {
		return ""
	}
	name := p[len(prefix):]
	if name == "" || strings.Contains(name, "/") {
		return ""
	}
	return name
}

func toNRGBA(img image.Image) *image.NRGBA {
	if nrgba, ok := img.(*image.NRGBA); ok {
		if nrgba.Rect.Min.X == 0 && nrgba.Rect.Min.Y == 0 {
			return nrgba
		}
	}
	b := img.Bounds()
	w, h := b.Dx(), b.Dy()
	dst := image.NewNRGBA(image.Rect(0, 0, w, h))
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			dst.Set(x, y, img.At(b.Min.X+x, b.Min.Y+y))
		}
	}
	return dst
}

// downscaleNRGBA downscales src so max(width, height) <= maxDim while preserving
// aspect ratio. Never upscales. Uses bilinear sampling.
func downscaleNRGBA(src *image.NRGBA, maxDim int) *image.NRGBA {
	sw := src.Bounds().Dx()
	sh := src.Bounds().Dy()
	if sw <= maxDim && sh <= maxDim {
		return src
	}

	var dw, dh int
	if sw >= sh {
		dw = maxDim
		dh = max(1, (sh*maxDim+sw/2)/sw)
	} else {
		dh = maxDim
		dw = max(1, (sw*maxDim+sh/2)/sh)
	}

	dst := image.NewNRGBA(image.Rect(0, 0, dw, dh))
	scaleX := float64(sw) / float64(dw)
	scaleY := float64(sh) / float64(dh)

	for y := 0; y < dh; y++ {
		fy := (float64(y)+0.5)*scaleY - 0.5
		if fy < 0 {
			fy = 0
		}
		y0 := int(fy)
		y1 := min(y0+1, sh-1)
		wy := fy - float64(y0)

		for x := 0; x < dw; x++ {
			fx := (float64(x)+0.5)*scaleX - 0.5
			if fx < 0 {
				fx = 0
			}
			x0 := int(fx)
			x1 := min(x0+1, sw-1)
			wx := fx - float64(x0)

			i00 := y0*src.Stride + x0*4
			i10 := y0*src.Stride + x1*4
			i01 := y1*src.Stride + x0*4
			i11 := y1*src.Stride + x1*4
			di := y*dst.Stride + x*4

			w00 := (1 - wx) * (1 - wy)
			w10 := wx * (1 - wy)
			w01 := (1 - wx) * wy
			w11 := wx * wy

			for c := 0; c < 4; c++ {
				v := float64(src.Pix[i00+c])*w00 +
					float64(src.Pix[i10+c])*w10 +
					float64(src.Pix[i01+c])*w01 +
					float64(src.Pix[i11+c])*w11
				if v < 0 {
					v = 0
				} else if v > 255 {
					v = 255
				}
				dst.Pix[di+c] = uint8(v + 0.5)
			}
		}
	}

	return dst
}

func hashNRGBA(img *image.NRGBA) string {
	h := sha256.New()
	var dims [8]byte
	binary.LittleEndian.PutUint32(dims[0:4], uint32(img.Bounds().Dx()))
	binary.LittleEndian.PutUint32(dims[4:8], uint32(img.Bounds().Dy()))
	_, _ = h.Write(dims[:])
	_, _ = h.Write(img.Pix)
	return hex.EncodeToString(h.Sum(nil))
}

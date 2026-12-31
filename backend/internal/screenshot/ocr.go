package screenshot

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"image"
	"os/exec"
	"strings"
	"time"
	"unicode/utf8"

	"matus/internal/logger"
)

const (
	ocrLang         = "eng"
	ocrTimeout      = 30 * time.Second
	ocrPreviewRunes = 100
)

// SnipOcr captures an output (or consumes a held freeze frame), crops the
// requested rectangle, runs tesseract OCR over stdin/stdout, copies non-empty
// text to the clipboard, and returns the ocr_done event payload.
func (s *Service) SnipOcr(req SnipOcrRequest) *OcrDoneData {
	start := time.Now()
	s.mu.Lock()
	shmBuf, format, yInverted, err := s.frameFor(req.Monitor, req.Frozen)
	s.mu.Unlock()
	if err != nil {
		return &OcrDoneData{Ok: false, Error: fmt.Sprintf("screencopy capture failed: %v", err)}
	}
	defer func() {
		_ = shmBuf.Close()
	}()

	var cropRect image.Rectangle
	if req.Fullscreen || req.Width <= 0 || req.Height <= 0 {
		cropRect = image.Rect(0, 0, shmBuf.Width, shmBuf.Height)
	} else {
		cropRect = image.Rect(req.X, req.Y, req.X+req.Width, req.Y+req.Height)
	}

	pngBytes, actualW, actualH, err := cropAndEncodePNG(shmBuf, format, yInverted, cropRect)
	if err != nil {
		return &OcrDoneData{Ok: false, Error: fmt.Sprintf("crop and encode png failed: %v", err)}
	}

	ctx, cancel := context.WithTimeout(context.Background(), ocrTimeout)
	defer cancel()

	rawText, err := runTesseract(ctx, pngBytes, ocrLang)
	if err != nil {
		return &OcrDoneData{Ok: false, Error: err.Error()}
	}

	trimmed := strings.TrimSpace(rawText)
	if trimmed != "" {
		if err := copyTextToClipboard(trimmed); err != nil {
			logger.Warnf("OCR", "wl-copy text failed: %v", err)
		}
	}

	logger.Infof("OCR", "Snip OCR done: %dx%d, %d chars (took %v)", actualW, actualH, utf8.RuneCountInString(trimmed), time.Since(start))
	return buildOcrDoneData(trimmed, nil)
}

func runTesseract(ctx context.Context, pngBytes []byte, lang string) (string, error) {
	if _, err := exec.LookPath("tesseract"); err != nil {
		return "", errors.New("tesseract is not installed (install tesseract and tesseract-data-eng)")
	}

	var stdout, stderr bytes.Buffer
	cmd := exec.CommandContext(ctx, "tesseract", "stdin", "stdout", "-l", lang)
	cmd.Stdin = bytes.NewReader(pngBytes)
	cmd.Stdout = &stdout
	cmd.Stderr = &stderr

	if err := cmd.Run(); err != nil {
		return "", formatTesseractError(err, stderr.String(), lang)
	}
	return stdout.String(), nil
}

func formatTesseractError(err error, stderr, lang string) error {
	lower := strings.ToLower(stderr)
	if strings.Contains(lower, "error opening data file") ||
		strings.Contains(lower, "failed loading language") ||
		strings.Contains(lower, "tessdata_prefix") {
		return fmt.Errorf("tesseract language data %q is missing (install tesseract-data-%s)", lang, lang)
	}
	if errors.Is(err, context.DeadlineExceeded) {
		return errors.New("tesseract timed out")
	}
	if msg := strings.TrimSpace(stderr); msg != "" {
		return fmt.Errorf("tesseract failed: %s", msg)
	}
	return fmt.Errorf("tesseract failed: %w", err)
}

func buildOcrDoneData(rawText string, err error) *OcrDoneData {
	if err != nil {
		return &OcrDoneData{Ok: false, Error: err.Error()}
	}
	trimmed := strings.TrimSpace(rawText)
	if trimmed == "" {
		return &OcrDoneData{Ok: true, Empty: true}
	}
	return &OcrDoneData{
		Ok:    true,
		Text:  truncatePreview(trimmed, ocrPreviewRunes),
		Empty: false,
	}
}

func truncatePreview(s string, maxRunes int) string {
	if maxRunes <= 0 {
		return ""
	}
	// Collapse whitespace/newlines so notification previews stay single-line and compact.
	collapsed := strings.Join(strings.Fields(s), " ")
	runes := []rune(collapsed)
	if len(runes) <= maxRunes {
		return collapsed
	}
	return string(runes[:maxRunes]) + "…"
}

func copyTextToClipboard(text string) error {
	cmd := exec.Command("wl-copy")
	cmd.Stdin = strings.NewReader(text)
	return cmd.Run()
}

package screenshot

import (
	"context"
	"errors"
	"strings"
	"testing"
)

func TestFormatTesseractError(t *testing.T) {
	tests := []struct {
		name    string
		err     error
		stderr  string
		lang    string
		wantSub string
	}{
		{
			name:    "missing eng traineddata",
			err:     errors.New("exit status 1"),
			stderr:  "Error opening data file /usr/share/tessdata/eng.traineddata\nPlease make sure the TESSDATA_PREFIX environment variable is set.",
			lang:    "eng",
			wantSub: "tesseract language data \"eng\" is missing",
		},
		{
			name:    "failed loading language",
			err:     errors.New("exit status 1"),
			stderr:  "Failed loading language 'eng'",
			lang:    "eng",
			wantSub: "tesseract language data \"eng\" is missing",
		},
		{
			name:    "timeout",
			err:     context.DeadlineExceeded,
			stderr:  "",
			lang:    "eng",
			wantSub: "timed out",
		},
		{
			name:    "generic stderr",
			err:     errors.New("exit status 1"),
			stderr:  "  Corrupt PNG header  \n",
			lang:    "eng",
			wantSub: "Corrupt PNG header",
		},
		{
			name:    "empty stderr fallback",
			err:     errors.New("signal: killed"),
			stderr:  "",
			lang:    "eng",
			wantSub: "signal: killed",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := formatTesseractError(tc.err, tc.stderr, tc.lang)
			if got == nil {
				t.Fatalf("formatTesseractError returned nil")
			}
			if !strings.Contains(got.Error(), tc.wantSub) {
				t.Errorf("got error %q, want substring %q", got.Error(), tc.wantSub)
			}
		})
	}
}

func TestBuildOcrDoneData(t *testing.T) {
	tests := []struct {
		name      string
		rawText   string
		err       error
		wantOk    bool
		wantEmpty bool
		wantText  string
		wantErr   string
	}{
		{
			name:      "error payload",
			rawText:   "ignored",
			err:       errors.New("tesseract is not installed"),
			wantOk:    false,
			wantEmpty: false,
			wantErr:   "tesseract is not installed",
		},
		{
			name:      "empty output",
			rawText:   "",
			wantOk:    true,
			wantEmpty: true,
		},
		{
			name:      "whitespace only",
			rawText:   "  \n\t  \r\n",
			wantOk:    true,
			wantEmpty: true,
		},
		{
			name:      "short multiline text",
			rawText:   "  Hello\n  world!  \n",
			wantOk:    true,
			wantEmpty: false,
			wantText:  "Hello world!",
		},
		{
			name:      "long text truncated",
			rawText:   strings.Repeat("a", ocrPreviewRunes+25),
			wantOk:    true,
			wantEmpty: false,
			wantText:  strings.Repeat("a", ocrPreviewRunes) + "…",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := buildOcrDoneData(tc.rawText, tc.err)
			if got.Ok != tc.wantOk || got.Empty != tc.wantEmpty || got.Text != tc.wantText || got.Error != tc.wantErr {
				t.Errorf("buildOcrDoneData(%q, %v) = %+v, want {Ok:%v Text:%q Empty:%v Error:%q}",
					tc.rawText, tc.err, *got, tc.wantOk, tc.wantText, tc.wantEmpty, tc.wantErr)
			}
		})
	}
}

func TestTruncatePreview(t *testing.T) {
	tests := []struct {
		name     string
		input    string
		maxRunes int
		want     string
	}{
		{name: "zero max", input: "hello", maxRunes: 0, want: ""},
		{name: "within limit", input: "hello   world", maxRunes: 20, want: "hello world"},
		{name: "exact limit", input: "abcdef", maxRunes: 6, want: "abcdef"},
		{name: "unicode truncation", input: "héllo wörld", maxRunes: 5, want: "héllo…"},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := truncatePreview(tc.input, tc.maxRunes); got != tc.want {
				t.Errorf("truncatePreview(%q, %d) = %q, want %q", tc.input, tc.maxRunes, got, tc.want)
			}
		})
	}
}

func TestRunTesseractMissingBinary(t *testing.T) {
	t.Setenv("PATH", t.TempDir())
	_, err := runTesseract(context.Background(), []byte("fake"), "eng")
	if err == nil {
		t.Fatal("expected error when tesseract binary is missing")
	}
	if !strings.Contains(err.Error(), "tesseract is not installed") {
		t.Errorf("unexpected error: %v", err)
	}
}

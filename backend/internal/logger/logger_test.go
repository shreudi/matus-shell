package logger

import (
	"bytes"
	"strings"
	"testing"
)

func TestLoggerLevels(t *testing.T) {
	var buf bytes.Buffer
	SetOutput(&buf)
	SetLogTimes(false)

	// 1. Info Level
	SetLevel(LevelInfo)
	buf.Reset()
	Debugf("Test", "debug message")
	Infof("Test", "info message")
	Warnf("Test", "warn message")
	Errorf("Test", "error message")

	out := buf.String()
	if strings.Contains(out, "debug message") {
		t.Errorf("Debug message should not appear in Info level")
	}
	if !strings.Contains(out, "info message") {
		t.Errorf("Expected info message in Info level")
	}
	if !strings.Contains(out, "Warning: warn message") {
		t.Errorf("Expected warning message in Info level")
	}
	if !strings.Contains(out, "Error: error message") {
		t.Errorf("Expected error message in Info level")
	}

	// 2. Quiet Level
	SetLevel(LevelQuiet)
	buf.Reset()
	Debugf("Test", "debug message 2")
	Infof("Test", "info message 2")
	Errorf("Test", "error message 2")

	out = buf.String()
	if strings.Contains(out, "debug message 2") || strings.Contains(out, "info message 2") {
		t.Errorf("Non-error messages should not appear in Quiet level")
	}
	if !strings.Contains(out, "Error: error message 2") {
		t.Errorf("Expected error message in Quiet level")
	}

	// 3. Debug Level
	SetLevel(LevelDebug)
	buf.Reset()
	Debugf("Test", "debug message 3")
	out = buf.String()
	if !strings.Contains(out, "debug message 3") {
		t.Errorf("Expected debug message in Debug level")
	}
}

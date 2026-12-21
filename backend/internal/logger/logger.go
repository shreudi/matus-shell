package logger

import (
	"fmt"
	"io"
	"os"
	"sync"
	"time"
)

// Level defines logging severity threshold.
type Level int

const (
	LevelQuiet Level = iota // Errors only
	LevelInfo               // Normal info, warnings, errors (default)
	LevelDebug              // All logs including detailed debug messages
)

var (
	mu       sync.Mutex
	curLevel           = LevelInfo
	logTimes           = false
	out      io.Writer = os.Stderr
)

// SetLevel sets the global logging verbosity.
func SetLevel(l Level) {
	mu.Lock()
	defer mu.Unlock()
	curLevel = l
}

// GetLevel returns the current logging level.
func GetLevel() Level {
	mu.Lock()
	defer mu.Unlock()
	return curLevel
}

// SetLogTimes toggles timestamp prefixes in log messages.
func SetLogTimes(enabled bool) {
	mu.Lock()
	defer mu.Unlock()
	logTimes = enabled
}

// SetOutput changes destination writer (default os.Stderr).
func SetOutput(w io.Writer) {
	mu.Lock()
	defer mu.Unlock()
	out = w
}

func logMessage(lvl Level, tag, format string, args ...any) {
	mu.Lock()
	if lvl > curLevel {
		mu.Unlock()
		return
	}
	times := logTimes
	writer := out
	mu.Unlock()

	msg := fmt.Sprintf(format, args...)
	timeStr := ""
	if times {
		timeStr = time.Now().Format("2006/01/02 15:04:05.000000 ")
	}

	tagStr := ""
	if tag != "" {
		tagStr = fmt.Sprintf("[%s] ", tag)
	}

	fmt.Fprintf(writer, "%s%s%s\n", timeStr, tagStr, msg)
}

// Debugf logs fine-grained diagnostic messages (visible with -v / --verbose / --debug).
func Debugf(tag, format string, args ...any) {
	logMessage(LevelDebug, tag, format, args...)
}

// Infof logs general lifecycle and operational messages (visible by default).
func Infof(tag, format string, args ...any) {
	logMessage(LevelInfo, tag, format, args...)
}

// Warnf logs non-fatal warning messages.
func Warnf(tag, format string, args ...any) {
	logMessage(LevelInfo, tag, "Warning: "+format, args...)
}

// Errorf logs error events (always visible unless completely silenced).
func Errorf(tag, format string, args ...any) {
	logMessage(LevelQuiet, tag, "Error: "+format, args...)
}

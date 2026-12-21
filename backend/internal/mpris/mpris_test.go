package mpris

import (
	"bufio"
	"context"
	"encoding/json"
	"net"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/godbus/dbus/v5"

	"matus/internal/server"
)

func TestPositionReplyShape(t *testing.T) {
	tests := []struct {
		name     string
		reply    positionReply
		position float64
		found    bool
		serial   uint64
		json     string
	}{
		{
			name:     "found reply carries seconds and serial",
			reply:    positionReply{Position: 12.345678, Found: true, Serial: 9},
			position: 12.345678,
			found:    true,
			serial:   9,
			json:     `{"position":12.345678,"found":true,"serial":9}`,
		},
		{
			name:     "miss reply found false",
			reply:    positionReply{Serial: 3},
			position: 0,
			found:    false,
			serial:   3,
			json:     `{"position":0,"found":false,"serial":3}`,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if tc.reply.Position != tc.position || tc.reply.Found != tc.found || tc.reply.Serial != tc.serial {
				t.Fatalf("reply fields mismatch: %+v", tc.reply)
			}
			data, err := json.Marshal(tc.reply)
			if err != nil {
				t.Fatalf("marshal: %v", err)
			}
			if string(data) != tc.json {
				t.Fatalf("json shape mismatch:\n got %s\nwant %s", data, tc.json)
			}
		})
	}
}

func TestPositionRequestUnmarshal(t *testing.T) {
	var req positionRequest
	payload := `{"busName":":1.42","serial":5}`
	if err := json.Unmarshal([]byte(payload), &req); err != nil {
		t.Fatalf("unmarshal: %v", err)
	}
	if req.BusName != ":1.42" || req.Serial != 5 {
		t.Fatalf("request fields mismatch: %+v", req)
	}
}

func TestReadPositionConvertsMicroseconds(t *testing.T) {
	position, err := readPosition(context.Background(), func(context.Context) (dbus.Variant, error) {
		return dbus.MakeVariant(int64(12_345_678)), nil
	})
	if err != nil {
		t.Fatalf("read position: %v", err)
	}
	if position != 12.345678 {
		t.Fatalf("position = %v, want 12.345678", position)
	}
}

func TestReadPositionPropagatesFetchError(t *testing.T) {
	want := context.DeadlineExceeded
	_, err := readPosition(context.Background(), func(context.Context) (dbus.Variant, error) {
		return dbus.Variant{}, want
	})
	if err != want {
		t.Fatalf("error = %v, want %v", err, want)
	}
}

func TestProbePositionRejectsEmptyBusName(t *testing.T) {
	svc := &Service{}
	if _, err := svc.probePosition(""); err == nil {
		t.Fatalf("probePosition(\"\") = nil error, want empty busName error")
	}
}

func TestGetConnAfterCloseReturnsError(t *testing.T) {
	calls := 0
	svc := &Service{
		connectFn: func() (*dbus.Conn, error) {
			calls++
			return nil, context.Canceled
		},
	}
	svc.Close()
	if _, err := svc.getConn(); err == nil {
		t.Fatalf("getConn() after Close() = nil error, want error")
	}
	if calls != 0 {
		t.Fatalf("connectFn called %d times after Close(), want 0", calls)
	}
}

func TestReadPositionHonorsContextDeadline(t *testing.T) {
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Millisecond)
	defer cancel()

	_, err := readPosition(ctx, func(ctx context.Context) (dbus.Variant, error) {
		<-ctx.Done()
		return dbus.Variant{}, ctx.Err()
	})
	if err != context.DeadlineExceeded {
		t.Fatalf("error = %v, want %v", err, context.DeadlineExceeded)
	}
}

func TestReadPositionRejectsNonInt64Variant(t *testing.T) {
	variants := []any{"87.5", uint32(87)}
	for _, variant := range variants {
		_, err := readPosition(context.Background(), func(context.Context) (dbus.Variant, error) {
			return dbus.MakeVariant(variant), nil
		})
		if err == nil || !strings.Contains(err.Error(), "unexpected Position type") {
			t.Fatalf("variant %v: error = %v, want unexpected Position type", variant, err)
		}
	}
}

type ctxKey string

// readPosition must hand the caller's exact context (value and deadline) to
// its fetch, not a fresh background context: probePosition relies on this
// to bound the D-Bus call. The fake only records; it implements nothing.
func TestReadPositionPassesCallerContextToFetch(t *testing.T) {
	ctx, cancel := context.WithTimeout(context.WithValue(context.Background(), ctxKey("k"), "v"), time.Minute)
	defer cancel()
	var got context.Context
	_, err := readPosition(ctx, func(c context.Context) (dbus.Variant, error) {
		got = c
		return dbus.MakeVariant(int64(microsPerSec)), nil
	})
	if err != nil {
		t.Fatalf("read position: %v", err)
	}
	if got == nil || got.Value(ctxKey("k")) != "v" {
		t.Fatalf("fetch did not receive caller context value: %v", got)
	}
	deadline, ok := got.Deadline()
	if !ok || time.Until(deadline) <= 0 || time.Until(deadline) > time.Minute {
		t.Fatalf("fetch context deadline = %v, %v; want caller's ~1m deadline", deadline, ok)
	}
}

func TestReadPositionNegativeAndZero(t *testing.T) {
	tests := []struct {
		name   string
		micros int64
		want   float64
	}{
		{"negative microseconds pass through as negative seconds", -5_000_000, -5},
		{"zero microseconds is zero seconds", 0, 0},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			position, err := readPosition(context.Background(), func(context.Context) (dbus.Variant, error) {
				return dbus.MakeVariant(tc.micros), nil
			})
			if err != nil {
				t.Fatalf("read position: %v", err)
			}
			if position != tc.want {
				t.Fatalf("position = %v, want %v", position, tc.want)
			}
		})
	}
}

// The handler must echo the request serial in its reply. An empty busName
// fails the probe before any session-bus dial, so no D-Bus is needed.
func TestPositionHandlerEchoesSerial(t *testing.T) {
	socketPath := filepath.Join(t.TempDir(), "matus.sock")
	srv := server.New(socketPath)
	service := &Service{srv: srv}
	service.registerHandlers()
	if err := srv.Start(); err != nil {
		t.Fatalf("start server: %v", err)
	}
	defer srv.Close()

	conn, err := net.Dial("unix", socketPath)
	if err != nil {
		t.Fatalf("dial: %v", err)
	}
	defer conn.Close()
	if _, err := conn.Write([]byte("{\"action\":\"mpris_position\",\"busName\":\"\",\"serial\":42}\n")); err != nil {
		t.Fatalf("write request: %v", err)
	}
	_ = conn.SetReadDeadline(time.Now().Add(2 * time.Second))
	line, err := bufio.NewReader(conn).ReadString('\n')
	if err != nil {
		t.Fatalf("read reply: %v", err)
	}
	var msg struct {
		Type string `json:"type"`
		Data struct {
			Position float64 `json:"position"`
			Found    bool    `json:"found"`
			Serial   uint64  `json:"serial"`
		} `json:"data"`
	}
	if err := json.Unmarshal([]byte(line), &msg); err != nil {
		t.Fatalf("unmarshal reply: %v", err)
	}
	if msg.Type != "mpris_position" || msg.Data.Serial != 42 || msg.Data.Found {
		t.Fatalf("reply = %+v, want type mpris_position, serial 42, found false", msg)
	}
}

func TestPositionRequestRejectsMalformedJSON(t *testing.T) {
	var req positionRequest
	if err := json.Unmarshal([]byte(`{`), &req); err == nil {
		t.Fatalf("unmarshal malformed JSON = nil error, want error")
	}
}

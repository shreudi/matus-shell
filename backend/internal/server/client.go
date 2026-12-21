package server

import (
	"bufio"
	"encoding/json"
	"fmt"
	"net"
	"strconv"
	"time"
)

// Client is a newline-delimited JSON client for the matus Unix domain socket.
// It is not safe for concurrent Call invocations.
type Client struct {
	conn   net.Conn
	reader *bufio.Reader
	seq    uint64
}

// Dial connects to the matus daemon Unix socket at socketPath.
func Dial(socketPath string) (*Client, error) {
	conn, err := net.Dial("unix", socketPath)
	if err != nil {
		return nil, fmt.Errorf("daemon is not running (%w)", err)
	}
	return &Client{
		conn:   conn,
		reader: bufio.NewReader(conn),
	}, nil
}

// Close closes the underlying socket connection.
func (c *Client) Close() error {
	if c.conn == nil {
		return nil
	}
	return c.conn.Close()
}

// Call sends an action request with a unique correlation id and waits for the
// matching reply, skipping any unsolicited broadcasts or unrelated messages.
func (c *Client) Call(action string, params map[string]any, timeout time.Duration) ([]byte, error) {
	c.seq++
	id := strconv.FormatUint(c.seq, 10)

	payload := make(map[string]any, len(params)+2)
	for k, v := range params {
		payload[k] = v
	}
	payload["action"] = action
	payload["req_id"] = id

	data, err := json.Marshal(payload)
	if err != nil {
		return nil, err
	}
	data = append(data, '\n')

	if timeout > 0 {
		_ = c.conn.SetDeadline(time.Now().Add(timeout))
	} else {
		_ = c.conn.SetDeadline(time.Time{})
	}

	if _, err := c.conn.Write(data); err != nil {
		return nil, err
	}

	for {
		line, err := c.reader.ReadBytes('\n')
		if err != nil {
			return nil, err
		}
		var env struct {
			ID string `json:"req_id"`
		}
		if err := json.Unmarshal(line, &env); err == nil && env.ID == id {
			return line, nil
		}
	}
}

// Call dials socketPath, sends a single correlated action request, and closes
// the connection.
func Call(socketPath, action string, params map[string]any, timeout time.Duration) ([]byte, error) {
	client, err := Dial(socketPath)
	if err != nil {
		return nil, err
	}
	defer func() { _ = client.Close() }()
	return client.Call(action, params, timeout)
}

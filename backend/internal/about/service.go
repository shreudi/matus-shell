package about

import (
	"context"
	"encoding/json"
	"fmt"
	"net"

	"matus/internal/logger"
	"matus/internal/server"
)

// Service exposes the get_about_info IPC handler on the daemon socket server.
type Service struct {
	srv *server.Server
	cfg Config
}

// New registers the get_about_info handler on srv.
func New(srv *server.Server, cfg Config) *Service {
	s := &Service{
		srv: srv,
		cfg: cfg,
	}
	s.registerHandlers()
	return s
}

func (s *Service) registerHandlers() {
	s.srv.RegisterHandler("get_about_info", func(client net.Conn, raw []byte) error {
		var req struct {
			CheckRemote bool `json:"checkRemote"`
		}
		if len(raw) > 0 {
			if err := json.Unmarshal(raw, &req); err != nil {
				return fmt.Errorf("invalid get_about_info payload: %w", err)
			}
		}
		reqID := server.RequestID(raw)
		cfg := s.cfg
		s.srv.Go(func() {
			ctx, cancel := context.WithCancel(context.Background())
			defer cancel()
			go func() {
				select {
				case <-s.srv.Done():
					cancel()
				case <-ctx.Done():
				}
			}()
			info := Collect(ctx, cfg, req.CheckRemote)
			if err := s.srv.ReplyWithID(client, reqID, "about_info", info); err != nil {
				logger.Debugf("About", "Failed to send about_info reply: %v", err)
			}
		})
		return nil
	})
}

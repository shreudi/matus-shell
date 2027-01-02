package notifications

import (
	"fmt"
	"strings"

	"github.com/godbus/dbus/v5"
	"github.com/godbus/dbus/v5/introspect"

	"matus/internal/logger"
)

const (
	dbusName      = "org.freedesktop.Notifications"
	dbusPath      = dbus.ObjectPath("/org/freedesktop/Notifications")
	dbusInterface = "org.freedesktop.Notifications"
)

const introspectXML = `
<node>
	<interface name="org.freedesktop.Notifications">
		<method name="GetCapabilities">
			<arg direction="out" name="capabilities" type="as"/>
		</method>
		<method name="Notify">
			<arg direction="in" name="app_name" type="s"/>
			<arg direction="in" name="replaces_id" type="u"/>
			<arg direction="in" name="app_icon" type="s"/>
			<arg direction="in" name="summary" type="s"/>
			<arg direction="in" name="body" type="s"/>
			<arg direction="in" name="actions" type="as"/>
			<arg direction="in" name="hints" type="a{sv}"/>
			<arg direction="in" name="expire_timeout" type="i"/>
			<arg direction="out" name="id" type="u"/>
		</method>
		<method name="CloseNotification">
			<arg direction="in" name="id" type="u"/>
		</method>
		<method name="GetServerInformation">
			<arg direction="out" name="name" type="s"/>
			<arg direction="out" name="vendor" type="s"/>
			<arg direction="out" name="version" type="s"/>
			<arg direction="out" name="spec_version" type="s"/>
		</method>
		<signal name="NotificationClosed">
			<arg name="id" type="u"/>
			<arg name="reason" type="u"/>
		</signal>
		<signal name="ActionInvoked">
			<arg name="id" type="u"/>
			<arg name="action_key" type="s"/>
		</signal>
	</interface>` + introspect.IntrospectDataString + `
</node>`

type dbusHandler struct {
	svc *Service
}

func (h *dbusHandler) GetCapabilities() ([]string, *dbus.Error) {
	return []string{
		"actions",
		"action-icons",
		"body",
		"body-hyperlinks",
		"body-images",
		"body-markup",
		"icon-static",
		"persistence",
	}, nil
}

func (h *dbusHandler) GetServerInformation() (string, string, string, string, *dbus.Error) {
	return "Matushell", "Matushell", "1.0.0", "1.2", nil
}

func (h *dbusHandler) Notify(
	appName string,
	replacesID uint32,
	appIcon string,
	summary string,
	body string,
	actions []string,
	hints map[string]dbus.Variant,
	expireTimeout int32,
) (uint32, *dbus.Error) {
	id := h.svc.handleNotify(appName, replacesID, appIcon, summary, body, actions, hints, expireTimeout)
	return id, nil
}

func (h *dbusHandler) CloseNotification(id uint32) *dbus.Error {
	h.svc.handleCloseFromDBus(id)
	return nil
}

func (s *Service) startDBus() error {
	conn, err := dbus.ConnectSessionBus()
	if err != nil {
		return fmt.Errorf("connect session bus: %w", err)
	}

	handler := &dbusHandler{svc: s}
	if err := conn.Export(handler, dbusPath, dbusInterface); err != nil {
		_ = conn.Close()
		return fmt.Errorf("export %s: %w", dbusInterface, err)
	}
	if err := conn.Export(introspect.Introspectable(introspectXML), dbusPath, "org.freedesktop.DBus.Introspectable"); err != nil {
		_ = conn.Close()
		return fmt.Errorf("export introspect: %w", err)
	}

	flags := dbus.NameFlagDoNotQueue | dbus.NameFlagReplaceExisting | dbus.NameFlagAllowReplacement
	reply, err := conn.RequestName(dbusName, flags)
	if err != nil {
		_ = conn.Close()
		return fmt.Errorf("request name %s: %w", dbusName, err)
	}
	if reply != dbus.RequestNameReplyPrimaryOwner && reply != dbus.RequestNameReplyAlreadyOwner {
		_ = conn.Close()
		return fmt.Errorf("name %s already owned (reply=%d)", dbusName, reply)
	}

	s.dbusMu.Lock()
	s.dbusConn = conn
	s.dbusMu.Unlock()

	logger.Infof("Notifications", "Claimed %s on session DBus", dbusName)
	return nil
}

func (s *Service) emitNotificationClosed(id, reason uint32) {
	s.dbusMu.Lock()
	conn := s.dbusConn
	s.dbusMu.Unlock()
	if conn == nil {
		return
	}
	if err := conn.Emit(dbusPath, dbusInterface+".NotificationClosed", id, reason); err != nil {
		logger.Debugf("Notifications", "failed to emit NotificationClosed(%d, %d): %v", id, reason, err)
	}
}

func (s *Service) emitActionInvoked(id uint32, actionKey string) {
	s.dbusMu.Lock()
	conn := s.dbusConn
	s.dbusMu.Unlock()
	if conn == nil {
		return
	}
	if err := conn.Emit(dbusPath, dbusInterface+".ActionInvoked", id, actionKey); err != nil {
		logger.Debugf("Notifications", "failed to emit ActionInvoked(%d, %s): %v", id, actionKey, err)
	}
}

// parseActions pairs FreeDesktop alternating [key, label, ...] into []Action.
func parseActions(raw []string) []Action {
	if len(raw) < 2 {
		return []Action{}
	}
	out := make([]Action, 0, len(raw)/2)
	for i := 0; i+1 < len(raw); i += 2 {
		out = append(out, Action{
			Key:  raw[i],
			Text: raw[i+1],
		})
	}
	return out
}

func hintBool(hints map[string]dbus.Variant, key string) bool {
	v, ok := hints[key]
	if !ok {
		return false
	}
	switch val := v.Value().(type) {
	case bool:
		return val
	case uint8:
		return val != 0
	case int32:
		return val != 0
	case uint32:
		return val != 0
	default:
		return false
	}
}

func hintString(hints map[string]dbus.Variant, keys ...string) string {
	for _, k := range keys {
		v, ok := hints[k]
		if !ok {
			continue
		}
		if str, ok := v.Value().(string); ok && strings.TrimSpace(str) != "" {
			return str
		}
	}
	return ""
}

func hintUrgency(hints map[string]dbus.Variant) int {
	v, ok := hints["urgency"]
	if !ok {
		return UrgencyNormal
	}
	var u int
	switch val := v.Value().(type) {
	case byte:
		u = int(val)
	case int32:
		u = int(val)
	case uint32:
		u = int(val)
	case int64:
		u = int(val)
	case int:
		u = val
	default:
		return UrgencyNormal
	}
	if u < UrgencyLow || u > UrgencyCritical {
		return UrgencyNormal
	}
	return u
}

func hintImageData(hints map[string]dbus.Variant, keys ...string) *ImageDataHint {
	for _, k := range keys {
		v, ok := hints[k]
		if !ok {
			continue
		}
		parsed := decodeImageDataVariant(v.Value())
		if parsed != nil {
			return parsed
		}
	}
	return nil
}

func decodeImageDataVariant(raw any) *ImageDataHint {
	fields, ok := raw.([]any)
	if !ok || len(fields) < 7 {
		return nil
	}
	w, ok1 := asInt32(fields[0])
	h, ok2 := asInt32(fields[1])
	stride, ok3 := asInt32(fields[2])
	hasAlpha, ok4 := fields[3].(bool)
	bps, ok5 := asInt32(fields[4])
	channels, ok6 := asInt32(fields[5])
	data, ok7 := fields[6].([]byte)
	if !ok1 || !ok2 || !ok3 || !ok4 || !ok5 || !ok6 || !ok7 {
		return nil
	}
	return &ImageDataHint{
		Width:         w,
		Height:        h,
		Rowstride:     stride,
		HasAlpha:      hasAlpha,
		BitsPerSample: bps,
		Channels:      channels,
		Data:          data,
	}
}

func asInt32(v any) (int32, bool) {
	switch n := v.(type) {
	case int32:
		return n, true
	case uint32:
		return int32(n), true
	case int:
		return int32(n), true
	case int64:
		return int32(n), true
	default:
		return 0, false
	}
}

package notifications

// Close reason constants defined by the FreeDesktop Notification Specification.
const (
	CloseReasonExpired     uint32 = 1
	CloseReasonDismissed   uint32 = 2
	CloseReasonClosedByApp uint32 = 3
	CloseReasonUndefined   uint32 = 4
)

// Urgency levels defined by the FreeDesktop Notification Specification.
const (
	UrgencyLow      = 0
	UrgencyNormal   = 1
	UrgencyCritical = 2
)

// Action represents a single interactive action button on a notification.
type Action struct {
	Key  string `json:"key"`
	Text string `json:"text"`
}

// Notification represents a live notification tracked by the daemon.
type Notification struct {
	ID             uint32   `json:"id"`
	AppName        string   `json:"appName"`
	AppIcon        string   `json:"appIcon"`
	Summary        string   `json:"summary"`
	Body           string   `json:"body"`
	Image          string   `json:"image"`
	Urgency        int      `json:"urgency"`
	ExpireTimeout  int32    `json:"expireTimeout"`
	Actions        []Action `json:"actions"`
	HasActionIcons bool     `json:"hasActionIcons"`
	Resident       bool     `json:"resident"`
	Transient      bool     `json:"transient"`
	DesktopEntry   string   `json:"desktopEntry"`
	CreatedAt      int64    `json:"createdAt"`
}

// HistoryEntry mirrors the QML notification history shape consumed by NotificationGroupedCard.
type HistoryEntry struct {
	NotifID        string   `json:"notifId"`
	Summary        string   `json:"summary"`
	Body           string   `json:"body"`
	AppName        string   `json:"appName"`
	AppIcon        string   `json:"appIcon"`
	Image          string   `json:"image"`
	Urgency        int      `json:"urgency"`
	Timestamp      int64    `json:"timestamp"`
	DisplayAppName string   `json:"displayAppName"`
	DesktopEntry   string   `json:"desktopEntry,omitempty"`
	Actions        []Action `json:"actions"`
}

// ImageDataHint holds decoded raw pixel data from FreeDesktop image-data / icon_data hints.
type ImageDataHint struct {
	Width         int32
	Height        int32
	Rowstride     int32
	HasAlpha      bool
	BitsPerSample int32
	Channels      int32
	Data          []byte
}

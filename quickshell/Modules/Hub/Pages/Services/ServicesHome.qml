pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Rows
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Services.Components

HubPageBase {
    id: root

    title: "Services"

    ClockFormatSettings {}

    WeatherSettings {}

    HubSectionHeader {
        text: "System Services"
    }

    HubNavRow {
        iconName: "bedtime"
        title: "Night Light Settings"
        subtitle: "Configure night temperature, day temperature, and scheduled starts"
        onClicked: root.hubState.openSubPage("services/night-light")
    }

    HubNavRow {
        iconName: "schedule"
        title: "Idle Settings"
        subtitle: "Configure auto lock timer, screen off timeout, and auto suspend settings"
        onClicked: root.hubState.openSubPage("services/idle")
    }

    HubNavRow {
        iconName: "sports_esports"
        title: "Game Mode Settings"
        subtitle: "Configure shell features, direct scanout, and Hyprland performance overrides"
        onClicked: root.hubState.openSubPage("services/gamemode")
    }

    HubNavRow {
        iconName: "videocam"
        title: "Recording Settings"
        subtitle: "Configure recording framerate, quality, and encoder preset"
        onClicked: root.hubState.openSubPage("services/recordings")
    }

    HubNavRow {
        iconName: "volume_up"
        title: "Sound Effects"
        subtitle: "Configure UI feedback, system event sounds, and volume levels"
        onClicked: root.hubState.openSubPage("services/sound-effects")
    }

    HubSectionHeader {
        text: "Notifications & OSD"
    }

    HubNavRow {
        iconName: "notifications"
        title: "Notification Settings"
        subtitle: "Popup position, do not disturb, and fullscreen behavior"
        onClicked: root.hubState.openSubPage("services/notifications")
    }

    // OSD fullscreen toggle
    MatusToggleRow {
        configKey: "appearance.osdFullscreenPopups"
        iconName: "fullscreen"
        title: "Show OSD in fullscreen"
        subtitle: !enabled ? "Unavailable while Game Mode hides shell on fullscreen" : (checked ? "OSD appears in fullscreen" : "OSD hidden while in fullscreen")
        active: checked
        checked: MatusConfig.appearance.osdFullscreenPopups
        enabled: !MatusGamemodeService.isLocked("fullscreen")
    }
}

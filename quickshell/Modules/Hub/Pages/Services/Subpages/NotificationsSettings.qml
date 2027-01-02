pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Rows
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Services.Components

HubPageBase {
    id: root

    title: "Notification Settings"
    isSubPage: true

    // Settings
    HubSectionHeader {
        first: true
        text: "Settings"
    }

    // Popup behavior
    NotifPositionOption {
        tone: root.tone
        position: MatusConfig.notifications.position
        onPositionSelected: function (position) {
            MatusConfig.notifications.position = position
            MatusLogger.log("Set", "Notification popup position: " + position)
        }
    }

    MatusToggleRow {
        configKey: "notifications.fullscreenPopups"
        iconName: "fullscreen"
        title: "Show in fullscreen"
        subtitle: !enabled ? "Unavailable while Game Mode hides shell on fullscreen" : (checked ? "Popups appear in fullscreen" : "Popups hidden while in fullscreen")
        active: checked
        checked: MatusConfig.notifications.fullscreenPopups
        enabled: !MatusGamemodeService.isLocked("fullscreen")
    }

    MatusToggleRow {
        iconName: "notifications_off"
        iconActiveName: "notifications"
        title: "Do Not Disturb"
        subtitle: MatusNotificationService.dndEnabled ? "Popups silenced (notifications still be saved in history)" : "Popups appear as they arrive"
        active: MatusNotificationService.dndEnabled
        checked: MatusNotificationService.dndEnabled
        onToggled: MatusNotificationService.toggleDnd()
    }

    MatusToggleRow {
        configKey: "notifications.showCriticalAlways"
        iconName: "priority"
        title: "Always show critical"
        subtitle: checked ? "Critical popups bypass DND and fullscreen" : "Critical popups follow DND and fullscreen rules"
        active: checked
        checked: MatusConfig.notifications.showCriticalAlways
    }
}

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    title: "Notifications Settings"
    isSubPage: true

    MatusConnectedRow {
        interactive: false
        active: true
        iconName: "notifications"
        title: "Bar toggle style"
        subtitle: MatusConfig.iconWidgetStyle("notificationToggle") === "material" ? "Expressive Material cookie button" : "Plain circular icon on the bar slot"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Simple", "Material"]
                currentIndex: MatusConfig.iconWidgetStyle("notificationToggle") === "material" ? 1 : 0
                onSelected: function (index) {
                    const style = index === 1 ? "material" : "simple"
                    MatusConfig.setIconWidgetStyle("notificationToggle", style)
                    MatusLogger.log("Set", "Notification toggle style: " + style)
                }
            }
        ]
    }

    MatusConnectedRow {
        interactive: false
        active: true
        iconName: "ads_click"
        title: "Click action"
        subtitle: MatusConfig.bar.widgets.notifications.clickAction === "dashboard" ? "Opens the dashboard notifications view" : "Toggles the notifications sidebar"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Sidebar", "Dashboard"]
                currentIndex: MatusConfig.bar.widgets.notifications.clickAction === "dashboard" ? 1 : 0
                onSelected: function (index) {
                    const action = index === 1 ? "dashboard" : "sidebar"
                    MatusConfig.bar.widgets.notifications.clickAction = action
                    MatusLogger.log("Set", "Notification toggle click action: " + action)
                }
            }
        ]
    }
}

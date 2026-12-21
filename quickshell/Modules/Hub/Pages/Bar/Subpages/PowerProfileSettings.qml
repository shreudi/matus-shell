import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    title: "Power Profile"
    isSubPage: true

    MatusConnectedRow {
        interactive: false
        iconName: "interests"
        title: "Widget style"
        active: true
        subtitle: MatusConfig.bar.widgets.powerProfile.style === "material" ? "Capsule gauge with shape-morphing profile chip" : "Plain status glyphs, no containers"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Simple", "Material"]
                currentIndex: MatusConfig.bar.widgets.powerProfile.style === "material" ? 1 : 0
                onSelected: function (index) {
                    const style = index === 1 ? "material" : "simple"
                    MatusConfig.bar.widgets.powerProfile.style = style
                    MatusLogger.log("Set", "Power profile widget style: " + style)
                }
            }
        ]
    }

    MatusToggleRow {
        iconName: "battery_saver"
        title: "Battery only"
        active: MatusConfig.bar.widgets.powerProfile.batteryOnly
        subtitle: "Hide the power profile chip when a battery is present"
        checked: MatusConfig.bar.widgets.powerProfile.batteryOnly
        configKey: "bar.widgets.powerProfile.batteryOnly"
    }

    MatusToggleRow {
        iconName: "percent"
        title: "Show battery percentage"
        active: MatusConfig.bar.widgets.powerProfile.showPercentage
        subtitle: "Percentage digits next to the battery indicator"
        checked: MatusConfig.bar.widgets.powerProfile.showPercentage
        configKey: "bar.widgets.powerProfile.showPercentage"
    }

    MatusConnectedRow {
        interactive: false
        active: true
        iconName: "ads_click"
        title: "Click action"
        subtitle: MatusConfig.bar.widgets.powerProfile.clickAction === "dashboard" ? "Opens the dashboard battery view" : "Toggles the power profile popout"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Popout", "Dashboard"]
                currentIndex: MatusConfig.bar.widgets.powerProfile.clickAction === "dashboard" ? 1 : 0
                onSelected: function (index) {
                    const action = index === 1 ? "dashboard" : "popout"
                    MatusConfig.bar.widgets.powerProfile.clickAction = action
                    MatusLogger.log("Set", "Power profile click action: " + action)
                }
            }
        ]
    }
}

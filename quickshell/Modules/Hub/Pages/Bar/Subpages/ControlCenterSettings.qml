import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    title: "Control Center Settings"
    isSubPage: true

    MatusConnectedRow {
        interactive: false
        active: true
        iconName: "tune"
        title: "Bar toggle look"
        subtitle: MatusConfig.bar.widgets.controlCenter.style === "material" ? "Dashboard panel button indicator row" : "Status icons, dot spacer, and primary action glyphs"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Simple", "Material"]
                currentIndex: MatusConfig.bar.widgets.controlCenter.style === "material" ? 1 : 0
                onSelected: function (index) {
                    MatusConfig.bar.widgets.controlCenter.style = index === 1 ? "material" : "simple"
                    MatusLogger.log("Set", "Control Center toggle look: " + MatusConfig.bar.widgets.controlCenter.style)
                }
            }
        ]
    }

    MatusConnectedRow {
        interactive: false
        active: true
        iconName: "ads_click"
        title: "Click action"
        subtitle: MatusConfig.bar.widgets.controlCenter.clickAction === "dashboard" ? "Opens the dashboard control center view" : "Toggles the control center sidebar"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Sidebar", "Dashboard"]
                currentIndex: MatusConfig.bar.widgets.controlCenter.clickAction === "dashboard" ? 1 : 0
                onSelected: function (index) {
                    const action = index === 1 ? "dashboard" : "sidebar"
                    MatusConfig.bar.widgets.controlCenter.clickAction = action
                    MatusLogger.log("Set", "Control Center click action: " + action)
                }
            }
        ]
    }
}

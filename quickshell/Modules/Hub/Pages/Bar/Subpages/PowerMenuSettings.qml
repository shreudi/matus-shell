import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    title: "Power Menu Settings"
    isSubPage: true

    MatusConnectedRow {
        interactive: false
        active: true
        iconName: "power_settings_new"
        title: "Bar toggle style"
        subtitle: MatusConfig.bar.widgets.powerMenu.style === "material" ? "Expressive circle chip with Material cookie button" : "Bare icon on the bar slot"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Simple", "Material"]
                currentIndex: MatusConfig.bar.widgets.powerMenu.style === "material" ? 1 : 0
                onSelected: function (index) {
                    MatusConfig.bar.widgets.powerMenu.style = index === 1 ? "material" : "simple"
                    MatusLogger.log("Set", "Power menu style: " + MatusConfig.bar.widgets.powerMenu.style)
                }
            }
        ]
    }
}

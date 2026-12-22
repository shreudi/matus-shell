pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// User card settings — shared preset for every size variant.
HubPageBase {
    id: root

    title: "User Card Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "User Card"
    }

    MatusConnectedRow {
        interactive: false
        iconName: "category"
        title: "Preset"
        subtitle: "Wallpaper, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: MatusWidgetRegistry.widgetStyleModel
                currentIndex: MatusWidgetRegistry.widgetStyleIndex(MatusConfig.backgroundWidgets.usercard.style)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.usercard.style = MatusWidgetRegistry.widgetStyleModel[index].value
                    MatusLogger.log("Set", "Usercard preset: " + MatusWidgetRegistry.widgetStyleModel[index].value)
                }
            }
        ]
    }
}

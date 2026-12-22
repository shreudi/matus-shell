pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// Calendar settings — shared preset for every size variant.
HubPageBase {
    id: root

    title: "Calendar Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Calendar"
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
                currentIndex: MatusWidgetRegistry.widgetStyleIndex(MatusConfig.backgroundWidgets.calendar.style)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.calendar.style = MatusWidgetRegistry.widgetStyleModel[index].value
                    MatusLogger.log("Set", "Calendar preset: " + MatusWidgetRegistry.widgetStyleModel[index].value)
                }
            }
        ]
    }
}

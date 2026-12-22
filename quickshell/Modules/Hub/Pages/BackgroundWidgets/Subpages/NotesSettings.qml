pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// Notes settings — shared preset for every size variant.
HubPageBase {
    id: root

    title: "Sticky Notes Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Sticky Notes"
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
                currentIndex: MatusWidgetRegistry.widgetStyleIndex(MatusConfig.backgroundWidgets.notes.style)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.notes.style = MatusWidgetRegistry.widgetStyleModel[index].value
                    MatusLogger.log("Set", "Notes preset: " + MatusWidgetRegistry.widgetStyleModel[index].value)
                }
            }
        ]
    }
}

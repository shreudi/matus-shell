pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// Todo settings — shared preset for every size variant.
HubPageBase {
    id: root

    title: "Todo Checklist Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "To-Do Checklist"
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
                currentIndex: MatusWidgetRegistry.widgetStyleIndex(MatusConfig.backgroundWidgets.todo.style)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.todo.style = MatusWidgetRegistry.widgetStyleModel[index].value
                    MatusLogger.log("Set", "Todo preset: " + MatusWidgetRegistry.widgetStyleModel[index].value)
                }
            }
        ]
    }
}

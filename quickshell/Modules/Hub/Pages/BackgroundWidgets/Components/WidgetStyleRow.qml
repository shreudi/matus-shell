pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows

// Shared preset style picker row for styleable background widget subpages
MatusConnectedRow {
    id: root

    required property var configNode
    property string logLabel: "Widget preset"

    interactive: false
    iconName: "category"
    title: "Preset"
    subtitle: "Wallpaper, frosted Blur, or solid Material surface"
    active: true

    rightChildren: [
        MatusConnectedButton {
            model: MatusWidgetRegistry.widgetStyleModel
            currentIndex: MatusWidgetRegistry.widgetStyleIndex(root.configNode ? root.configNode.style : "material")
            onSelected: function (index) {
                if (!root.configNode)
                    return
                var value = MatusWidgetRegistry.widgetStyleModel[index].value
                root.configNode.style = value
                MatusLogger.log("Set", root.logLabel + ": " + value)
            }
        }
    ]
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    readonly property var _backdropModel: [
        {
            "text": "Glass",
            "value": "glass"
        },
        {
            "text": "Material",
            "value": "material"
        },
        {
            "text": "Blur",
            "value": "blur"
        }
    ]

    readonly property bool _sunMaterialMode: MatusConfig.backgroundWidgets.weather.sun.style === "material"

    function _sunBackdropIndex(): int {
        var s = MatusConfig.backgroundWidgets.weather.sun.style || "material"
        for (let i = 0; i < root._backdropModel.length; i++) {
            if (root._backdropModel[i].value === s)
                return i
        }
        return 1
    }

    title: "Sun & Daylight Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Sun & Daylight"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.weather.sun.compact.enabled"
        iconName: "wb_twilight"
        title: "Sun Compact"
        subtitle: "Show the next sunrise or sunset countdown pill"
        active: MatusConfig.backgroundWidgets.weather.sun.compact.enabled
        checked: MatusConfig.backgroundWidgets.weather.sun.compact.enabled
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.weather.sun.times.enabled"
        iconName: "wb_sunny"
        title: "Sun Times"
        subtitle: "Show sunrise and sunset stacked with a wavy divider"
        active: MatusConfig.backgroundWidgets.weather.sun.times.enabled
        checked: MatusConfig.backgroundWidgets.weather.sun.times.enabled
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.weather.sun.arc.enabled"
        iconName: "routine"
        title: "Sun Arc"
        subtitle: "Show the sun path arc, countdown, and daylight duration"
        active: MatusConfig.backgroundWidgets.weather.sun.arc.enabled
        checked: MatusConfig.backgroundWidgets.weather.sun.arc.enabled
    }

    MatusConnectedRow {
        interactive: false
        iconName: "blur_on"
        title: "Widget backdrop"
        subtitle: "Glass, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._backdropModel
                currentIndex: root._sunBackdropIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.weather.sun.style = root._backdropModel[index].value
                    MatusLogger.log("Set", "Sun widget backdrop: " + root._backdropModel[index].value)
                }
            }
        ]
    }

    ColorPaletteGrid {
        visible: root._sunMaterialMode
        iconName: "palette"
        title: "Widget background"
        subtitle: "Matugen role for the card surface"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.weather.sun.backgroundColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.weather.sun.backgroundColor = value
            MatusLogger.log("Set", "Sun widget background: " + value)
        }
    }

    ColorPaletteGrid {
        visible: root._sunMaterialMode
        iconName: "palette"
        title: "Widget accent"
        subtitle: "Matugen role for sun icons, arc progress, and highlights"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.weather.sun.accentColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.weather.sun.accentColor = value
            MatusLogger.log("Set", "Sun widget accent: " + value)
        }
    }
}

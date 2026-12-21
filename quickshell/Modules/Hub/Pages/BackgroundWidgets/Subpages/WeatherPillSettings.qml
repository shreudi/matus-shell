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

    readonly property bool _pillMaterialMode: MatusConfig.backgroundWidgets.weather.pill.enabled && (MatusConfig.backgroundWidgets.weather.pill.style === "material" || !MatusConfig.backgroundWidgets.weather.pill.style)

    function _pillBackdropIndex() {
        var s = MatusConfig.backgroundWidgets.weather.pill.style || "material"
        for (let i = 0; i < root._backdropModel.length; i++) {
            if (root._backdropModel[i].value === s)
                return i
        }
        return 1
    }

    title: "Weather Pill Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Weather Pill"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.weather.pill.enabled"
        iconName: "partly_cloudy_day"
        title: "Weather pill"
        subtitle: "Compact circular weather pill tile"
        active: MatusConfig.backgroundWidgets.weather.pill.enabled
        checked: MatusConfig.backgroundWidgets.weather.pill.enabled
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.weather.pill.enabled
        interactive: false
        iconName: "blur_on"
        title: "Pill backdrop"
        subtitle: "Ambient glass reflection, frosted blur or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._backdropModel
                currentIndex: root._pillBackdropIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.weather.pill.style = root._backdropModel[index].value
                    MatusLogger.log("Set", "Weather pill backdrop: " + root._backdropModel[index].value)
                }
            }
        ]
    }

    ColorPaletteGrid {
        visible: root._pillMaterialMode
        iconName: "palette"
        title: "Pill background"
        subtitle: "Matugen role for the pill surface"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.weather.pill.backgroundColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.weather.pill.backgroundColor = value
            MatusLogger.log("Set", "Weather pill background: " + value)
        }
    }

    ColorPaletteGrid {
        visible: root._pillMaterialMode
        iconName: "palette"
        title: "Pill accent"
        subtitle: "Matugen role for the condition icon and temperature"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.weather.pill.accentColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.weather.pill.accentColor = value
            MatusLogger.log("Set", "Weather pill accent: " + value)
        }
    }
}

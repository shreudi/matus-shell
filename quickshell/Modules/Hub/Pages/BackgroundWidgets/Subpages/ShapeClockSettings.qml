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
            "text": "Wallpaper",
            "value": "wallpaper"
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

    readonly property bool _materialMode: MatusConfig.backgroundWidgets.clock.shape.style === "material"

    function _backdropIndex(): int {
        const s = MatusConfig.backgroundWidgets.clock.shape.style || "material"
        for (let i = 0; i < root._backdropModel.length; i++) {
            if (root._backdropModel[i].value === s)
                return i
        }
        return 1
    }

    title: "Shape Clock Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Shape Clock"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.clock.shape.enabled"
        iconName: "cookie"
        title: "Shape clock"
        subtitle: "Time and date inside an expressive wavy shape"
        active: MatusConfig.backgroundWidgets.clock.shape.enabled
        checked: MatusConfig.backgroundWidgets.clock.shape.enabled
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.clock.shape.enabled
        configKey: "backgroundWidgets.clock.shape.showDate"
        iconName: "calendar_today"
        title: "Show date"
        subtitle: "Display the short date beneath the time"
        active: MatusConfig.backgroundWidgets.clock.shape.showDate
        checked: MatusConfig.backgroundWidgets.clock.shape.showDate
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.clock.shape.enabled
        configKey: "backgroundWidgets.clock.shape.showSeconds"
        iconName: "timelapse"
        title: "Rotate on seconds"
        subtitle: "Step the shape rotation with each second"
        active: MatusConfig.backgroundWidgets.clock.shape.showSeconds
        checked: MatusConfig.backgroundWidgets.clock.shape.showSeconds
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.shape.enabled
        interactive: false
        iconName: "blur_on"
        title: "Widget backdrop"
        subtitle: "Wallpaper, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._backdropModel
                currentIndex: root._backdropIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.shape.style = root._backdropModel[index].value
                    MatusLogger.log("Set", "Shape clock backdrop: " + root._backdropModel[index].value)
                }
            }
        ]
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.shape.enabled && root._materialMode
        iconName: "palette"
        title: "Card background"
        subtitle: "Matugen role for the outer rounded card"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.shape.backgroundColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.shape.backgroundColor = value
            MatusLogger.log("Set", "Shape clock background: " + value)
        }
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.shape.enabled
        iconName: "palette"
        title: "Shape accent"
        subtitle: "Matugen role for the inner expressive shape"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.shape.accentColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.shape.accentColor = value
            MatusLogger.log("Set", "Shape clock accent: " + value)
        }
    }
}

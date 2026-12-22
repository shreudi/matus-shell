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

    readonly property bool _cardMaterialMode: MatusConfig.backgroundWidgets.weather.card.style === "material"

    function _cardBackdropIndex() {
        var s = MatusConfig.backgroundWidgets.weather.card.style || "material"
        for (let i = 0; i < root._backdropModel.length; i++) {
            if (root._backdropModel[i].value === s)
                return i
        }
        return 1
    }

    title: "Weather Card Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Weather Card"
    }

    MatusConnectedRow {
        interactive: false
        iconName: "blur_on"
        title: "Card backdrop"
        subtitle: "Wallpaper, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._backdropModel
                currentIndex: root._cardBackdropIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.weather.card.style = root._backdropModel[index].value
                    MatusLogger.log("Set", "Weather card backdrop: " + root._backdropModel[index].value)
                }
            }
        ]
    }

    ColorPaletteGrid {
        visible: root._cardMaterialMode
        iconName: "palette"
        title: "Card background"
        subtitle: "Matugen role for the card surface"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.weather.card.backgroundColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.weather.card.backgroundColor = value
            MatusLogger.log("Set", "Weather card background: " + value)
        }
    }

    ColorPaletteGrid {
        visible: root._cardMaterialMode
        iconName: "palette"
        title: "Card accent"
        subtitle: "Matugen role for temperature, icons and highlights"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.weather.card.accentColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.weather.card.accentColor = value
            MatusLogger.log("Set", "Weather card accent: " + value)
        }
    }
}

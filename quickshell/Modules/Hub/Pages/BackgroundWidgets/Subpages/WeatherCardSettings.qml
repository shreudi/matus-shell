pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.BackgroundWidgets.Components

HubPageBase {
    id: root

    readonly property bool _cardMaterialMode: MatusConfig.backgroundWidgets.weather.card.style === "material"

    title: "Weather Card Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Weather Card"
    }

    WidgetStyleRow {
        iconName: "blur_on"
        title: "Card backdrop"
        configNode: MatusConfig.backgroundWidgets.weather.card
        logLabel: "Weather card backdrop"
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

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    title: "Poster Clock Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Poster Clock"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.clock.poster.enabled"
        iconName: "format_bold"
        title: "Poster clock"
        subtitle: "Tall stacked bold hour and minute digits"
        active: MatusConfig.backgroundWidgets.clock.poster.enabled
        checked: MatusConfig.backgroundWidgets.clock.poster.enabled
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.clock.poster.enabled
        configKey: "backgroundWidgets.clock.poster.showCard"
        iconName: "rounded_corner"
        title: "Translucent card"
        subtitle: "Show a subtle rounded backdrop behind the digits"
        active: MatusConfig.backgroundWidgets.clock.poster.showCard
        checked: MatusConfig.backgroundWidgets.clock.poster.showCard
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.poster.enabled && MatusConfig.backgroundWidgets.clock.poster.showCard
        iconName: "palette"
        title: "Card tint"
        subtitle: "Matugen role for the translucent backdrop"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.poster.backgroundColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.poster.backgroundColor = value
            MatusLogger.log("Set", "Poster clock card tint: " + value)
        }
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.poster.enabled
        iconName: "palette"
        title: "Digit color"
        subtitle: "Matugen role for the poster digits"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.poster.textColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.poster.textColor = value
            MatusLogger.log("Set", "Poster clock digit color: " + value)
        }
    }
}

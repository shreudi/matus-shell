pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Rows
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.BackgroundWidgets.Components

HubPageBase {
    id: root

    readonly property bool _materialMode: MatusConfig.backgroundWidgets.clock.stackedCard.style === "material"

    title: "Stacked Card Clock Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Stacked Card Clock"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.clock.stackedCard.enabled"
        iconName: "splitscreen"
        title: "Stacked card clock"
        subtitle: "Rounded card with stacked hours over minutes and date"
        active: MatusConfig.backgroundWidgets.clock.stackedCard.enabled
        checked: MatusConfig.backgroundWidgets.clock.stackedCard.enabled
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.clock.stackedCard.enabled
        configKey: "backgroundWidgets.clock.stackedCard.showDate"
        iconName: "calendar_today"
        title: "Show date"
        subtitle: "Display the short date beneath the time"
        active: MatusConfig.backgroundWidgets.clock.stackedCard.showDate
        checked: MatusConfig.backgroundWidgets.clock.stackedCard.showDate
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.clock.stackedCard.enabled
        configKey: "backgroundWidgets.clock.stackedCard.showSeconds"
        iconName: "timelapse"
        title: "Show seconds"
        subtitle: "Append seconds to the date line"
        active: MatusConfig.backgroundWidgets.clock.stackedCard.showSeconds
        checked: MatusConfig.backgroundWidgets.clock.stackedCard.showSeconds
    }

    WidgetStyleRow {
        visible: MatusConfig.backgroundWidgets.clock.stackedCard.enabled
        iconName: "blur_on"
        title: "Widget backdrop"
        configNode: MatusConfig.backgroundWidgets.clock.stackedCard
        logLabel: "Stacked card clock backdrop"
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.stackedCard.enabled && root._materialMode
        iconName: "palette"
        title: "Card background"
        subtitle: "Matugen role for the rounded square card"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.stackedCard.backgroundColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.stackedCard.backgroundColor = value
            MatusLogger.log("Set", "Stacked card clock background: " + value)
        }
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.stackedCard.enabled
        iconName: "palette"
        title: "Minute accent"
        subtitle: "Matugen role for the minute digits"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.stackedCard.accentColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.stackedCard.accentColor = value
            MatusLogger.log("Set", "Stacked card clock accent: " + value)
        }
    }
}

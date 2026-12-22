pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    readonly property bool _materialMode: MatusConfig.backgroundWidgets.clock.oval.style === "material"

    title: "Oval Clock Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Oval Clock"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.clock.oval.enabled"
        iconName: "radio_button_unchecked"
        title: "Oval clock"
        subtitle: "Circular clock face with a pill time band"
        active: MatusConfig.backgroundWidgets.clock.oval.enabled
        checked: MatusConfig.backgroundWidgets.clock.oval.enabled
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.clock.oval.enabled
        configKey: "backgroundWidgets.clock.oval.showDate"
        iconName: "calendar_today"
        title: "Show date"
        subtitle: "Display the day and month below the time band"
        active: MatusConfig.backgroundWidgets.clock.oval.showDate
        checked: MatusConfig.backgroundWidgets.clock.oval.showDate
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.clock.oval.enabled
        configKey: "backgroundWidgets.clock.oval.showSeconds"
        iconName: "timelapse"
        title: "Orbiting seconds dot"
        subtitle: "Show a second indicator orbiting the rim"
        active: MatusConfig.backgroundWidgets.clock.oval.showSeconds
        checked: MatusConfig.backgroundWidgets.clock.oval.showSeconds
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.oval.enabled
        interactive: false
        iconName: "blur_on"
        title: "Widget backdrop"
        subtitle: "Wallpaper, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: MatusWidgetRegistry.widgetStyleModel
                currentIndex: MatusWidgetRegistry.widgetStyleIndex(MatusConfig.backgroundWidgets.clock.oval.style)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.oval.style = MatusWidgetRegistry.widgetStyleModel[index].value
                    MatusLogger.log("Set", "Oval clock backdrop: " + MatusWidgetRegistry.widgetStyleModel[index].value)
                }
            }
        ]
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.oval.enabled && root._materialMode
        iconName: "palette"
        title: "Dial background"
        subtitle: "Matugen role for the circular face"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.oval.backgroundColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.oval.backgroundColor = value
            MatusLogger.log("Set", "Oval clock background: " + value)
        }
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.oval.enabled
        iconName: "palette"
        title: "Pill accent"
        subtitle: "Matugen role for the center time band and seconds dot"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.oval.accentColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.oval.accentColor = value
            MatusLogger.log("Set", "Oval clock accent: " + value)
        }
    }
}

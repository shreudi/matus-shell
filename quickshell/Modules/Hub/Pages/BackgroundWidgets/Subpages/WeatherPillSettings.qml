pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    readonly property bool _pillMaterialMode: MatusConfig.backgroundWidgets.weather.pill.enabled && (MatusConfig.backgroundWidgets.weather.pill.style === "material" || !MatusConfig.backgroundWidgets.weather.pill.style)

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
        subtitle: "Wallpaper, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: MatusWidgetRegistry.widgetStyleModel
                currentIndex: MatusWidgetRegistry.widgetStyleIndex(MatusConfig.backgroundWidgets.weather.pill.style)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.weather.pill.style = MatusWidgetRegistry.widgetStyleModel[index].value
                    MatusLogger.log("Set", "Weather pill backdrop: " + MatusWidgetRegistry.widgetStyleModel[index].value)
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

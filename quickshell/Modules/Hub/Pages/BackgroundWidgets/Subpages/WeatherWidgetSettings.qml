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

    readonly property bool _weatherMaterialMode: MatusConfig.backgroundWidgets.weather.widget.style === "material"

    function _weatherBackdropIndex(): int {
        const s = MatusConfig.backgroundWidgets.weather.widget.style || "material"
        for (let i = 0; i < root._backdropModel.length; i++) {
            if (root._backdropModel[i].value === s)
                return i
        }
        return 1
    }

    title: "Weather Widget Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Weather Widgets"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.weather.widget.compact.enabled"
        iconName: "thermostat"
        title: "Compact"
        subtitle: "Show the compact weather temperature and condition pill"
        active: MatusConfig.backgroundWidgets.weather.widget.compact.enabled
        checked: MatusConfig.backgroundWidgets.weather.widget.compact.enabled
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.weather.widget.current.enabled"
        iconName: "partly_cloudy_day"
        title: "Current"
        subtitle: "Show current temperature, condition, and high/low summary"
        active: MatusConfig.backgroundWidgets.weather.widget.current.enabled
        checked: MatusConfig.backgroundWidgets.weather.widget.current.enabled
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.weather.widget.details.enabled"
        iconName: "water_drop"
        title: "Details"
        subtitle: "Show detailed weather metrics including humidity and wind"
        active: MatusConfig.backgroundWidgets.weather.widget.details.enabled
        checked: MatusConfig.backgroundWidgets.weather.widget.details.enabled
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.weather.widget.forecast.enabled"
        iconName: "calendar_month"
        title: "Forecast"
        subtitle: "Show the multi-day weather forecast overview"
        active: MatusConfig.backgroundWidgets.weather.widget.forecast.enabled
        checked: MatusConfig.backgroundWidgets.weather.widget.forecast.enabled
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.weather.widget.hourly.enabled"
        iconName: "schedule"
        title: "Hourly"
        subtitle: "Show the hourly temperature and condition timeline"
        active: MatusConfig.backgroundWidgets.weather.widget.hourly.enabled
        checked: MatusConfig.backgroundWidgets.weather.widget.hourly.enabled
    }

    MatusConnectedRow {
        interactive: false
        iconName: "blur_on"
        title: "Widget backdrop"
        subtitle: "Wallpaper, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._backdropModel
                currentIndex: root._weatherBackdropIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.weather.widget.style = root._backdropModel[index].value
                    MatusLogger.log("Set", "Weather widget backdrop: " + root._backdropModel[index].value)
                }
            }
        ]
    }

    ColorPaletteGrid {
        visible: root._weatherMaterialMode
        iconName: "palette"
        title: "Widget background"
        subtitle: "Matugen role for the card surface"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.weather.widget.backgroundColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.weather.widget.backgroundColor = value
            MatusLogger.log("Set", "Weather widget background: " + value)
        }
    }

    ColorPaletteGrid {
        iconName: "palette"
        title: "Widget accent"
        subtitle: "Matugen role for weather icons, metrics, and highlights"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.weather.widget.accentColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.weather.widget.accentColor = value
            MatusLogger.log("Set", "Weather widget accent: " + value)
        }
    }
}

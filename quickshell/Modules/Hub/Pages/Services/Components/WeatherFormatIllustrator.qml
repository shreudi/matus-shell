pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Components

// Live weather format preview from the weather service.
MatusConnectedRect {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    readonly property bool _loading: MatusWeatherService.loading

    implicitWidth: parent ? parent.width : 0
    implicitHeight: Math.round(216 * Theming.paddingMultiplier)
    Layout.fillWidth: true
    color: root.effTone.row

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "partly_cloudy_day"
            title: "Weather format"
            subtitle: root._loading ? "Fetching weather data…" : (MatusWeatherService.lastFetchedLocation || MatusWeatherService.location || "Auto-detected location")
            tone: root.effTone
        }

        // Conditions stage
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Math.round(12 * Theming.radiusMultiplier)
            color: root.effTone.bg

            // Fetching state
            Row {
                anchors.centerIn: parent
                spacing: Math.round(10 * Theming.spacingMultiplier)
                visible: root._loading

                MatusSpinner {
                    anchors.verticalCenter: parent.verticalCenter
                }

                MatusText {
                    text: "Fetching weather…"
                    size: Theming.fontSizeSmall
                    color: root.effTone.onVariant
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Weather shape + temperature
            Row {
                anchors.centerIn: parent
                spacing: Math.round(14 * Theming.spacingMultiplier)
                visible: !root._loading

                MaterialShape {
                    width: Math.round(84 * Theming.paddingMultiplier)
                    height: width
                    shape: MaterialShape.Shape.Sunny
                    rotation: -10
                    color: root.effTone.acc

                    MatusIcon {
                        anchors.centerIn: parent
                        text: MatusWeatherService.iconName || "cloud"
                        font.pixelSize: Math.round(38 * Theming.paddingMultiplier)
                        color: root.effTone.accOn
                    }
                }

                ColumnLayout {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(3 * Theming.spacingMultiplier)

                    MatusText {
                        text: MatusWeatherService.temperature
                        size: Math.round(38 * Theming.fontMultiplier)
                        weight: MatusText.Weight.DemiBold
                        color: root.effTone.on
                    }

                    MatusText {
                        text: MatusWeatherService.condition || "—"
                        size: Theming.fontSizeNormal
                        color: root.effTone.onVariant
                    }
                }
            }

            // Humidity & wind stat chips
            Column {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.rightMargin: Math.round(14 * Theming.paddingMultiplier)
                spacing: Math.round(6 * Theming.spacingMultiplier)
                visible: !root._loading && (MatusWeatherService.humidity !== "" || MatusWeatherService.windSpeed !== "")

                MatusChip {
                    showIcon: false
                    text: "Humidity " + MatusWeatherService.humidity
                    textAlignment: Text.AlignHCenter
                    size: MatusChip.Size.XXS
                    tone: root.effTone
                    active: true
                    clickable: false
                    nudgeOnHover: false
                    visible: MatusWeatherService.humidity !== ""
                }

                MatusChip {
                    showIcon: false
                    text: "Wind " + MatusWeatherService.windSpeed
                    textAlignment: Text.AlignHCenter
                    size: MatusChip.Size.XXS
                    tone: root.effTone
                    active: true
                    clickable: false
                    nudgeOnHover: false
                    visible: MatusWeatherService.windSpeed !== ""
                }
            }
        }
    }
}

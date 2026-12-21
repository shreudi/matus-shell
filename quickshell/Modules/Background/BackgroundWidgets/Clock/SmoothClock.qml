pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// Smooth clock widget
Item {
    id: root

    readonly property date now: clock.date
    readonly property bool is12Hour: MatusConfig.services.clock.format.toLowerCase().indexOf("ap") !== -1
    readonly property string timeString: Qt.formatTime(now, MatusConfig.services.clock.format)
    readonly property string dateString: Qt.formatDate(now, "ddd, MMM d")
    readonly property bool hasWeather: MatusWeatherService.temperature !== ""
    readonly property bool showDateAndWeather: MatusConfig.backgroundWidgets.clock.smooth.showDateAndWeather

    implicitWidth: contentLayout.implicitWidth
    implicitHeight: contentLayout.implicitHeight
    width: implicitWidth
    height: implicitHeight

    // Pre-entrance state — PopAnim.start() animates both to their final values
    opacity: 0.0
    scale: 0.9

    Component.onCompleted: Qt.callLater(popAnim.start)

    PopAnim {
        id: popAnim

        target: root
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // Offscreen reference measuring the widest time string so the clock's
    // width and date/weather column position never shift as digits tick
    MatusText {
        id: timeReference

        visible: false
        text: root.is12Hour ? "00:00 PM" : "00:00"
        size: 96
        axes: ({
                "wght": 700,
                "wdth": 100,
                "ROND": 100,
                "opsz": 144
            })
    }

    RowLayout {
        id: contentLayout

        spacing: 18

        // Large digital time digits
        MatusText {
            text: root.timeString
            color: Theming.surfaceOn
            size: 96
            axes: ({
                    "wght": 700,
                    "wdth": 100,
                    "ROND": 100,
                    "opsz": 144
                })
            Layout.preferredWidth: timeReference.implicitWidth
            Layout.alignment: Qt.AlignVCenter
        }

        // Date and weather information column (fixed width so weather changes never shift the widget)
        ColumnLayout {
            visible: root.showDateAndWeather
            Layout.preferredWidth: 240
            Layout.alignment: Qt.AlignVCenter
            spacing: 4

            // Date (e.g. "Fri, Jun 6")
            MatusText {
                text: root.dateString
                color: Theming.surfaceOn
                size: 22
                axes: ({
                        "wght": 600,
                        "wdth": 100,
                        "ROND": 100
                    })
                elide: Text.ElideRight
                maximumLineCount: 1
                horizontalAlignment: Text.AlignLeft
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignLeft
            }

            // Weather row: icon + temperature + description inline
            RowLayout {
                visible: root.hasWeather
                spacing: Theming.spacingSm
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignLeft

                MatusIcon {
                    text: MatusWeatherService.iconName !== "" ? MatusWeatherService.iconName : "wb_sunny"
                    fill: 1
                    color: Theming.surfaceOn
                    font.pixelSize: 22
                    Layout.alignment: Qt.AlignVCenter
                }

                MatusText {
                    text: MatusWeatherService.temperature
                    color: Theming.surfaceOn
                    size: 22
                    axes: ({
                            "wght": 600,
                            "wdth": 100,
                            "ROND": 100
                        })
                    Layout.alignment: Qt.AlignVCenter
                }

                Rectangle {
                    visible: MatusWeatherService.description !== ""
                    Layout.preferredWidth: 6
                    Layout.preferredHeight: 6
                    radius: 6 / 2
                    color: Theming.surfaceOn
                    Layout.alignment: Qt.AlignVCenter
                }

                MatusText {
                    visible: MatusWeatherService.description !== ""
                    text: MatusWeatherService.description
                    color: Theming.surfaceOn
                    size: 22
                    axes: ({
                            "wght": 600,
                            "wdth": 100,
                            "ROND": 100
                        })
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Visual

RowLayout {
    id: root

    readonly property date _now: clock.date
    readonly property string _timeString: Qt.formatTime(root._now, MatusConfig.services.clock.format)
    readonly property string _dateString: Qt.formatDate(root._now, "ddd, MMM d")
    readonly property bool _hasWeather: MatusWeatherService.temperature !== ""

    spacing: Math.round(18 * Theming.spacingMultiplier)

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // Time digits
    MatusText {
        Layout.alignment: Qt.AlignVCenter
        text: root._timeString
        color: Theming.surfaceOn
        size: Math.round(96 * Theming.fontMultiplier)
        axes: ({
                "wght": 700,
                "wdth": 100,
                "ROND": 100,
                "opsz": 144
            })
    }

    // Date and weather column
    ColumnLayout {
        Layout.alignment: Qt.AlignVCenter
        spacing: Math.round(4 * Theming.spacingMultiplier)

        MatusText {
            Layout.alignment: Qt.AlignLeft
            text: root._dateString
            color: Theming.surfaceOn
            size: Math.round(22 * Theming.fontMultiplier)
            axes: ({
                    "wght": 600,
                    "wdth": 100,
                    "ROND": 100
                })
            horizontalAlignment: Text.AlignLeft
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            visible: root._hasWeather
            spacing: Theming.spacingSm

            MatusIcon {
                Layout.alignment: Qt.AlignVCenter
                text: MatusWeatherService.iconName !== "" ? MatusWeatherService.iconName : "wb_sunny"
                fill: 1
                color: Theming.surfaceOn
                font.pixelSize: Math.round(22 * Theming.fontMultiplier)
            }

            MatusText {
                Layout.alignment: Qt.AlignVCenter
                text: MatusWeatherService.temperature
                color: Theming.surfaceOn
                size: Math.round(22 * Theming.fontMultiplier)
                axes: ({
                        "wght": 600,
                        "wdth": 100,
                        "ROND": 100
                    })
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 6
                Layout.preferredHeight: 6
                visible: MatusWeatherService.description !== ""
                radius: 3
                color: Theming.surfaceOn
            }

            MatusText {
                Layout.alignment: Qt.AlignVCenter
                visible: MatusWeatherService.description !== ""
                text: MatusWeatherService.description
                color: Theming.surfaceOn
                size: Math.round(22 * Theming.fontMultiplier)
                axes: ({
                        "wght": 600,
                        "wdth": 100,
                        "ROND": 100
                    })
            }
        }
    }
}

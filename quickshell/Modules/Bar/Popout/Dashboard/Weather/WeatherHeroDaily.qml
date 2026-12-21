pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

ColumnLayout {
    id: root

    property bool isOpen: false

    function resetEntrance() {
        dailyAnim.reset()
    }

    function startEntrance() {
        dailyAnim.start()
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        resetEntrance()
        Qt.callLater(startEntrance)
    }

    Component.onCompleted: {
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    // Width hugs rows — consumers stretch via Layout if they want it wide
    spacing: Theming.spacingSm

    FadeAnim {
        id: dailyAnim

        target: root
        delayBase: 240
    }

    // Empty-state hint while no forecast data has arrived
    MatusText {
        visible: MatusWeatherService.dailyForecast.length === 0
        text: MatusWeatherService.loading ? "Loading forecast…" : "Forecast unavailable"
        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
        size: Theming.fontSizeSmall
    }

    Repeater {
        model: MatusWeatherService.dailyForecast

        delegate: RowLayout {
            id: textRow

            required property var modelData
            required property int index

            readonly property bool isToday: index === 0

            Layout.fillWidth: true
            Layout.preferredHeight: Theming.iconSizeMd
            spacing: Theming.spacing

            transform: Translate {
                id: textTranslate
            }

            SlideAnim {
                id: textAnim

                target: textRow
                slide: textTranslate
                offset: Math.round(10 * Theming.paddingMultiplier)
                delayBase: 240 + Math.min(textRow.index, 6) * 30
            }

            Connections {
                function onIsOpenChanged() {
                    if (root.isOpen) {
                        textAnim.reset()
                        Qt.callLater(textAnim.start)
                    }
                }

                target: root
            }

            //Day weather condition icon (sunny, rainy, etc.)
            MatusIcon {
                text: textRow.modelData.icon
                fill: 1
                color: Theming.withAlpha(Theming.surfaceOn, 0.80)
                font.pixelSize: Theming.iconSizeMd
                Layout.preferredWidth: Theming.iconSizeMd
            }

            // Day label
            MatusText {
                text: textRow.modelData.label
                color: Theming.surfaceOn
                size: Theming.fontSizeSmall
                weight: textRow.isToday ? MatusText.Weight.DemiBold : MatusText.Weight.Medium
                Layout.preferredWidth: Math.round(44 * Theming.paddingMultiplier)
            }

            Item {
                Layout.fillWidth: true
            }

            // Low temperature
            MatusText {
                text: textRow.modelData.low
                color: Theming.withAlpha(Theming.surfaceOn, 0.70)
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.Medium
            }

            // High temperature
            MatusText {
                text: textRow.modelData.high
                color: Theming.surfaceOn
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.DemiBold
            }
        }
    }
}

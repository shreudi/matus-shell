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
        hourlyAnim.reset()
    }

    function startEntrance() {
        hourlyAnim.start()
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        resetEntrance()
        Qt.callLater(startEntrance)
    }

    // Safety net in case construction happens while already open (initial
    // binding evaluation may not deliver the isOpen edge to the handler above)
    Component.onCompleted: {
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    spacing: Theming.spacingSm

    FadeAnim {
        id: hourlyAnim

        target: root
        delayBase: 240
    }

    // Empty-state hint while no forecast data has arrived
    MatusText {
        visible: MatusWeatherService.hourlyForecast.length === 0
        text: MatusWeatherService.loading ? "Loading forecast…" : "Forecast unavailable"
        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
        size: Theming.fontSizeSmall
    }

    MatusFadeFlickable {
        Layout.fillWidth: true
        implicitHeight: hourlyRow.implicitHeight
        contentWidth: hourlyRow.implicitWidth
        clip: true
        flickableDirection: Flickable.HorizontalFlick

        RowLayout {
            id: hourlyRow

            spacing: Theming.spacingSm

            Repeater {
                model: MatusWeatherService.hourlyForecast

                delegate: Rectangle {
                    id: hourCell

                    required property var modelData
                    required property int index

                    readonly property bool isNow: index === 0
                    readonly property bool hourIsNight: modelData.isDay !== undefined ? !modelData.isDay : false

                    implicitWidth: Math.round(64 * Theming.paddingMultiplier)
                    implicitHeight: Math.round(104 * Theming.paddingMultiplier)
                    radius: Theming.radiusMd
                    color: hourCell.isNow ? Theming.primaryContainer : hourCell.hourIsNight ? Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency * 0.8) : Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

                    transform: Translate {
                        id: cardTranslate
                    }

                    SlideAnim {
                        id: cardAnim

                        target: hourCell
                        slide: cardTranslate
                        offset: Math.round(12 * Theming.paddingMultiplier)
                        delayBase: 240 + Math.min(hourCell.index, 8) * 30
                    }

                    Connections {
                        function onIsOpenChanged() {
                            if (root.isOpen) {
                                cardAnim.reset()
                                Qt.callLater(cardAnim.start)
                            }
                        }

                        target: root
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: Theming.spacingSm

                        MatusText {
                            Layout.alignment: Qt.AlignHCenter
                            text: hourCell.isNow ? "Now" : hourCell.modelData.time
                            color: hourCell.isNow ? Theming.primaryContainerOn : Theming.surfaceVariantOn
                            size: Theming.fontSizeSmall
                            weight: hourCell.isNow ? MatusText.Weight.DemiBold : MatusText.Weight.Regular
                        }

                        MatusIcon {
                            Layout.alignment: Qt.AlignHCenter
                            text: hourCell.modelData.icon
                            fill: 1
                            color: hourCell.isNow ? Theming.primaryContainerOn : Theming.surfaceOn
                            font.pixelSize: Theming.iconSizeXXl
                        }

                        MatusText {
                            Layout.alignment: Qt.AlignHCenter
                            text: hourCell.modelData.temp
                            color: hourCell.isNow ? Theming.primaryContainerOn : Theming.surfaceOn
                            size: Theming.fontSizeSmall
                            weight: MatusText.Weight.DemiBold
                        }
                    }
                }
            }
        }
    }
}

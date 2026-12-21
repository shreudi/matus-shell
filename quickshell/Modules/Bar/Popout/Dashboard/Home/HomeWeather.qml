pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Bar.Popout.Dashboard.Components

Item {
    id: root

    property bool isOpen: false
    readonly property int cardMargin: Math.round(14 * Theming.paddingMultiplier)
    readonly property int heroIconSize: Math.round(76 * Theming.paddingMultiplier)

    // Warm loader stays alive between opens, so restart entrance each time
    function resetEntrance() {
        shapeAnim.reset()
        locTextAnim.reset()
        statusPillAnim.reset()
        tempAnim.reset()
        descAnim.reset()
        metricsAnim.reset()
    }

    function startEntrance() {
        shapeAnim.start()
        locTextAnim.start()
        statusPillAnim.start()
        tempAnim.start()
        descAnim.start()
        metricsAnim.start()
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

    // Content: top header row + hero body row
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.cardMargin

        // Top bar: Location chip (left) + Feels-like status capsule (right)
        RowLayout {
            Layout.fillWidth: true

            // Location pill
            MatusText {
                id: locText

                text: MatusWeatherService.location !== "" ? MatusWeatherService.location : "Local"
                color: Theming.primaryContainerOn
                size: Theming.fontSizeHuge
                weight: MatusText.Weight.DemiBold
                elide: Text.ElideRight

                transform: Translate {
                    id: locTranslate

                    x: -Math.round(24 * Theming.paddingMultiplier)
                }

                SlideAnim {
                    id: locTextAnim

                    target: locText
                    slide: locTranslate
                    offset: -Math.round(24 * Theming.paddingMultiplier)
                    delayBase: 60
                }
            }

            Item {
                Layout.fillWidth: true
            }

            // Feels-like status pill
            Rectangle {
                id: statusPill

                implicitWidth: statusRow.implicitWidth + Math.round(16 * Theming.paddingMultiplier)
                implicitHeight: Math.round(26 * Theming.paddingMultiplier)
                radius: Theming.radiusPill
                color: Theming.withAlpha(Theming.primaryContainerOn, 0.1)

                transform: Translate {
                    id: statusTranslate

                    x: Math.round(24 * Theming.paddingMultiplier)
                }

                SlideAnim {
                    id: statusPillAnim

                    target: statusPill
                    slide: statusTranslate
                    offset: Math.round(24 * Theming.paddingMultiplier)
                    delayBase: 100
                }

                RowLayout {
                    id: statusRow

                    anchors.centerIn: parent
                    spacing: Math.round(4 * Theming.fontMultiplier)

                    MatusIcon {
                        text: "thermostat"
                        color: Theming.primaryContainerOn
                        font.pixelSize: Theming.iconSizeSm
                        opacity: 0.8
                    }

                    MatusText {
                        text: "Feels " + (MatusWeatherService.feelsLike !== "" ? MatusWeatherService.feelsLike : MatusWeatherService.temperature)
                        color: Theming.primaryContainerOn
                        size: Theming.fontSizeSmallie
                        weight: MatusText.Weight.DemiBold
                    }
                }
            }
        }

        // Hero body row: Temperature & details on left, Expressive M3 Shape badge on right
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Math.round(12 * Theming.paddingMultiplier)

            // Left column: Hero temperature + condition subtitle + metric capsules
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(2 * Theming.paddingMultiplier)

                // Temperature digits
                MatusText {
                    id: titleText

                    text: MatusWeatherService.loading ? "--" : MatusWeatherService.temperature
                    color: Theming.primaryContainerOn
                    size: Math.round(44 * Theming.fontMultiplier)
                    // wght 900 — maximum bold expressive glyph
                    axes: ({
                            "wght": 900,
                            "wdth": 100
                        })
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    opacity: 0.0
                    scale: 0.9

                    PopAnim {
                        id: tempAnim

                        target: titleText
                        delayBase: 140
                    }
                }

                // Condition description
                MatusText {
                    id: subtitleText

                    text: MatusWeatherService.description
                    color: Theming.primaryContainerOn
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.DemiBold
                    opacity: 0.0
                    elide: Text.ElideRight
                    Layout.fillWidth: true

                    FadeAnim {
                        id: descAnim

                        target: subtitleText
                        delayBase: 180
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                // Ambient metric capsules row (wind & humidity)
                RowLayout {
                    id: metricsRow

                    spacing: Math.round(8 * Theming.paddingMultiplier)
                    opacity: 0.0

                    FadeAnim {
                        id: metricsAnim

                        target: metricsRow
                        delayBase: 220
                    }

                    // Wind capsule
                    RowLayout {
                        spacing: Math.round(3 * Theming.fontMultiplier)

                        MatusIcon {
                            text: "air"
                            color: Theming.primaryContainerOn
                            opacity: 0.7
                            font.pixelSize: Math.round(13 * Theming.fontMultiplier)
                        }

                        MatusText {
                            text: MatusWeatherService.windSpeed !== "" ? MatusWeatherService.windSpeed : "--"
                            color: Theming.primaryContainerOn
                            opacity: 0.75
                            size: Theming.fontSizeSmallie
                        }
                    }

                    // Divider dot
                    Rectangle {
                        implicitWidth: Math.round(3 * Theming.paddingMultiplier)
                        implicitHeight: width
                        radius: width / 2
                        color: Theming.primaryContainerOn
                        opacity: 0.4
                    }

                    // Humidity capsule
                    RowLayout {
                        spacing: Math.round(3 * Theming.fontMultiplier)

                        MatusIcon {
                            text: "humidity_mid"
                            color: Theming.primaryContainerOn
                            opacity: 0.7
                            font.pixelSize: Math.round(13 * Theming.fontMultiplier)
                        }

                        MatusText {
                            text: MatusWeatherService.humidity !== "" ? MatusWeatherService.humidity : "--"
                            color: Theming.primaryContainerOn
                            opacity: 0.75
                            size: Theming.fontSizeSmallie
                        }
                    }
                }
            }

            // Right column: Material 3 Expressive morphing shape condition badge
            Item {
                id: iconSlot

                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                implicitWidth: root.heroIconSize
                implicitHeight: root.heroIconSize

                MaterialShape {
                    id: heroShape

                    anchors.centerIn: parent
                    implicitSize: root.heroIconSize
                    shape: WeatherShapes.heroPreset()
                    color: Theming.primary
                    scale: 0.8
                    rotation: -15

                    ShapeSettleAnim {
                        id: shapeAnim

                        target: heroShape
                    }
                }

                MatusIcon {
                    anchors.centerIn: parent
                    text: MatusWeatherService.iconName
                    fill: 1
                    color: Theming.primaryOn
                    font.pixelSize: Math.round(root.heroIconSize * 0.46)
                }
            }
        }
    }
}

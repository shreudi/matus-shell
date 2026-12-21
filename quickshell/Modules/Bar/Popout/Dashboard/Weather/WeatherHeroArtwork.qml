pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.Core
import qs.Services

Item {
    id: root

    property bool isOpen: false
    property real primaryWidth: 0
    readonly property bool isNight: !MatusWeatherService.isDay

    layer.enabled: root.visible
    layer.smooth: true
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: heroMask
        maskSpreadAtMin: 1.0
        maskThresholdMin: 0.5
    }

    Item {
        id: heroMask

        anchors.fill: parent
        visible: false
        layer.enabled: root.visible
        layer.smooth: true

        RowLayout {
            anchors.fill: parent
            spacing: Theming.spacingMd

            Rectangle {
                visible: root.primaryWidth > 0
                Layout.fillHeight: true
                implicitWidth: root.primaryWidth
                radius: Theming.radiusLg
                color: "black"
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theming.radiusLg
                color: "black"
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
    }

    // Night stars
    Item {
        id: starsLayer

        anchors.fill: parent
        visible: root.isNight && (MatusWeatherService.weatherEffect === "clear" || MatusWeatherService.weatherEffect === "clouds" || MatusWeatherService.weatherEffect === "fog")
        opacity: MatusWeatherService.weatherEffect === "clear" ? 1.0 : 0.45

        Repeater {
            model: 28

            delegate: Rectangle {
                id: star

                required property int index

                property real fracX: ((index * 97 + 13) % 100) / 100.0
                property real fracY: ((index * 61 + 7) % 80) / 100.0
                property real starSize: Math.max(1.5, (1.5 + ((index * 3) % 4) * 0.5) * Theming.paddingMultiplier)

                x: fracX * starsLayer.width
                y: fracY * starsLayer.height
                width: starSize
                height: starSize
                radius: starSize / 2
                color: Theming.primaryContainerOn
                opacity: 0.2 + ((index * 19) % 50) / 100.0

                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    running: root.isOpen && starsLayer.visible

                    NumberAnimation {
                        to: 0.08
                        duration: MatusMotion.scaledMs(1200) + (star.index * 230) % MatusMotion.scaledMs(1800)
                        easing.type: Easing.InOutSine
                    }

                    NumberAnimation {
                        to: 0.8
                        duration: MatusMotion.scaledMs(1000) + (star.index * 310) % MatusMotion.scaledMs(1600)
                        easing.type: Easing.InOutSine
                    }
                }
            }
        }
    }

    // Drifting clouds
    Item {
        id: cloudsLayer

        anchors.fill: parent
        visible: ["clouds", "rain", "snow", "thunderstorm", "fog"].includes(MatusWeatherService.weatherEffect)

        Repeater {
            model: 3

            delegate: Rectangle {
                id: bgCloud

                required property int index

                readonly property real cloudWidth: parent.width * 0.55
                readonly property real cloudHeight: Math.round(44 * Theming.paddingMultiplier)
                readonly property bool fromRight: index % 2 !== 0

                y: Math.round((4 + index * 22) * Theming.paddingMultiplier)
                width: cloudWidth
                height: cloudHeight
                radius: height / 2
                color: Theming.withAlpha(Theming.primaryContainerOn, 0.05)

                NumberAnimation on x {
                    from: bgCloud.fromRight ? parent.width + 50 * Theming.paddingMultiplier : -bgCloud.cloudWidth - 50 * Theming.paddingMultiplier
                    to: bgCloud.fromRight ? -bgCloud.cloudWidth - 50 * Theming.paddingMultiplier : parent.width + 50 * Theming.paddingMultiplier
                    duration: MatusMotion.scaledMs(36000) + bgCloud.index * MatusMotion.scaledMs(8000)
                    loops: Animation.Infinite
                    running: root.isOpen && cloudsLayer.visible
                }
            }
        }

        Repeater {
            model: 3

            delegate: Rectangle {
                id: fgCloud

                required property int index

                readonly property real cloudWidth: parent.width * 0.38
                readonly property real cloudHeight: Math.round(30 * Theming.paddingMultiplier)
                readonly property bool fromRight: index % 2 === 0

                y: Math.round((28 + index * 18) * Theming.paddingMultiplier)
                width: cloudWidth
                height: cloudHeight
                radius: height / 2
                color: Theming.withAlpha(Theming.primaryContainerOn, 0.08)

                NumberAnimation on x {
                    from: fgCloud.fromRight ? parent.width + 40 * Theming.paddingMultiplier : -fgCloud.cloudWidth - 40 * Theming.paddingMultiplier
                    to: fgCloud.fromRight ? -fgCloud.cloudWidth - 40 * Theming.paddingMultiplier : parent.width + 40 * Theming.paddingMultiplier
                    duration: MatusMotion.scaledMs(24000) + fgCloud.index * MatusMotion.scaledMs(5000)
                    loops: Animation.Infinite
                    running: root.isOpen && cloudsLayer.visible
                }
            }
        }
    }

    // Rain drops
    Item {
        id: rainLayer

        anchors.fill: parent
        visible: MatusWeatherService.weatherEffect === "rain" || MatusWeatherService.weatherEffect === "thunderstorm"

        Repeater {
            model: 32

            delegate: Rectangle {
                id: rainDrop

                required property int index

                property real fracX: ((index * 41 + 19) % 100) / 100.0
                property real fallSpeed: MatusMotion.scaledMs(460) + (index * 37) % MatusMotion.scaledMs(220)
                property int delay: (index * 67) % MatusMotion.scaledMs(900)

                x: fracX * rainLayer.width
                y: -Math.round(20 * Theming.paddingMultiplier)
                width: Math.max(1, Math.round(1.5 * Theming.paddingMultiplier))
                height: Math.round(14 * Theming.paddingMultiplier)
                radius: width / 2
                color: Theming.withAlpha(Theming.primaryContainerOn, 0.3)
                opacity: 0.8

                SequentialAnimation {
                    loops: Animation.Infinite
                    running: root.isOpen && rainLayer.visible

                    PauseAnimation {
                        duration: rainDrop.delay
                    }

                    NumberAnimation {
                        target: rainDrop
                        property: "y"
                        from: -Math.round(20 * Theming.paddingMultiplier)
                        to: rainLayer.height + Math.round(20 * Theming.paddingMultiplier)
                        duration: rainDrop.fallSpeed
                        easing.type: Easing.Linear
                    }

                    ScriptAction {
                        script: {
                            rainDrop.fracX = Math.random()
                        }
                    }
                }
            }
        }
    }

    // Snowflakes
    Item {
        id: snowLayer

        anchors.fill: parent
        visible: MatusWeatherService.weatherEffect === "snow"

        Repeater {
            model: 24

            delegate: Rectangle {
                id: snowflake

                required property int index

                property real fracX: ((index * 59 + 11) % 100) / 100.0
                property real fallSpeed: MatusMotion.scaledMs(4500) + (index * 190) % MatusMotion.scaledMs(2200)
                property real flakeSize: Math.max(2, (2.5 + (index % 3) * 1.2) * Theming.paddingMultiplier)

                x: fracX * snowLayer.width
                y: -Math.round(10 * Theming.paddingMultiplier)
                width: flakeSize
                height: flakeSize
                radius: flakeSize / 2
                color: Theming.primaryContainerOn
                opacity: 0.4 + (index % 4) * 0.1

                transform: Translate {
                    id: snowSway
                }

                NumberAnimation on y {
                    from: -Math.round(15 * Theming.paddingMultiplier)
                    to: snowLayer.height + Math.round(15 * Theming.paddingMultiplier)
                    duration: snowflake.fallSpeed
                    loops: Animation.Infinite
                    running: root.isOpen && snowLayer.visible
                }

                SequentialAnimation {
                    loops: Animation.Infinite
                    running: root.isOpen && snowLayer.visible

                    NumberAnimation {
                        target: snowSway
                        property: "x"
                        to: Math.round(14 * Theming.paddingMultiplier)
                        duration: snowflake.fallSpeed / 2
                        easing.type: Easing.InOutSine
                    }

                    NumberAnimation {
                        target: snowSway
                        property: "x"
                        to: -Math.round(14 * Theming.paddingMultiplier)
                        duration: snowflake.fallSpeed / 2
                        easing.type: Easing.InOutSine
                    }
                }
            }
        }
    }

    // Lightning flash
    Rectangle {
        id: lightningFlash

        anchors.fill: parent
        color: Theming.primaryContainerOn
        opacity: 0.0
        visible: MatusWeatherService.weatherEffect === "thunderstorm"

        SequentialAnimation {
            loops: Animation.Infinite
            running: root.isOpen && lightningFlash.visible

            PauseAnimation {
                duration: MatusMotion.scaledMs(4500)
            }

            NumberAnimation {
                target: lightningFlash
                property: "opacity"
                to: 0.18
                duration: MatusMotion.scaledMs(50)
            }

            NumberAnimation {
                target: lightningFlash
                property: "opacity"
                to: 0.0
                duration: MatusMotion.scaledMs(70)
            }

            NumberAnimation {
                target: lightningFlash
                property: "opacity"
                to: 0.28
                duration: MatusMotion.scaledMs(60)
            }

            NumberAnimation {
                target: lightningFlash
                property: "opacity"
                to: 0.0
                duration: MatusMotion.scaledMs(250)
            }

            PauseAnimation {
                duration: MatusMotion.scaledMs(3000)
            }
        }
    }
}

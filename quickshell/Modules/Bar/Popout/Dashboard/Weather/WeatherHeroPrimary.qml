pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Bar.Popout.Dashboard.Components

RowLayout {
    id: root

    property bool isOpen: false
    // Time-of-day greeting (mirrors AtAGlance timePeriod)
    readonly property string greeting: {
        const h = clock.hours
        if (h >= 5 && h < 12)
            return "Good morning"
        if (h >= 12 && h < 17)
            return "Good afternoon"
        if (h >= 17 && h < 21)
            return "Good evening"
        if (h >= 21)
            return "Good night"
        return "Late night"
    }

    readonly property int heroIconSize: Math.round(92 * Theming.paddingMultiplier)

    // Warm loader stays alive between opens, so restart entrance each time
    function resetEntrance() {
        greetAnim.reset()
        tempAnim.reset()
        locAnim.reset()
        shapeAnim.reset()
        heroIconAnim.reset()
    }

    function startEntrance() {
        greetAnim.start()
        tempAnim.start()
        locAnim.start()
        shapeAnim.start()
        heroIconAnim.start()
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

    spacing: Math.round(16 * Theming.spacingMultiplier)

    SystemClock {
        id: clock

        precision: SystemClock.Hours
    }

    // Left column: greeting, temperature, location, and shape badge
    ColumnLayout {
        Layout.fillHeight: true
        spacing: Theming.spacingXs

        // Greeting kicker
        MatusText {
            id: greetingText

            text: root.greeting
            color: Theming.withAlpha(Theming.primaryContainerOn, 0.65)
            size: Theming.fontSizeHugeass
            weight: MatusText.Weight.DemiBold
            opacity: 0.0

            transform: Translate {
                id: greetTranslate

                x: -Math.round(16 * Theming.paddingMultiplier)
            }

            SlideAnim {
                id: greetAnim

                target: greetingText
                slide: greetTranslate
                offset: -Math.round(16 * Theming.paddingMultiplier)
                delayBase: 60
            }
        }

        // Temperature — hero display
        MatusText {
            id: tempText

            text: MatusWeatherService.loading ? "--" : MatusWeatherService.temperature
            color: Theming.primaryContainerOn
            size: Math.round(44 * Theming.fontMultiplier)
            axes: ({
                    "wght": 900,
                    "wdth": 100
                })
            opacity: 0.0
            scale: 0.9

            PopAnim {
                id: tempAnim

                target: tempText
                delayBase: 100
            }
        }

        // Location
        MatusText {
            id: locText

            text: MatusWeatherService.location !== "" ? MatusWeatherService.location : "Local"
            color: Theming.primaryContainerOn
            size: Theming.fontSizeHugeass
            weight: MatusText.Weight.DemiBold
            elide: Text.ElideRight
            Layout.fillWidth: true
            opacity: 0.0

            transform: Translate {
                id: locTranslate

                x: -Math.round(16 * Theming.paddingMultiplier)
            }

            SlideAnim {
                id: locAnim

                target: locText
                slide: locTranslate
                offset: -Math.round(16 * Theming.paddingMultiplier)
                delayBase: 140
            }
        }

        // Prominent M3 expressive condition shape with weather icon
        Item {
            id: iconSlot

            Layout.alignment: Qt.AlignLeft
            implicitWidth: root.heroIconSize
            implicitHeight: root.heroIconSize

            MaterialShape {
                id: heroShape

                anchors.centerIn: parent
                implicitSize: root.heroIconSize
                shape: WeatherShapes.heroPreset()
                color: Theming.primary
                scale: 0.85
                rotation: -12

                ShapeSettleAnim {
                    id: shapeAnim

                    target: heroShape
                }
            }

            MatusIcon {
                id: heroIcon

                anchors.centerIn: parent
                text: MatusWeatherService.iconName || "cloud"
                fill: 1
                color: Theming.primaryOn
                font.pixelSize: Math.round(root.heroIconSize * 0.48)
                opacity: 0.0
                scale: 0.85

                PopAnim {
                    id: heroIconAnim

                    target: heroIcon
                    delayBase: 140
                }
            }
        }
    }

    // Sunrise / Sunset column
    WeatherHeroSun {
        Layout.fillHeight: true
        isOpen: root.isOpen
    }
}

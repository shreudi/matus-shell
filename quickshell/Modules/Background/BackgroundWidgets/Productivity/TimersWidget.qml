pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Productivity timers widget: pomodoro, stopwatch, and countdown (Material/Glass/Blur)
BackgroundWidgetRoot {
    id: root

    property string style: MatusConfig.backgroundWidgets.timers.style || "material"
    property bool vertical: MatusConfig.backgroundWidgets.timers.vertical || false

    readonly property bool isMaterial: root.style === "material"
    readonly property bool isBlur: root.style === "blur"
    readonly property bool isGlass: root.style === "glass"

    // High-precision stopwatch/timer tick only while visible, unlocked, and screen-on
    readonly property bool _refsActive: root.visible && !MatusLockService.locked && !MatusIdleService.screenIsOff

    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height

    readonly property string wallpaperSource: MatusWallpaperService.stillImageUrl

    readonly property real cardSpacing: root.cellSpacing

    readonly property real cardWidth: root.cellWidth

    readonly property real cardHeight: root.cellHeight

    readonly property real cornerRadius: 26

    // Content ink & secondary strength
    readonly property color onSurface: root.isMaterial ? Theming.primaryContainerOn : Theming.surfaceOn

    readonly property real dimOpacity: 0.65

    readonly property real subtitleDimOpacity: root.isMaterial ? 0.6 : 1.0

    readonly property bool tintSubtitlesWithAccent: !root.isMaterial

    // Per-card ink
    readonly property color pomoContentOn: root.isMaterial ? Theming.tertiaryContainerOn : Theming.surfaceOn

    readonly property color stopwContentOn: root.isMaterial ? Theming.secondaryContainerOn : Theming.surfaceOn

    readonly property color timerContentOn: root.isMaterial ? Theming.primaryContainerOn : Theming.surfaceOn

    readonly property color timerSubtitleColor: root.isMaterial ? root.timerContentOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)

    // Hairline card chrome — glass only (material and blur have zero borders)
    readonly property real cardBorderWidth: root.isGlass ? 1 : 0

    readonly property color cardBorderColor: Theming.withAlpha(Theming.primary, 0.18)

    // Shared chip tokens
    readonly property color chipFill: root.isMaterial ? Theming.withAlpha(Theming.primaryContainerOn, 0.15) : (root.isBlur ? Theming.withAlpha("#ffffff", 0.16) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.60))

    readonly property color chipOn: root.isMaterial ? Theming.primaryContainerOn : Theming.surfaceOn

    readonly property real targetWidth: root.vertical ? root.cardWidth : (root.cardWidth * 3 + root.cardSpacing * 2)

    readonly property real targetHeight: root.vertical ? (root.cardHeight * 3 + root.cardSpacing * 2) : root.cardHeight

    property real widgetWidth: targetWidth

    property real widgetHeight: targetHeight

    widgetScale: MatusConfig.backgroundWidgets.timers.scale ?? 1.0

    implicitWidth: widgetWidth
    implicitHeight: widgetHeight
    width: implicitWidth
    height: implicitHeight
    state: root.vertical ? "vertical" : "horizontal"

    states: [
        State {
            name: "horizontal"

            PropertyChanges {
                target: root
                widgetWidth: root.cardWidth * 3 + root.cardSpacing * 2
                widgetHeight: root.cardHeight
            }
        },
        State {
            name: "vertical"

            PropertyChanges {
                target: root
                widgetWidth: root.cardWidth
                widgetHeight: root.cardHeight * 3 + root.cardSpacing * 2
            }
        }
    ]

    // Retain high-precision rendering in stopwatch and countdown services only while visible and unlocked
    MatusServiceRef {
        active: root._refsActive
        service: MatusStopwatchService
    }

    MatusServiceRef {
        active: root._refsActive
        service: MatusTimerService
    }

    Behavior on widgetWidth {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    Behavior on widgetHeight {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    // Shared content loader
    Loader {
        id: contentLoader

        anchors.fill: parent
        sourceComponent: gridContent
    }

    Component {
        id: gridContent

        Grid {
            id: cardGrid

            anchors.fill: parent
            columns: root.vertical ? 1 : 3
            rows: root.vertical ? 3 : 1
            spacing: root.cardSpacing
            state: root.vertical ? "vertical" : "horizontal"

            states: [
                State {
                    name: "horizontal"

                    PropertyChanges {
                        target: cardGrid
                        columns: 3
                        rows: 1
                    }
                },
                State {
                    name: "vertical"

                    PropertyChanges {
                        target: cardGrid
                        columns: 1
                        rows: 3
                    }
                }
            ]

            // Pomodoro Card
            TimerCardFrame {
                cardIndex: 0
                cardColor: Theming.tertiaryContainer

                PomodoroCardContent {}
            }

            // Stopwatch Card
            TimerCardFrame {
                cardIndex: 1
                cardColor: Theming.secondaryContainer

                StopwatchCardContent {}
            }

            // Countdown Timer Card
            TimerCardFrame {
                cardIndex: 2
                cardColor: Theming.primaryContainer

                CountdownCardContent {}
            }
        }
    }

    // Multi-style Timer Card Frame: handles Glass, Material, and Blur backgrounds
    component TimerCardFrame: Item {
        id: frame

        default property alias content: frameContent.data
        property color cardColor: Theming.surfaceContainer
        property int cardIndex: 0

        readonly property real cardX: root.vertical ? 0 : (frame.cardIndex * (root.cardWidth + root.cardSpacing))
        readonly property real cardY: root.vertical ? (frame.cardIndex * (root.cardHeight + root.cardSpacing)) : 0

        implicitWidth: root.cardWidth
        implicitHeight: root.cardHeight
        width: implicitWidth
        height: implicitHeight

        Component {
            id: materialBackdrop

            Rectangle {
                anchors.fill: parent
                radius: root.cornerRadius
                color: frame.cardColor
            }
        }

        Component {
            id: blurBackdrop

            Item {
                anchors.fill: parent

                MatusDitherBlur {
                    anchors.fill: parent
                    cornerRadius: root.cornerRadius
                    canvasX: root.visualCanvasX + frame.cardX * root.effectiveScale
                    canvasY: root.visualCanvasY + frame.cardY * root.effectiveScale
                    screenWidth: root.screenWidth
                    screenHeight: root.screenHeight
                    visualScale: root.effectiveScale
                }

                Rectangle {
                    anchors.fill: parent
                    radius: root.cornerRadius
                    color: Theming.withAlpha("#ffffff", 0.12)
                }
            }
        }

        Component {
            id: glassBackdrop

            ClippingRectangle {
                anchors.fill: parent
                radius: root.cornerRadius
                color: Theming.surfaceContainer

                Image {
                    id: bgSource

                    anchors.fill: parent
                    source: root.wallpaperSource
                    sourceSize: Qt.size(480, 240)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    visible: false
                }

                MultiEffect {
                    anchors.fill: parent
                    source: bgSource
                    blurEnabled: true
                    blur: 1.0
                    saturation: 0.25
                    brightness: -0.20
                    visible: root.wallpaperSource !== ""
                    opacity: 0.65
                }

                Rectangle {
                    anchors.fill: parent
                    color: Theming.withAlpha(Theming.surfaceContainer, root.wallpaperSource !== "" ? 0.70 : 0.95)
                    radius: root.cornerRadius
                }

                Rectangle {
                    anchors.fill: parent
                    radius: root.cornerRadius
                    border.width: root.cardBorderWidth
                    border.color: Theming.withAlpha(Theming.primary, 0.18)
                    gradient: Gradient {
                        orientation: Gradient.Vertical

                        GradientStop {
                            position: 0.0
                            color: Theming.withAlpha("#ffffff", 0.14)
                        }

                        GradientStop {
                            position: 0.4
                            color: Theming.withAlpha("#ffffff", 0.02)
                        }

                        GradientStop {
                            position: 1.0
                            color: Theming.withAlpha("#000000", 0.35)
                        }
                    }
                }
            }
        }

        Loader {
            anchors.fill: parent
            sourceComponent: root.isMaterial ? materialBackdrop : (root.isBlur ? blurBackdrop : glassBackdrop)
        }

        // Frame content host
        Item {
            id: frameContent

            anchors.fill: parent
        }
    }

    // 1. Pomodoro Card Content
    component PomodoroCardContent: Item {
        id: pomoCard

        readonly property bool isBreak: MatusPomodoroService.mode === 1
        readonly property color contentOnColor: root.pomoContentOn

        property color accentColor: MatusPomodoroService.finished ? Theming.primary : (pomoCard.isBreak ? Theming.secondary : Theming.tertiary)
        property color accentOnColor: MatusPomodoroService.finished ? Theming.primaryOn : (pomoCard.isBreak ? Theming.secondaryOn : Theming.tertiaryOn)
        property color accentBgColor: (MatusPomodoroService.active || MatusPomodoroService.finished) ? pomoCard.accentColor : Theming.withAlpha(pomoCard.accentColor, 0.22)
        property string actionIcon: MatusPomodoroService.finished ? "arrow_forward" : (pomoCard.isBreak ? "coffee" : "visibility")

        implicitWidth: root.cardWidth
        implicitHeight: root.cardHeight
        anchors.fill: parent
        state: MatusPomodoroService.finished ? "finished" : (MatusPomodoroService.active ? "active" : "idle")

        states: [
            State {
                name: "idle"

                PropertyChanges {
                    target: pomoCard
                    accentColor: pomoCard.isBreak ? Theming.secondary : Theming.tertiary
                    accentOnColor: pomoCard.isBreak ? Theming.secondaryOn : Theming.tertiaryOn
                    accentBgColor: Theming.withAlpha(pomoCard.accentColor, 0.22)
                    actionIcon: pomoCard.isBreak ? "coffee" : "visibility"
                }
            },
            State {
                name: "active"

                PropertyChanges {
                    target: pomoCard
                    accentColor: pomoCard.isBreak ? Theming.secondary : Theming.tertiary
                    accentOnColor: pomoCard.isBreak ? Theming.secondaryOn : Theming.tertiaryOn
                    accentBgColor: pomoCard.accentColor
                    actionIcon: pomoCard.isBreak ? "coffee" : "visibility"
                }
            },
            State {
                name: "finished"

                PropertyChanges {
                    target: pomoCard
                    accentColor: Theming.primary
                    accentOnColor: Theming.primaryOn
                    accentBgColor: Theming.primary
                    actionIcon: "arrow_forward"
                }
            }
        ]

        // Top-Right Expressive Shape Action Button
        MatusIconButton {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 12
            anchors.rightMargin: 12
            buttonSize: 44
            iconSize: 22
            iconName: pomoCard.actionIcon
            restShape: MaterialShape.Shape.Flower
            morphShape: MaterialShape.Shape.Cookie9Sided
            active: MatusPomodoroService.active || MatusPomodoroService.finished
            leapOnActiveHover: true
            bgColor: pomoCard.accentBgColor
            hoverColor: pomoCard.accentColor
            iconColor: (MatusPomodoroService.active || MatusPomodoroService.finished) ? pomoCard.accentOnColor : pomoCard.accentColor
            hoverIconColor: pomoCard.accentOnColor
            rippleColor: pomoCard.accentColor
            onClicked: {
                if (MatusPomodoroService.finished)
                    MatusPomodoroService.advanceAndStart()
                else if (MatusPomodoroService.active)
                    MatusPomodoroService.pause()
                else
                    MatusPomodoroService.start()
            }
        }

        // Bottom-Left Info & Controls
        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.bottomMargin: 14
            spacing: 2

            MatusText {
                text: MatusPomodoroService.finished ? "00:00" : MatusPomodoroService.timeString
                size: 22
                weight: MatusText.Weight.DemiBold
                color: MatusPomodoroService.finished ? Theming.primary : pomoCard.contentOnColor
                features: ({
                        "tnum": 1
                    })
            }

            // Mode Label (Clickable to switch mode)
            Item {
                implicitWidth: pomoModeRow.implicitWidth
                implicitHeight: 18

                RowLayout {
                    id: pomoModeRow

                    anchors.fill: parent
                    spacing: 4

                    MatusSwapText {
                        text: MatusPomodoroService.finished ? (MatusPomodoroService.mode === 0 ? "Focus done!" : "Break done!") : MatusPomodoroService.modeName
                        size: Theming.fontSizeSmall
                        weight: MatusText.Weight.Medium
                        color: MatusPomodoroService.finished ? Theming.primary : (root.tintSubtitlesWithAccent ? pomoCard.accentColor : root.pomoContentOn)
                        opacity: root.subtitleDimOpacity
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (MatusPomodoroService.finished)
                            MatusPomodoroService.advanceAndStart()
                        else
                            MatusPomodoroService.skip()
                    }
                }
            }
        }

        // Integrated Card Progress Fill (Liquid rounded dome drains vertically from top to bottom)
        ClippingRectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: "transparent"
            visible: MatusPomodoroService.active || MatusPomodoroService.finished
            z: 0

            // Rounded liquid body with continuous curved highlight gradient
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: MatusPomodoroService.finished ? parent.height : Math.max(0, Math.min(parent.height, Math.round(parent.height * (1.0 - MatusPomodoroService.progress))))
                radius: root.cornerRadius
                gradient: Gradient {
                    orientation: Gradient.Vertical

                    GradientStop {
                        position: 0.0
                        color: Theming.withAlpha(pomoCard.accentColor, 0.22)
                    }

                    GradientStop {
                        position: 0.35
                        color: Theming.withAlpha(pomoCard.accentColor, 0.16)
                    }

                    GradientStop {
                        position: 1.0
                        color: Theming.withAlpha(pomoCard.accentColor, 0.08)
                    }
                }

                Behavior on height {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }
            }
        }
    }

    // 2. Stopwatch Card Content
    component StopwatchCardContent: Item {
        id: stopwCard

        readonly property string elapsedFull: MatusStopwatchService.timeString
        readonly property var timeParts: {
            const str = stopwCard.elapsedFull
            const dotIdx = str.lastIndexOf(".")
            if (dotIdx !== -1) {
                return {
                    "main": str.substring(0, dotIdx),
                    "cs": str.substring(dotIdx)
                }
            }
            return {
                "main": str,
                "cs": ""
            }
        }
        readonly property color contentOnColor: root.stopwContentOn
        readonly property color accentColor: Theming.secondary
        readonly property color accentOnColor: Theming.secondaryOn

        property color accentBgColor: MatusStopwatchService.active ? stopwCard.accentColor : Theming.withAlpha(stopwCard.accentColor, 0.22)

        implicitWidth: root.cardWidth
        implicitHeight: root.cardHeight
        anchors.fill: parent
        state: MatusStopwatchService.active ? "running" : (MatusStopwatchService.elapsedMs > 0 ? "paused" : "idle")

        states: [
            State {
                name: "idle"

                PropertyChanges {
                    target: stopwCard
                    accentBgColor: Theming.withAlpha(stopwCard.accentColor, 0.22)
                }
            },
            State {
                name: "running"

                PropertyChanges {
                    target: stopwCard
                    accentBgColor: stopwCard.accentColor
                }
            },
            State {
                name: "paused"

                PropertyChanges {
                    target: stopwCard
                    accentBgColor: Theming.withAlpha(stopwCard.accentColor, 0.22)
                }
            }
        ]

        // Top-Right Expressive Shape Action Button
        MatusIconButton {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 12
            anchors.rightMargin: 12
            buttonSize: 44
            iconSize: 22
            iconName: "timer"
            restShape: MaterialShape.Shape.Sunny
            morphShape: MaterialShape.Shape.Cookie9Sided
            active: MatusStopwatchService.active
            leapOnActiveHover: true
            bgColor: stopwCard.accentBgColor
            hoverColor: stopwCard.accentColor
            iconColor: MatusStopwatchService.active ? stopwCard.accentOnColor : stopwCard.accentColor
            hoverIconColor: stopwCard.accentOnColor
            rippleColor: stopwCard.accentColor
            onClicked: {
                if (MatusStopwatchService.active)
                    MatusStopwatchService.pause()
                else
                    MatusStopwatchService.start()
            }
        }

        // Bottom-Left Info & Controls
        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.bottomMargin: 14
            spacing: 2

            RowLayout {
                spacing: 0

                MatusText {
                    text: stopwCard.timeParts.main
                    size: 20
                    weight: MatusText.Weight.DemiBold
                    color: stopwCard.contentOnColor
                    features: ({
                            "tnum": 1
                        })
                }

                MatusText {
                    text: stopwCard.timeParts.cs
                    size: 14
                    weight: MatusText.Weight.Medium
                    color: Theming.withAlpha(stopwCard.contentOnColor, 0.70)
                    features: ({
                            "tnum": 1
                        })
                }
            }

            RowLayout {
                spacing: 6

                MatusText {
                    text: "Stopwatch"
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    color: root.stopwContentOn
                    opacity: root.subtitleDimOpacity
                }

                // Reset Chip (visible when paused with elapsed time)
                Rectangle {
                    visible: MatusStopwatchService.elapsedMs > 0 && !MatusStopwatchService.active
                    implicitHeight: 18
                    implicitWidth: 18
                    radius: height / 2
                    color: root.chipFill
                    border.width: root.cardBorderWidth
                    border.color: root.cardBorderColor

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "replay"
                        font.pixelSize: 11
                        color: root.chipOn
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MatusStopwatchService.reset()
                    }
                }
            }
        }
    }

    // 3. Countdown Timer Card Content
    component CountdownCardContent: Item {
        id: timerCard

        readonly property bool isOverflow: MatusTimerService.overflowing
        readonly property color contentOnColor: root.timerContentOn

        property color accentColor: timerCard.isOverflow ? Theming.error : Theming.primary
        property color accentOnColor: timerCard.isOverflow ? Theming.errorOn : Theming.primaryOn
        property color accentBgColor: MatusTimerService.active ? timerCard.accentColor : Theming.withAlpha(timerCard.accentColor, 0.22)
        property string actionIcon: timerCard.isOverflow ? "replay" : "hourglass_top"

        implicitWidth: root.cardWidth
        implicitHeight: root.cardHeight
        anchors.fill: parent
        state: timerCard.isOverflow ? "overflow" : (MatusTimerService.active ? "active" : "idle")

        states: [
            State {
                name: "idle"

                PropertyChanges {
                    target: timerCard
                    accentColor: Theming.primary
                    accentOnColor: Theming.primaryOn
                    accentBgColor: Theming.withAlpha(Theming.primary, 0.22)
                    actionIcon: "hourglass_top"
                }
            },
            State {
                name: "active"

                PropertyChanges {
                    target: timerCard
                    accentColor: Theming.primary
                    accentOnColor: Theming.primaryOn
                    accentBgColor: Theming.primary
                    actionIcon: "hourglass_top"
                }
            },
            State {
                name: "overflow"

                PropertyChanges {
                    target: timerCard
                    accentColor: Theming.error
                    accentOnColor: Theming.errorOn
                    accentBgColor: Theming.error
                    actionIcon: "replay"
                }
            }
        ]

        // Top-Right Expressive Shape Action Button
        MatusIconButton {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 12
            anchors.rightMargin: 12
            buttonSize: 44
            iconSize: 22
            iconName: timerCard.actionIcon
            restShape: MaterialShape.Shape.Bun
            morphShape: MaterialShape.Shape.Cookie9Sided
            active: MatusTimerService.active || timerCard.isOverflow
            leapOnActiveHover: true
            bgColor: timerCard.accentBgColor
            hoverColor: timerCard.isOverflow ? Theming.withAlpha(Theming.error, 0.85) : timerCard.accentColor
            iconColor: timerCard.isOverflow ? Theming.errorOn : (MatusTimerService.active ? timerCard.accentOnColor : timerCard.accentColor)
            hoverIconColor: timerCard.isOverflow ? Theming.errorOn : timerCard.accentOnColor
            rippleColor: timerCard.isOverflow ? Theming.errorOn : timerCard.accentColor
            onClicked: {
                if (timerCard.isOverflow) {
                    MatusTimerService.reset()
                } else if (MatusTimerService.active) {
                    MatusTimerService.pause()
                } else {
                    MatusTimerService.start()
                }
            }
        }

        // Bottom-Left Info & Controls
        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.bottomMargin: 14
            spacing: 2

            MatusText {
                text: MatusTimerService.timeString
                size: 22
                weight: MatusText.Weight.DemiBold
                color: timerCard.isOverflow ? Theming.error : timerCard.contentOnColor
                features: ({
                        "tnum": 1
                    })
            }

            MatusSwapText {
                text: timerCard.isOverflow ? "Expired!" : "Countdown"
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.Medium
                color: timerCard.isOverflow ? Theming.error : root.timerSubtitleColor
                opacity: timerCard.isOverflow ? 1.0 : root.subtitleDimOpacity
            }

            // Quick Add Chips (+1m, +5m, Reset)
            RowLayout {
                spacing: 4

                // +1m Chip
                QuickAddChip {
                    minutes: 1
                }

                // +5m Chip
                QuickAddChip {
                    minutes: 5
                }

                // Reset Chip (visible if time was modified or expired)
                Rectangle {
                    visible: MatusTimerService.remainingMs !== MatusTimerService.setSeconds * 1000 || timerCard.isOverflow
                    implicitHeight: 18
                    implicitWidth: 18
                    radius: height / 2
                    color: root.chipFill
                    border.width: root.cardBorderWidth
                    border.color: root.cardBorderColor

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "replay"
                        font.pixelSize: 10
                        color: root.chipOn
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MatusTimerService.reset()
                    }
                }
            }
        }

        // Integrated Card Progress Fill (Liquid rounded dome drains vertically from top to bottom)
        ClippingRectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: "transparent"
            visible: MatusTimerService.active || timerCard.isOverflow
            z: 0

            // Rounded liquid body with continuous curved highlight gradient
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: timerCard.isOverflow ? parent.height : Math.max(0, Math.min(parent.height, Math.round(parent.height * (1.0 - MatusTimerService.progress))))
                radius: root.cornerRadius
                gradient: Gradient {
                    orientation: Gradient.Vertical

                    GradientStop {
                        position: 0.0
                        color: timerCard.isOverflow ? Theming.withAlpha(Theming.error, 0.22) : Theming.withAlpha(timerCard.accentColor, 0.22)
                    }

                    GradientStop {
                        position: 0.35
                        color: timerCard.isOverflow ? Theming.withAlpha(Theming.error, 0.16) : Theming.withAlpha(timerCard.accentColor, 0.16)
                    }

                    GradientStop {
                        position: 1.0
                        color: timerCard.isOverflow ? Theming.withAlpha(Theming.error, 0.08) : Theming.withAlpha(timerCard.accentColor, 0.08)
                    }
                }

                Behavior on height {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }
            }
        }
    }

    // Quick Add Minute Chip Button
    component QuickAddChip: Rectangle {
        id: chip

        property int minutes: 1

        implicitHeight: 18
        implicitWidth: 32
        radius: height / 2
        color: root.chipFill
        border.width: root.cardBorderWidth
        border.color: root.cardBorderColor

        MatusText {
            anchors.centerIn: parent
            text: "+" + chip.minutes + "m"
            color: root.chipOn
            size: Theming.fontSizeSmallest
            weight: MatusText.Weight.DemiBold
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                for (let i = 0; i < chip.minutes; i++)
                    MatusTimerService.addMinute()
            }
        }
    }
}

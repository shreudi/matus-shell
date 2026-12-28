pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

// ClockTools bubble: clock/timer glyph + progress ring, auto-expands when timer/stopwatch/pomodoro is running.
IslandBubble {
    id: root

    readonly property bool isTimerActive: MatusTimerService.active
    readonly property bool isTimerOverrun: MatusTimerService.isNegative || MatusTimerService.overflowing
    readonly property bool isPomodoroActive: MatusPomodoroService.active
    readonly property bool isPomodoroFinished: MatusPomodoroService.finished
    readonly property bool isStopwatchActive: MatusStopwatchService.active
    readonly property bool isAlarmRinging: MatusAlarmService.ringing
    readonly property bool hasActiveTool: root.isAlarmRinging || root.isTimerOverrun || root.isPomodoroFinished || root.isTimerActive || root.isPomodoroActive || root.isStopwatchActive

    readonly property string activeKind: {
        if (root.isAlarmRinging)
            return "alarm"
        if (root.isTimerOverrun || root.isTimerActive)
            return "timer"
        if (root.isPomodoroFinished || root.isPomodoroActive)
            return "pomodoro"
        if (root.isStopwatchActive)
            return "stopwatch"
        return "idle"
    }

    readonly property string toolIcon: {
        switch (root.activeKind) {
        case "alarm":
            return "notifications_active"
        case "timer":
            return root.isTimerOverrun ? "timer_off" : "hourglass_top"
        case "pomodoro":
            return root.isPomodoroFinished ? "task_alt" : (MatusPomodoroService.mode === 0 ? "psychology" : "local_cafe")
        case "stopwatch":
            return "pace"
        default:
            return "schedule"
        }
    }

    readonly property color toolColor: {
        switch (root.activeKind) {
        case "alarm":
            return Theming.error
        case "timer":
            return root.isTimerOverrun ? Theming.error : Theming.secondary
        case "pomodoro":
            return MatusPomodoroService.mode === 0 ? Theming.primary : Theming.tertiary
        case "stopwatch":
            return Theming.primary
        default:
            return Theming.withAlpha(Theming.surfaceOn, Theming.opacityNearFull)
        }
    }

    readonly property color toolContainerColor: {
        switch (root.activeKind) {
        case "alarm":
            return Theming.errorContainer
        case "timer":
            return root.isTimerOverrun ? Theming.errorContainer : Theming.secondaryContainer
        case "pomodoro":
            return MatusPomodoroService.mode === 0 ? Theming.primaryContainer : Theming.tertiaryContainer
        case "stopwatch":
            return Theming.primaryContainer
        default:
            return Theming.secondaryContainer
        }
    }

    readonly property color toolContainerOnColor: {
        switch (root.activeKind) {
        case "alarm":
            return Theming.errorContainerOn
        case "timer":
            return root.isTimerOverrun ? Theming.errorContainerOn : Theming.secondaryContainerOn
        case "pomodoro":
            return MatusPomodoroService.mode === 0 ? Theming.primaryContainerOn : Theming.tertiaryContainerOn
        case "stopwatch":
            return Theming.primaryContainerOn
        default:
            return Theming.secondaryContainerOn
        }
    }

    readonly property int badgeShape: {
        switch (root.activeKind) {
        case "alarm":
            return MaterialShape.Shape.SoftBurst
        case "timer":
            return root.isTimerOverrun ? MaterialShape.Shape.SoftBurst : MaterialShape.Shape.Cookie6Sided
        case "pomodoro":
            return MaterialShape.Shape.Cookie9Sided
        case "stopwatch":
            return MaterialShape.Shape.Cookie6Sided
        default:
            return MaterialShape.Shape.Circle
        }
    }

    readonly property string timeText: {
        switch (root.activeKind) {
        case "alarm":
            return "Alarm"
        case "timer":
            return MatusTimerService.timeString
        case "pomodoro":
            return root.isPomodoroFinished ? "Done" : MatusPomodoroService.timeString
        case "stopwatch":
            return MatusTime.formatClock(Math.floor(MatusStopwatchService.elapsedMs / 1000))
        default:
            return ""
        }
    }

    readonly property real ringProgress: {
        if (root.activeKind === "timer")
            return MatusTimerService.progress
        if (root.activeKind === "pomodoro")
            return MatusPomodoroService.progress
        return 0
    }

    readonly property bool isViewOpen: root.island !== null && root.island.dashboardView === "clock"
    readonly property bool showRing: root.activeKind === "timer" || root.activeKind === "pomodoro"
    readonly property real btnSize: Math.max(18, Math.round(root.diameter * 0.6))
    readonly property real ringInset: Math.round(3 * Theming.paddingMultiplier)
    readonly property real outerBadgeSize: Math.max(20, root.diameter - Math.round(4 * Theming.paddingMultiplier))
    readonly property real innerBadgeSize: Math.max(14, root.outerBadgeSize - Math.round(5 * Theming.paddingMultiplier))
    readonly property color materialOuterColor: {
        if (root.activeKind === "alarm" || (root.activeKind === "timer" && root.isTimerOverrun))
            return Theming.error
        if (root.isViewOpen)
            return Theming.primaryContainer
        if (root.activeKind === "pomodoro" && MatusPomodoroService.mode !== 0)
            return Theming.tertiary
        return Theming.primary
    }
    readonly property color materialInnerColor: {
        if (root.activeKind === "alarm" || (root.activeKind === "timer" && root.isTimerOverrun))
            return Theming.errorContainer
        if (root.isViewOpen)
            return Theming.primaryContainerOn
        if (root.activeKind === "pomodoro" && MatusPomodoroService.mode !== 0)
            return Theming.tertiaryContainer
        return Theming.primaryContainer
    }
    readonly property color materialIconColor: {
        if (root.activeKind === "alarm" || (root.activeKind === "timer" && root.isTimerOverrun))
            return Theming.error
        if (root.isViewOpen)
            return Theming.primaryContainer
        if (root.activeKind === "pomodoro" && MatusPomodoroService.mode !== 0)
            return Theming.tertiary
        return Theming.primary
    }
    readonly property real expandedContentWidth: detailRow.implicitWidth + Math.round(12 * Theming.paddingMultiplier)

    function _togglePause(): void {
        if (root.activeKind === "timer") {
            if (MatusTimerService.active)
                MatusTimerService.pause()
            else
                MatusTimerService.start()
        } else if (root.activeKind === "pomodoro") {
            if (MatusPomodoroService.active)
                MatusPomodoroService.pause()
            else
                MatusPomodoroService.start()
        } else if (root.activeKind === "stopwatch") {
            if (MatusStopwatchService.active)
                MatusStopwatchService.pause()
            else
                MatusStopwatchService.start()
        }
    }

    function _stopActive(): void {
        if (root.activeKind === "alarm")
            MatusAlarmService.stop()
        else if (root.activeKind === "timer")
            MatusTimerService.stop()
        else if (root.activeKind === "pomodoro")
            MatusPomodoroService.stop()
        else if (root.activeKind === "stopwatch")
            MatusStopwatchService.reset()
    }

    bubbleId: "bubble-clocktools"
    autoExpanded: root.hasActiveTool
    expandedWidth: root.diameter + root.expandedContentWidth
    onClicked: {
        if (root.island)
            root.island.toggleWithView("clock")
    }

    Item {
        anchors.fill: parent
        clip: true
        z: 1

        transform: Matrix4x4 {
            matrix: root.deformMatrix
        }

        // Icon + circular progress ring pinned to the edge facing the island
        Item {
            width: root.diameter
            height: root.diameter
            x: root.isLeft ? (parent.width - width) : 0

            BubbleProgressRing {
                anchors.fill: parent
                anchors.margins: root.ringInset
                visible: !root.isMaterial && root.showRing
                progress: root.ringProgress
                ringColor: root.toolColor
                trackColor: Theming.withAlpha(root.toolColor, 0.22)
            }

            // Outer accent circle + inner scalloped container (M3 expressive badge)
            Rectangle {
                anchors.centerIn: parent
                width: root.outerBadgeSize
                height: width
                radius: width / 2
                visible: root.isMaterial
                color: root.materialOuterColor

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                MaterialShape {
                    anchors.centerIn: parent
                    width: Math.max(12, parent.width - Math.round(5 * Theming.paddingMultiplier))
                    height: width
                    shape: (root.activeKind === "alarm" || root.isTimerOverrun) ? MaterialShape.Shape.SoftBurst : (root.isViewOpen ? MaterialShape.Shape.Clover4Leaf : MaterialShape.Shape.Cookie9Sided)
                    color: root.materialInnerColor

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }

                    RotationAnimation on rotation {
                        running: root.visible && root.isMaterial && root.isViewOpen && root.activeKind !== "alarm" && !root.isTimerOverrun
                        from: 0
                        to: 360
                        duration: MatusMotion.durationExtraLong4 * 4
                        loops: Animation.Infinite
                    }
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: root.toolIcon
                fill: root.isMaterial ? 1 : 0
                font.pixelSize: root.isMaterial ? Theming.iconSizeSm : Theming.iconSize
                color: root.isMaterial ? root.materialIconColor : root.toolColor

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }

        // Time readout + pause/stop actions when running
        Row {
            id: detailRow

            x: root.isLeft ? Math.round((root.isMaterial ? 8 : 10) * Theming.paddingMultiplier) : (root.diameter + Math.round(2 * Theming.paddingMultiplier))
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(4 * Theming.spacingMultiplier)
            opacity: root.isExpanded ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Rectangle {
                readonly property real padH: root.isMaterial ? Math.round(8 * Theming.paddingMultiplier) : 0

                anchors.verticalCenter: parent.verticalCenter
                width: timeLabel.implicitWidth + padH * 2
                height: root.isMaterial ? root.btnSize : timeLabel.implicitHeight
                radius: height / 2
                color: root.isMaterial ? root.toolContainerColor : "transparent"

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                MatusText {
                    id: timeLabel

                    anchors.centerIn: parent
                    text: root.timeText
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    color: root.isMaterial ? root.toolContainerOnColor : Theming.surfaceOn
                    features: ({
                            "tnum": 1
                        })
                }
            }

            MatusIconButton {
                visible: root.activeKind !== "alarm" && !root.isPomodoroFinished
                iconName: "pause"
                iconFill: root.isMaterial ? 1 : 0
                buttonSize: root.btnSize
                iconSize: Theming.iconSizeSm
                flat: !root.isMaterial
                bgColor: root.isMaterial ? Theming.secondaryContainer : "transparent"
                hoverColor: root.isMaterial ? Theming.primaryContainer : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover)
                rippleColor: root.isMaterial ? Theming.primaryContainerOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress)
                iconColor: root.isMaterial ? Theming.secondaryContainerOn : Theming.surfaceOn
                hoverIconColor: root.isMaterial ? Theming.primaryContainerOn : Theming.surfaceOn
                onClicked: root._togglePause()
            }

            MatusIconButton {
                iconName: "stop"
                iconFill: root.isMaterial ? 1 : 0
                buttonSize: root.btnSize
                iconSize: Theming.iconSizeSm
                flat: !root.isMaterial
                bgColor: root.isMaterial ? Theming.errorContainer : "transparent"
                hoverColor: root.isMaterial ? Theming.error : Theming.withAlpha(Theming.error, Theming.opacityHover)
                rippleColor: root.isMaterial ? Theming.errorOn : Theming.withAlpha(Theming.error, Theming.opacityPress)
                iconColor: root.isMaterial ? Theming.errorContainerOn : Theming.error
                hoverIconColor: root.isMaterial ? Theming.errorOn : Theming.error
                onClicked: root._stopActive()
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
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

    readonly property bool showRing: root.activeKind === "timer" || root.activeKind === "pomodoro"
    readonly property real btnSize: Math.max(18, Math.round(root.diameter * 0.6))
    readonly property real ringInset: Math.round(3 * Theming.paddingMultiplier)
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
                visible: root.showRing
                progress: root.ringProgress
                ringColor: root.toolColor
                trackColor: Theming.withAlpha(root.toolColor, 0.22)
            }

            MatusIcon {
                anchors.centerIn: parent
                text: root.toolIcon
                font.pixelSize: Theming.iconSize
                color: root.toolColor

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

            x: root.isLeft ? Math.round(10 * Theming.paddingMultiplier) : (root.diameter + Math.round(2 * Theming.paddingMultiplier))
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(4 * Theming.spacingMultiplier)
            opacity: root.isExpanded ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.timeText
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.Medium
                color: Theming.surfaceOn
                features: ({
                        "tnum": 1
                    })
            }

            MatusIconButton {
                visible: root.activeKind !== "alarm" && !root.isPomodoroFinished
                iconName: "pause"
                buttonSize: root.btnSize
                iconSize: Theming.iconSizeSm
                flat: true
                bgColor: "transparent"
                hoverColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover)
                rippleColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress)
                iconColor: Theming.surfaceOn
                hoverIconColor: Theming.surfaceOn
                onClicked: root._togglePause()
            }

            MatusIconButton {
                iconName: "stop"
                buttonSize: root.btnSize
                iconSize: Theming.iconSizeSm
                flat: true
                bgColor: "transparent"
                hoverColor: Theming.withAlpha(Theming.error, Theming.opacityHover)
                rippleColor: Theming.withAlpha(Theming.error, Theming.opacityPress)
                iconColor: Theming.error
                hoverIconColor: Theming.error
                onClicked: root._stopActive()
            }
        }
    }
}

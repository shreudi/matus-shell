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

    readonly property var _kindMeta: ({
            alarm: {
                icon: "notifications_active",
                color: Theming.error,
                container: Theming.errorContainer,
                containerOn: Theming.errorContainerOn,
                matOuter: Theming.error,
                matInner: Theming.errorContainer,
                matIcon: Theming.error
            },
            timer: {
                icon: root.isTimerOverrun ? "timer_off" : "hourglass_top",
                color: root.isTimerOverrun ? Theming.error : Theming.secondary,
                container: root.isTimerOverrun ? Theming.errorContainer : Theming.secondaryContainer,
                containerOn: root.isTimerOverrun ? Theming.errorContainerOn : Theming.secondaryContainerOn,
                matOuter: root.isTimerOverrun ? Theming.error : Theming.primary,
                matInner: root.isTimerOverrun ? Theming.errorContainer : Theming.primaryContainer,
                matIcon: root.isTimerOverrun ? Theming.error : Theming.primary
            },
            pomodoro: {
                icon: root.isPomodoroFinished ? "task_alt" : (MatusPomodoroService.mode === 0 ? "psychology" : "local_cafe"),
                color: MatusPomodoroService.mode === 0 ? Theming.primary : Theming.tertiary,
                container: MatusPomodoroService.mode === 0 ? Theming.primaryContainer : Theming.tertiaryContainer,
                containerOn: MatusPomodoroService.mode === 0 ? Theming.primaryContainerOn : Theming.tertiaryContainerOn,
                matOuter: MatusPomodoroService.mode === 0 ? Theming.primary : Theming.tertiary,
                matInner: MatusPomodoroService.mode === 0 ? Theming.primaryContainer : Theming.tertiaryContainer,
                matIcon: MatusPomodoroService.mode === 0 ? Theming.primary : Theming.tertiary
            },
            stopwatch: {
                icon: "pace",
                color: Theming.primary,
                container: Theming.primaryContainer,
                containerOn: Theming.primaryContainerOn,
                matOuter: Theming.primary,
                matInner: Theming.primaryContainer,
                matIcon: Theming.primary
            },
            idle: {
                icon: "schedule",
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityNearFull),
                container: Theming.secondaryContainer,
                containerOn: Theming.secondaryContainerOn,
                matOuter: Theming.primary,
                matInner: Theming.primaryContainer,
                matIcon: Theming.primary
            }
        })
    readonly property var _activeMeta: root._kindMeta[root.activeKind]
    readonly property string toolIcon: root._activeMeta.icon
    readonly property color toolColor: root._activeMeta.color
    readonly property color toolContainerColor: root._activeMeta.container
    readonly property color toolContainerOnColor: root._activeMeta.containerOn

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
        if (root.activeKind === "stopwatch")
            return 0.28
        return 0
    }

    readonly property bool isViewOpen: root.island !== null && root.island.dashboardView === "clock"
    readonly property bool showRing: root.activeKind === "timer" || root.activeKind === "pomodoro" || root.activeKind === "stopwatch"
    readonly property real btnSize: root.isMaterial ? Math.max(Math.round(20 * Theming.paddingMultiplier), root.diameter - Math.round(10 * Theming.paddingMultiplier)) : Math.max(Math.round(18 * Theming.paddingMultiplier), Math.round(root.diameter * 0.6))
    readonly property real ringInset: Math.round(3 * Theming.paddingMultiplier)
    readonly property real pillEdgePad: root.isMaterial ? Math.round((root.diameter - root.btnSize) / 2) : Math.round(8 * Theming.paddingMultiplier)
    readonly property real discGap: Math.round(2 * Theming.paddingMultiplier)
    readonly property color materialOuterColor: (!root._isUrgent && root.isViewOpen) ? Theming.primaryContainer : root._activeMeta.matOuter
    readonly property color materialInnerColor: (!root._isUrgent && root.isViewOpen) ? Theming.primaryContainerOn : root._activeMeta.matInner
    readonly property color materialIconColor: (!root._isUrgent && root.isViewOpen) ? Theming.primaryContainer : root._activeMeta.matIcon
    readonly property real expandedContentWidth: detailRow.implicitWidth + root.pillEdgePad + root.discGap

    readonly property bool _isUrgent: root.activeKind === "alarm" || (root.activeKind === "timer" && root.isTimerOverrun)
    readonly property bool _shouldFlipHourglass: root.visible && root.isMaterial && root.activeKind === "timer" && root.isTimerActive && !root.isTimerOverrun
    readonly property bool _shouldStepPomodoro: root.visible && root.isMaterial && root.activeKind === "pomodoro" && root.isPomodoroActive && !root.isPomodoroFinished
    readonly property bool _shouldSpinStopwatch: root.isMaterial && root.activeKind === "stopwatch" && root.isStopwatchActive
    property real _pomoShapeRotation: 0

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
    expanded: root.isHovered && root.hasActiveTool
    expandedWidth: root.diameter + root.expandedContentWidth
    onActiveKindChanged: {
        if (root.activeKind !== "stopwatch")
            progressRing.rotation = 0
        if (root.activeKind !== "timer")
            toolGlyph.rotation = 0
        if (root.activeKind !== "pomodoro")
            root._pomoShapeRotation = 0
    }

    on_ShouldFlipHourglassChanged: {
        if (!root._shouldFlipHourglass)
            toolGlyph.rotation = 0
    }

    onClicked: {
        if (root.island)
            root.island.toggleWithView("clock")
    }

    Connections {
        function onRemainingTimeChanged() {
            root._pomoShapeRotation += 40
        }

        target: MatusPomodoroService
        enabled: root._shouldStepPomodoro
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
                id: progressRing

                anchors.fill: parent
                anchors.margins: root.ringInset
                visible: !root.isMaterial && root.showRing
                progress: root.ringProgress
                ringColor: root.toolColor
                trackColor: Theming.withAlpha(root.toolColor, 0.22)

                RotationAnimation on rotation {
                    running: root.visible && !root.isMaterial && root.activeKind === "stopwatch" && root.isStopwatchActive
                    from: 0
                    to: 360
                    duration: MatusMotion.durationExtraLong4 * 2
                    loops: Animation.Infinite
                }
            }

            // Outer accent circle + inner scalloped container (M3 expressive badge)
            BubbleMaterialBadge {
                anchors.centerIn: parent
                visible: root.isMaterial
                diameter: root.diameter
                outerColor: root.materialOuterColor
                innerColor: root.materialInnerColor
                innerShape: (root.activeKind === "alarm" || root.isTimerOverrun) ? MaterialShape.Shape.SoftBurst : (root.isViewOpen ? MaterialShape.Shape.Clover4Leaf : MaterialShape.Shape.Cookie9Sided)
                innerRotation: root.activeKind === "pomodoro" ? root._pomoShapeRotation : 0
                spinning: root.isMaterial && (root._shouldSpinStopwatch || (root.isViewOpen && root.activeKind !== "pomodoro" && root.activeKind !== "timer")) && root.activeKind !== "alarm" && !root.isTimerOverrun
            }

            BubbleIconMorph {
                id: toolGlyph

                anchors.centerIn: parent
                iconName: root.toolIcon
                iconFill: root.isMaterial ? 1 : 0
                iconSize: root.isMaterial ? Theming.iconSizeSm : Theming.iconSize
                iconColor: root.isMaterial ? root.materialIconColor : root.toolColor

                // Flip hourglass upside-down and back up while timer runs in Material mode
                SequentialAnimation on rotation {
                    running: root._shouldFlipHourglass
                    loops: Animation.Infinite

                    PauseAnimation {
                        duration: MatusMotion.durationExtraLong4
                    }

                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                        to: 180
                    }

                    PauseAnimation {
                        duration: MatusMotion.durationExtraLong4
                    }

                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                        to: 360
                    }

                    PropertyAction {
                        value: 0
                    }
                }
            }
        }

        // Time readout + pause/stop actions when running
        Row {
            id: detailRow

            x: root.isLeft ? root.pillEdgePad : (root.diameter + root.discGap)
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
                iconName: "stop_circle"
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

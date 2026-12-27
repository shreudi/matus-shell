import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Bar
import qs.Modules.Bar.Components

MatusBarPillWidget {
    id: root

    readonly property bool isAlarmRinging: MatusAlarmService.ringing
    readonly property bool isTimerOverrun: MatusTimerService.isNegative || MatusTimerService.overflowing
    readonly property bool isTimerActive: MatusTimerService.active
    readonly property bool isPomodoroFinished: MatusPomodoroService.finished
    readonly property bool isPomodoroActive: MatusPomodoroService.active
    readonly property bool isStopwatchActive: MatusStopwatchService.active
    readonly property var nextAlarm: MatusAlarmService.alarms.find(a => a.enabled) ?? null
    readonly property bool hasScheduledAlarm: nextAlarm !== null

    readonly property bool isRunning: isAlarmRinging || isTimerOverrun || isPomodoroFinished || isTimerActive || isPomodoroActive || isStopwatchActive
    property bool ready: false

    // Idle label: scheduled alarm wins, then greeting, then custom text, then Clock tools
    readonly property string greeting: {
        const h = clock.date.getHours()
        if (h >= 5 && h < 12)
            return "Good morning"
        if (h >= 12 && h < 17)
            return "Good afternoon"
        if (h >= 17 && h < 21)
            return "Good evening"
        return "Good night"
    }

    readonly property string idleDisplay: {
        if (root.hasScheduledAlarm)
            return "Alarm " + (root.nextAlarm?.time ?? "")
        if (MatusConfig.bar.widgets.clockTools.useGreeting)
            return root.greeting
        const custom = MatusConfig.bar.widgets.clockTools.idleText
        return custom && custom.trim() !== "" ? custom : "Clock tools"
    }

    // Priority: Ringing Alarm (0) > Overrun Timer (1) > Finished Pomodoro (2) > Active Timer (3) > Active Pomodoro (4) > Active Stopwatch (5) > Idle (6)
    readonly property int activeTool: {
        if (isAlarmRinging)
            return 0
        if (isTimerOverrun)
            return 1
        if (isPomodoroFinished)
            return 2
        if (isTimerActive)
            return 3
        if (isPomodoroActive)
            return 4
        if (isStopwatchActive)
            return 5
        return 6
    }

    readonly property string toolIcon: {
        switch (activeTool) {
        case 0:
            return "notifications_active"
        case 1:
            return "timer_off"
        case 2:
            return "task_alt"
        case 3:
            return "hourglass_top"
        case 4:
            return MatusPomodoroService.mode === 0 ? "psychology" : "local_cafe"
        case 5:
            return "pace"
        default:
            return nextAlarm !== null ? "alarm" : "more_time"
        }
    }

    readonly property color toolColor: {
        switch (activeTool) {
        case 0:
        case 1:
            return Theming.error
        case 2:
            return Theming.primary
        case 3:
            return Theming.secondary
        case 4:
            return MatusPomodoroService.mode === 0 ? Theming.primary : Theming.tertiary
        case 5:
            return Theming.primary
        default:
            return nextAlarm !== null ? Theming.primary : root.groupOnColor
        }
    }

    readonly property string timeDisplay: {
        switch (activeTool) {
        case 0:
            return "Alarm ringing"
        case 1:
            return MatusTimerService.timeString
        case 2:
            return MatusPomodoroService.mode === 0 ? "Focus done!" : "Break done!"
        case 3:
            return MatusTimerService.timeString
        case 4:
            return MatusPomodoroService.timeString
        case 5:
            return MatusTime.formatClock(Math.floor(MatusStopwatchService.elapsedMs / 1000))
        default:
            return ""
        }
    }

    // Vertical counter shows numeric states only; alarm/finished/idle stay icon-only
    readonly property bool showCounter: root.isRunning && (root.activeTool === 1 || root.activeTool >= 3)
    // Digit groups stacked without separators
    readonly property var counterParts: root.showCounter ? root.timeDisplay.split(":") : []

    readonly property string modeLabel: {
        switch (activeTool) {
        case 1:
            return "Overrun"
        case 2:
            return MatusPomodoroService.mode === 0 ? "Break time" : "Ready focus"
        case 3:
            return "Timer"
        case 4:
            return MatusPomodoroService.modeName
        case 5:
            return "Stopwatch"
        default:
            return ""
        }
    }

    readonly property bool _verticalIconOnly: root.orientation === BarGeometry.Orientation.Vertical && !root.showCounter

    padTop: _verticalIconOnly ? 0 : padH
    padBottom: _verticalIconOnly ? 0 : padH
    onClicked: MatusOverlays.requestOverlay("dashboard", "toggleWithView", ["clock", root])

    Component.onCompleted: Qt.callLater(() => ready = true)

    Behavior on implicitWidth {
        enabled: root.ready

        MatusAnim {
            type: MatusAnim.StandardSmall
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    MatusIcon {
        // Keep icon visible for icon-only vertical states when counter is hidden
        visible: MatusConfig.bar.widgets.clockTools.showIcon || root._verticalIconOnly
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        Layout.preferredWidth: root._verticalIconOnly ? Theming.barPillHeight : -1
        Layout.preferredHeight: root._verticalIconOnly ? Theming.barPillHeight : -1
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Theming.iconSize
        text: root.toolIcon
        color: root.toolColor

        Behavior on color {
            MatusBarColorAnimation {}
        }
    }

    // Vertical digit counter
    ColumnLayout {
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        visible: root.orientation === BarGeometry.Orientation.Vertical && root.showCounter
        spacing: Math.round(1 * Theming.spacingMultiplier)

        Repeater {
            model: root.counterParts

            delegate: MatusText {
                required property string modelData

                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Theming.barPillHeight
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.Medium
                font.features: ({
                        "tnum": 1
                    })
                color: root.groupOnColor
                text: modelData
                renderType: Text.QtRendering
            }
        }
    }

    // Time readout with tabular numbers (digit widths 0-9 stay constant).
    MatusText {
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        Layout.topMargin: MatusConfig.bar.widgets.clockTools.showIcon ? -Math.round(1 * Theming.fontMultiplier) : 0 // optical centering
        verticalAlignment: Text.AlignVCenter
        visible: root.orientation !== BarGeometry.Orientation.Vertical && root.isRunning
        size: Theming.fontSizeSmall
        weight: MatusText.Weight.Medium
        font.features: ({
                "tnum": 1
            })
        color: root.groupOnColor
        text: root.timeDisplay
        renderType: Text.QtRendering
    }

    // Mode name (Focus / Break / Timer / Stopwatch)
    MatusText {
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        Layout.topMargin: MatusConfig.bar.widgets.clockTools.showIcon ? -Math.round(1 * Theming.fontMultiplier) : 0 // optical centering
        verticalAlignment: Text.AlignVCenter
        visible: root.orientation !== BarGeometry.Orientation.Vertical && root.isRunning && root.modeLabel !== ""
        size: Theming.fontSizeSmall
        color: root.groupOnColor
        text: "• " + root.modeLabel
        renderType: Text.QtRendering
    }

    // Idle label when no tool is active
    MatusText {
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        Layout.topMargin: MatusConfig.bar.widgets.clockTools.showIcon ? -Math.round(1 * Theming.fontMultiplier) : 0 // optical centering
        verticalAlignment: Text.AlignVCenter
        visible: root.orientation !== BarGeometry.Orientation.Vertical && !root.isRunning
        size: Theming.fontSizeSmall
        weight: MatusText.Weight.Medium
        color: root.groupOnColor
        text: root.idleDisplay
        renderType: Text.QtRendering
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Core
import qs.Services
import qs.Modules.Overview.Components

Item {
    id: root

    property real progress: 0
    property real surfaceOpacity: 1.0
    property bool isClosing: false
    property int hyprRounding: Theming.radiusLg
    readonly property bool isActive: root.progress > 0 || root._gestureActive
    readonly property bool isFading: fadeAnim.running

    property bool _windowsLoaded: false
    property bool _windowsActive: false
    property bool _gestureActive: false
    property bool _gesturePrimed: false
    property bool _needsWorkspaceSettle: false
    property bool _scrollSettle: false
    property real _gestureBase: 0

    function _toggle(): void {
        if (root.progress > 0.5)
            root._close(false)
        else
            root._open()
    }

    function _open(): void {
        root.isClosing = false
        root._needsWorkspaceSettle = false
        root._scrollSettle = false
        root._windowsLoaded = true
        settleTimer.stop()
        fadeAnim.stop()
        root.surfaceOpacity = 1.0
        MatusOverlays.flushOverlays()
        Hyprland.refreshToplevels()
        root._windowsActive = true
        root._setProgress(1.0, MatusMotion.durationDefaultSpatial, false)
        MatusSoundService.play(MatusSoundService.keys.overviewOpen)
    }

    function _close(needsSettle): void {
        root._needsWorkspaceSettle = !!needsSettle
        root.isClosing = true
        root._setProgress(0.0, MatusMotion.durationNormal, true)
        MatusSoundService.play(MatusSoundService.keys.overviewClose)
    }

    function _setProgress(value: real, duration: real, isClosing: bool): void {
        const target = Math.max(0.0, Math.min(1.0, value))
        if (target > 0) {
            root.isClosing = false
            settleTimer.stop()
            fadeAnim.stop()
            root.surfaceOpacity = 1.0
            root._windowsActive = true
        } else if (isClosing) {
            root.isClosing = true
        }

        if (duration > 0) {
            settleTimer.stop()
            fadeAnim.stop()
            if (target > 0)
                root.surfaceOpacity = 1.0
            progressAnim.stop()
            progressAnim.duration = duration
            progressAnim.to = target
            progressAnim.easing.bezierCurve = isClosing ? MatusMotion.curveEmphasizedDecel : MatusMotion.curveEmphasized
            progressAnim.start()
        } else {
            progressAnim.stop()
            root.progress = target
            if (target <= 0 && !root._gestureActive)
                settleTimer.restart()
        }
    }

    function _applyGestureSample(text: string): void {
        const s = String(text).trim()
        if (s.length === 0)
            return
        // Matches fixed-width ASCII format from dots/hypr/hyprland/gestures.lua ("0|1 <float>")
        const match = /^([01])\s+(-?\d+(?:\.\d+)?)$/.exec(s)
        if (!match) {
            MatusLogger.warn("overview", "Ignoring malformed gesture sample: " + s)
            return
        }
        const phase = match[1]
        const value = parseFloat(match[2])
        if (!isFinite(value)) {
            MatusLogger.warn("overview", "Ignoring non-finite gesture sample: " + s)
            return
        }
        if (phase !== "1") {
            root._finishGesture(Math.max(-50, Math.min(50, value)))
            return
        }
        const clampedTravel = Math.max(-10, Math.min(10, value))

        if (!root._gestureActive) {
            root._gestureActive = true
            root._windowsLoaded = true
            root._windowsActive = true
            root.isClosing = false
            settleTimer.stop()
            fadeAnim.stop()
            root.surfaceOpacity = 1.0
            root._gestureBase = root.progress
            MatusOverlays.flushOverlays()
            if (root.progress <= 0)
                root.progress = 0.0001
        }
        root._setProgress(root._gestureBase + clampedTravel, 0, false)
    }

    function _finishGesture(velocity: real): void {
        if (!root._gestureActive)
            return
        root._gestureActive = false

        const projected = root.progress + velocity * OverviewLayouts.gestureVelocityWeight
        const target = projected >= 0.5 ? 1.0 : 0.0
        const isClosing = target <= 0.0
        root.isClosing = isClosing
        const speed = Math.abs(velocity)
        const distance = Math.abs(target - root.progress)
        const animDuration = Math.max(140, Math.min(360, speed > 0 ? (distance / speed * 1000) : (isClosing ? MatusMotion.durationNormal : 250)))
        root._setProgress(target, animDuration, isClosing)
        isClosing ? MatusSoundService.play(MatusSoundService.keys.overviewClose) : MatusSoundService.play(MatusSoundService.keys.overviewOpen)
    }

    function _requestHyprRounding(): void {
        MatusDaemonService.send("hypr_getoption", {
            "option": "decoration:rounding"
        })
    }

    Component.onCompleted: {
        if (MatusDaemonService.isConnected)
            root._requestHyprRounding()
    }

    NumberAnimation {
        id: progressAnim

        target: root
        property: "progress"
        duration: MatusMotion.durationDefaultSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveEmphasized

        onFinished: {
            if (root.progress <= 0.001 && !root._gestureActive) {
                root.progress = 0
                if (root._needsWorkspaceSettle) {
                    settleTimer.restart()
                } else {
                    root._windowsActive = false
                    root._windowsLoaded = false
                    root.isClosing = false
                    root._needsWorkspaceSettle = false
                }
            }
        }
    }

    // Hold surface until compositor workspace animation finishes underneath
    Timer {
        id: settleTimer

        // Scrolling layouts animate longer than a workspace switch
        interval: root._scrollSettle ? MatusMotion.durationMedium2 : MatusMotion.durationMedium1
        repeat: false
        onTriggered: {
            if (root.progress <= 0.001 && !root._gestureActive)
                fadeAnim.start()
        }
    }

    NumberAnimation {
        id: fadeAnim

        target: root
        property: "surfaceOpacity"
        to: 0.0
        duration: MatusMotion.durationDefaultEffects
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveDefaultEffects

        onFinished: {
            if (root.progress <= 0.001 && !root._gestureActive) {
                root._windowsActive = false
                root._windowsLoaded = false
                root.isClosing = false
                root._needsWorkspaceSettle = false
                Qt.callLater(() => {
                    if (!root._windowsActive)
                        root.surfaceOpacity = 1.0
                })
            }
        }
    }

    // Streaming gesture bridge from POSIX shm
    FileView {
        id: gestureFile

        path: "/dev/shm/matus-overview"
        blockLoading: false
        watchChanges: true

        onTextChanged: {
            if (!root._gesturePrimed) {
                root._gesturePrimed = true
                return
            }
            root._applyGestureSample(gestureFile.text())
        }
    }

    Connections {
        function onIsConnectedChanged() {
            if (MatusDaemonService.isConnected)
                root._requestHyprRounding()
        }

        function onMessageReceived(type, data) {
            if (type === "hypr_option" && data && data.option === "decoration:rounding" && data.value && typeof data.value.int === "number")
                root.hyprRounding = data.value.int
        }

        target: MatusDaemonService
    }

    Connections {
        function onRawEvent(event) {
            if (event.name === "configreloaded")
                root._requestHyprRounding()
        }

        target: Hyprland
    }

    Connections {
        function onSleepRequested() {
            root._windowsActive = false
            root._windowsLoaded = false
        }

        target: MatusIdleService
    }

    Connections {
        function onLockedChanged() {
            if (MatusLockService.locked) {
                root._windowsActive = false
                root._windowsLoaded = false
            }
        }

        target: MatusLockService
    }

    Connections {
        function onToggleOverview() {
            root._toggle()
        }

        function onOpenOverview() {
            root._open()
        }

        function onCloseOverview() {
            root._close(false)
        }

        target: MatusOverlays
    }

    // Per-monitor overview windows
    LazyLoader {
        id: overviewLoader

        active: root._windowsLoaded

        Item {
            Variants {
                model: Quickshell.screens

                OverviewWindow {
                    required property ShellScreen modelData

                    overviewScreen: modelData
                    progress: root.progress
                    surfaceOpacity: root.surfaceOpacity
                    isFading: root.isFading
                    isClosing: root.isClosing
                    gestureActive: root._gestureActive
                    isActive: root._windowsActive
                    windowRounding: root.hyprRounding

                    onCloseRequested: root._close(false)
                    onWindowActivated: function (switchedWorkspace, isScrollingLayout) {
                        root._scrollSettle = isScrollingLayout
                        root._close(switchedWorkspace)
                    }
                }
            }
        }
    }
}

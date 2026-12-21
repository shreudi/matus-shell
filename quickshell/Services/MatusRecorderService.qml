pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Core
import qs.Services

// Screen recorder service supervised by the Go daemon (gpu-screen-recorder).
Item {
    id: root

    property bool isRecording: false
    property bool isPaused: false
    property int elapsedSeconds: 0
    property string formattedElapsed: "00:00"

    function recordingArgs(monitorName) {
        const settings = MatusConfig.services.recording
        const fps = settings.fps > 0 ? settings.fps : root.matchRefreshRate(monitorName)
        return {
            "fps": fps,
            "quality": settings.quality,
            "bitrate": settings.bitrate,
            "tune": settings.tune,
            "audio": "default_output"
        }
    }

    function matchRefreshRate(monitorName) {
        let mon = Hyprland.focusedMonitor
        if (monitorName && monitorName.length > 0) {
            for (const m of Hyprland.monitors.values) {
                if (m.name === monitorName) {
                    mon = m
                    break
                }
            }
        }
        return (mon && mon.lastIpcObject && mon.lastIpcObject.refreshRate) ? Math.round(mon.lastIpcObject.refreshRate) : 60
    }

    function startRegion(monitorName, x, y, width, height) {
        if (root.isRecording)
            return
        const evenW = Math.max(2, Math.floor(width / 2) * 2)
        const evenH = Math.max(2, Math.floor(height / 2) * 2)
        const geom = evenW + "x" + evenH + "+" + Math.round(x) + "+" + Math.round(y)

        MatusLogger.log("Rec", "Starting region recording on " + (monitorName || "focused") + ": " + geom)
        MatusSoundService.play("recording-start")
        var params = Object.assign({
            "mode": "region",
            "region": geom,
            "monitor": monitorName || ""
        }, root.recordingArgs(monitorName))
        MatusDaemonService.send("record_start", params)
    }

    function startWindow(monitorName, x, y, width, height) {
        root.startRegion(monitorName, x, y, width, height)
    }

    function startFullscreen(monitorName) {
        if (root.isRecording)
            return
        MatusLogger.log("Rec", "Starting fullscreen recording on " + (monitorName || "screen"))
        MatusSoundService.play("recording-start")
        var params = Object.assign({
            "mode": "fullscreen",
            "monitor": monitorName || ""
        }, root.recordingArgs(monitorName))
        MatusDaemonService.send("record_start", params)
    }

    function startFullscreenNow() {
        if (root.isRecording) {
            root.stopRecording()
            return
        }

        let monName = ""
        const focusedMon = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.monitor : null
        if (focusedMon) {
            monName = focusedMon.name
        } else if (Quickshell.screens.length > 0) {
            const m = Hyprland.monitorFor(Quickshell.screens[0])
            if (m)
                monName = m.name
        }

        root.startFullscreen(monName)
    }

    function stopRecording() {
        if (!root.isRecording)
            return
        MatusLogger.log("Rec", "Stopping recording")
        MatusSoundService.play("recording-stop")
        MatusDaemonService.send("record_stop")
    }

    function togglePause() {
        if (!root.isRecording)
            return
        MatusLogger.log("Rec", "Toggling recording pause")
        MatusDaemonService.send("record_pause")
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("recorder", function (data) {
            if (!data)
                return
            root.isRecording = data.recording ?? false
            root.isPaused = data.paused ?? false
            root.elapsedSeconds = data.elapsedSeconds ?? 0
            root.formattedElapsed = data.formattedElapsed || "00:00"
        })
        MatusDaemonService.subscribeConnected(function () {
            MatusDaemonService.send("get_recorder")
        })
    }
}

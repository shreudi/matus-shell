pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core

// Wall-clock stopwatch service (stays accurate across suspend/resume).
Item {
    id: root

    property bool active: false
    property double elapsedMs: 0

    // Retain count for ~30 FPS UI display; steps down to 1s in background
    property int retainedCount: 0

    readonly property string timeString: formatTime(elapsedMs)

    property double _startTimestamp: 0
    property double _accumulatedMs: 0

    function retain() {
        root.retainedCount++
        root.updateElapsed()
    }

    function release() {
        if (root.retainedCount > 0)
            root.retainedCount--
    }

    function updateElapsed() {
        if (root.active) {
            const now = Date.now()
            root.elapsedMs = root._accumulatedMs + (now - root._startTimestamp)
        }
    }

    function formatTime(ms) {
        if (ms < 0)
            ms = 0
        const totalCs = Math.floor(ms / 10)
        const cs = String(totalCs % 100).padStart(2, "0")
        const s = Math.floor(ms / 1000)
        const secs = String(s % 60).padStart(2, "0")
        const mins = Math.floor(s / 60)

        if (mins >= 60) {
            const h = Math.floor(mins / 60)
            const m = String(mins % 60).padStart(2, "0")
            return h + ":" + m + ":" + secs + "." + cs
        }
        return String(mins).padStart(2, "0") + ":" + secs + "." + cs
    }

    function start() {
        _startTimestamp = Date.now()
        active = true
        updateElapsed()
        MatusLogger.log("Stopw", "Stopwatch started")
    }

    function pause() {
        if (!active)
            return
        updateElapsed()
        active = false
        _accumulatedMs = elapsedMs
        MatusLogger.log("Stopw", "Stopwatch paused at " + timeString)
    }

    function reset() {
        active = false
        _accumulatedMs = 0
        elapsedMs = 0
        _startTimestamp = 0
        MatusLogger.log("Stopw", "Stopwatch reset")
    }

    Timer {
        id: frameTimer

        interval: root.retainedCount > 0 ? 33 : 1000 // ~30 fps when visible, 1 fps in background
        repeat: true
        running: root.active
        onTriggered: root.updateElapsed()
    }
}

pragma ComponentBehavior: Bound

import "./BlobJelly.js" as BlobJelly
import QtQuick
import qs.Core

// Velocity-driven squash/stretch spring for blob-field feeders.
Item {
    id: root

    // Driver value (px extent or BlobJelly.closeDrive); velocity drives the spring.
    property real source: 0
    // Velocity → stretch gain (fraction/s); close-biased (gain > openGain).
    property real gain: 0.006
    property real openGain: 0.002
    property real maxStretch: 0.35
    // Keep damping ≈ 1.13 × √stiffness for the same bounce.
    property real stiffness: 200
    property real damping: 16

    readonly property real _deformScale: Math.max(0, Math.min(200, MatusConfig.animation.jellyStrength)) / 100
    readonly property real stretch: 1 + (root._deform - 1) * root._deformScale
    readonly property bool active: root._alive && root._deformScale > 0

    property real _deform: 1
    property real _vel: 0
    property real _last: 0
    property real _lastTime: 0
    property bool _alive: false

    function stretchFor(intensity) {
        const amount = intensity === undefined ? 1 : Math.max(0, Math.min(1, intensity))
        return 1 + (root._deform - 1) * amount * root._deformScale
    }

    // Two projections of one deform, implemented together in BlobJelly.
    function matrixFor(width, height, motionVertical, atStart, compressPerpendicular, intensity, crossPin) {
        const s = root.stretchFor(intensity)
        return BlobJelly.matrixFor(width, height, motionVertical, atStart, compressPerpendicular, s, crossPin)
    }

    function rectFor(rect, motionVertical, atStart, compress, stretchOverride, crossPin) {
        const s = stretchOverride === undefined ? root.stretch : stretchOverride
        return BlobJelly.rectFor(rect, motionVertical, s, atStart, compress, crossPin)
    }

    function _wake() {
        if (root._alive || root._deformScale === 0)
            return
        root._alive = true
        // Keep _last across re-wakes so snap changes from rest still spring.
        if (root._lastTime === 0)
            root._last = root.source
        root._lastTime = Date.now()
        const win = root.Window.window
        if (win?.visible)
            win.update()
    }

    function _reset() {
        root._deform = 1
        root._vel = 0
        root._last = root.source
        root._alive = false
    }

    Component.onCompleted: root._last = root.source

    onSourceChanged: {
        if (root._deformScale > 0)
            root._wake()
        else
            root._last = root.source
    }

    Connections {
        function onAfterAnimating() {
            if (!root._alive)
                return
            const now = Date.now()
            const dt = Math.min((now - root._lastTime) / 1000, 0.032)
            root._lastTime = now
            if (dt > 0.0005) {
                const delta = root.source - root._last
                const speed = Math.abs(delta) / dt
                root._last = root.source
                const g = delta < 0 ? root.gain : root.openGain
                const target = 1 + Math.min(speed / Math.max(1, Math.abs(root.source)) * g, root.maxStretch)
                const invDamp = 1 / (1 + root.damping * dt)
                root._vel = (root._vel - root.stiffness * (root._deform - target) * dt) * invDamp
                root._deform += root._vel * dt
                if (Math.abs(root._deform - 1) < 0.001 && Math.abs(root._vel) < 0.01 && speed < 5) {
                    root._deform = 1
                    root._vel = 0
                    root._alive = false
                    return
                }
            }
            // Keep the frame clock ticking while the wobble is alive.
            const win = root.Window.window
            if (win?.visible)
                win.update()
        }

        target: root.Window.window
    }

    Connections {
        function onJellyStrengthChanged() {
            if (root._deformScale === 0)
                root._reset()
        }

        target: MatusConfig.animation
    }
}

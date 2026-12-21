import QtQuick
import qs.Core

// Reusable linear cascade driver; call tFor(index) for per-item eased progress.
QtObject {
    id: root

    property int count: 1
    property int enterMs: MatusMotion.durationDefaultSpatial
    property int stepMs: 22
    property int capMs: 320
    readonly property int _step: MatusMotion.scaledMs(root.stepMs)
    readonly property int _cap: MatusMotion.scaledMs(root.capMs)
    readonly property int _maxDelay: Math.min(root._cap, Math.max(0, root.count - 1) * root._step)
    readonly property int totalMs: root.enterMs + root._maxDelay
    property real progress: 0.0
    property bool _snapping: false

    function tFor(index: int): real {
        const p = root.progress
        if (p <= 0.0)
            return 0.0
        if (p >= 1.0)
            return 1.0
        const delay = Math.min(root._maxDelay, Math.max(0, index) * root._step)
        const raw = (p * root.totalMs - delay) / root.enterMs
        if (raw <= 0.0)
            return 0.0
        if (raw >= 1.0)
            return 1.0
        return MatusMotion.easeSpatial(raw)
    }

    function reset(): void {
        root._snapping = true
        root.progress = 0.0
        root._snapping = false
    }

    function restart(): void {
        root.reset()
        root.progress = 1.0
    }

    // Linear scalar; per-item slices carry MatusMotion.easeSpatial (EditModeDrawer pattern)
    Behavior on progress {
        enabled: !root._snapping

        NumberAnimation {
            duration: root.totalMs
        }
    }
}

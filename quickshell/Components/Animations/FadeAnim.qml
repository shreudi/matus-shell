import QtQuick
import qs.Core

// Fade-in entrance preset (opacity-only) with speed-scaled delay.
SequentialAnimation {
    id: root

    property Item target: null
    property int delayBase: 0

    function reset() {
        stop()
        target.opacity = 0.0
    }

    PauseAnimation {
        duration: MatusMotion.scaledMs(root.delayBase)
    }

    NumberAnimation {
        target: root.target
        property: "opacity"
        from: 0.0
        to: 1.0
        duration: MatusMotion.durationSlowEffects
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveSlowEffects
    }
}

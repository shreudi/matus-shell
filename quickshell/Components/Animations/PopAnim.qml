import QtQuick
import qs.Core

// Pop-in entrance preset: opacity fade + scale settle with speed-scaled delay.
SequentialAnimation {
    id: root

    property Item target: null
    property int delayBase: 0
    property real fromScale: 0.9

    function reset() {
        stop()
        target.opacity = 0.0
        target.scale = fromScale
    }

    PauseAnimation {
        duration: MatusMotion.scaledMs(root.delayBase)
    }

    ParallelAnimation {
        NumberAnimation {
            target: root.target
            property: "opacity"
            from: 0.0
            to: 1.0
            duration: MatusMotion.durationSlowEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveSlowEffects
        }

        NumberAnimation {
            target: root.target
            property: "scale"
            to: 1.0
            duration: MatusMotion.durationFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastSpatial
        }
    }
}

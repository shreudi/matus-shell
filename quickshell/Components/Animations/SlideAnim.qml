import QtQuick
import qs.Core

// Slide-in entrance preset: opacity fade + horizontal Translate settle.
SequentialAnimation {
    id: root

    property Item target: null
    property Translate slide: null
    property real offset: 0
    property int delayBase: 0

    function reset() {
        stop()
        target.opacity = 0.0
        if (slide)
            slide.x = offset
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
            target: root.slide
            property: root.slide ? "x" : ""
            to: 0
            duration: (root.slide !== null && root.offset !== 0) ? MatusMotion.durationFastSpatial : 0
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }
    }
}

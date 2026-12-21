import QtQuick
import qs.Core

// Trigger-driven entrance preset: staggered fade + scale + optional slide.
SequentialAnimation {
    id: root

    property Item target: null
    property bool trigger: false
    property Translate slide: null
    property bool vertical: false
    property real offset: 0
    property real fromScale: 1.0
    property int delayBase: 0

    function reset() {
        stop()
        if (target) {
            target.opacity = 0.0
            target.scale = fromScale
        }
        if (slide) {
            if (vertical)
                slide.y = offset
            else
                slide.x = offset
        }
    }

    onTriggerChanged: {
        stop()
        if (trigger)
            start()
        else
            reset()
    }

    // Reset immediately so cold construction while triggered doesn't flash before deferred start.
    Component.onCompleted: {
        reset()
        if (trigger)
            Qt.callLater(start)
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
            from: root.fromScale
            to: 1.0
            duration: root.fromScale !== 1.0 ? MatusMotion.durationFastSpatial : 0
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastSpatial
        }

        NumberAnimation {
            target: root.slide
            property: root.slide ? (root.vertical ? "y" : "x") : ""
            from: root.offset
            to: 0
            duration: (root.slide !== null && root.offset !== 0) ? MatusMotion.durationFastSpatial : 0
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }
    }
}

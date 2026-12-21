import QtQuick
import qs.Core
import qs.Components.Animations

ColorAnimation {
    id: root

    // Effects-family MatusAnim.Type only; others fall back to SlowEffects.
    property int type: MatusAnim.SlowEffects

    duration: {
        switch (type) {
        case MatusAnim.FastEffects:
            return MatusMotion.durationFastEffects
        case MatusAnim.DefaultEffects:
            return MatusMotion.durationDefaultEffects
        default:
            return MatusMotion.durationSlowEffects
        }
    }
    easing.bezierCurve: {
        switch (type) {
        case MatusAnim.FastEffects:
            return MatusMotion.curveFastEffects
        case MatusAnim.DefaultEffects:
            return MatusMotion.curveDefaultEffects
        default:
            return MatusMotion.curveSlowEffects
        }
    }
    easing.type: Easing.BezierSpline
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.Core

// Circular progress ring drawn with GPU CurveRenderer (zero 2D Canvas cost).
Item {
    id: root

    property real progress: 0
    property color ringColor: Theming.primary
    property color trackColor: Theming.withAlpha(Theming.primary, 0.2)
    property real strokeWidth: Math.max(1, Math.round(2.2 * Theming.paddingMultiplier))
    property bool showTrack: true

    readonly property real _clampedProgress: Math.max(0, Math.min(1, root.progress))
    readonly property real _sweep: root._clampedProgress * 360
    readonly property real _radius: Math.max(1, (Math.min(width, height) - strokeWidth) / 2)
    readonly property real _cx: width / 2
    readonly property real _cy: height / 2

    Shape {
        anchors.fill: parent
        asynchronous: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.showTrack ? root.trackColor : "transparent"
            strokeWidth: root.strokeWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root._cx
                centerY: root._cy
                radiusX: root._radius
                radiusY: root._radius
                startAngle: -90
                sweepAngle: 360
            }
        }

        ShapePath {
            strokeColor: root._clampedProgress > 0.001 ? root.ringColor : "transparent"
            strokeWidth: root.strokeWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root._cx
                centerY: root._cy
                radiusX: root._radius
                radiusY: root._radius
                startAngle: -90
                sweepAngle: root._sweep
            }
        }
    }
}

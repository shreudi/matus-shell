pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.Core

// Corner arc drag grip for resizing tiles in edit mode.
Item {
    id: root

    property real cornerRadius: Theming.radius
    property real thickness: 4
    property real hitSize: Math.max(38, arcRadius + thickness + 12)
    property bool pressed: false
    property bool hovered: false
    readonly property real arcRadius: Math.max(thickness, cornerRadius > 0 ? cornerRadius : 12)

    width: hitSize
    height: hitSize

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            id: shapePath

            strokeColor: root.pressed ? Theming.primary : (root.hovered ? Theming.primary : Theming.surfaceVariantOn)
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathAngleArc {
                centerX: root.width - root.arcRadius - root.thickness / 2
                centerY: root.height - root.arcRadius - root.thickness / 2
                radiusX: root.arcRadius
                radiusY: root.arcRadius
                startAngle: 20
                sweepAngle: 50
            }
        }
    }
}

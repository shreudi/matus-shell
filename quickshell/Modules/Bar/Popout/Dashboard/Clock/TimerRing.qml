pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.Core
import qs.Components.Animations

// Thick circular progress ring with rounded caps and inner disc
Item {
    id: root

    property real value: 0.0
    property bool countdown: true
    property bool overrun: false
    property real size: Math.round(210 * Theming.paddingMultiplier)
    property real thickness: Math.round(26 * Theming.paddingMultiplier)
    property color trackColor: Theming.withAlpha(Theming.primaryContainer, 0.45)
    property color indicatorColor: Theming.primary
    readonly property real targetSweep: root.overrun ? 360 : Math.max(0, Math.min(360, (root.countdown ? (1.0 - root.value) : root.value) * 360))
    property real sweepAngle: targetSweep

    readonly property real radiusOffset: (root.size - root.thickness) / 2
    readonly property real innerDiscSize: root.size - root.thickness * 2

    implicitWidth: size
    implicitHeight: size

    Behavior on sweepAngle {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on indicatorColor {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    // Outer thick progress ring with rounded caps
    Shape {
        id: ringShape

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        vendorExtensionsEnabled: true

        // Background track ring
        ShapePath {
            strokeColor: root.trackColor
            strokeWidth: root.thickness
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.size / 2
                centerY: root.size / 2
                radiusX: root.radiusOffset
                radiusY: root.radiusOffset
                startAngle: 0
                sweepAngle: 360
            }
        }

        // Active progress arc with rounded caps
        ShapePath {
            strokeColor: root.sweepAngle > 0.5 ? root.indicatorColor : "transparent"
            strokeWidth: root.thickness
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.size / 2
                centerY: root.size / 2
                radiusX: root.radiusOffset
                radiusY: root.radiusOffset
                startAngle: -90
                sweepAngle: Math.max(0.1, Math.min(360, root.sweepAngle))
            }
        }
    }

    // Inner contrasting circular disc
    Rectangle {
        anchors.centerIn: parent
        width: root.innerDiscSize
        height: root.innerDiscSize
        radius: width / 2
        color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
    }
}

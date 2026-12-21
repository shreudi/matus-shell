pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.Core

// 1-, 2-, or 3-segment circular color swatch
Item {
    id: root

    property var colors: []

    readonly property int _count: root.colors ? root.colors.length : 0
    readonly property real _r: width / 2

    width: 56 * Theming.paddingMultiplier
    height: width

    // Single-color fallback circle
    Rectangle {
        anchors.fill: parent
        radius: root._r
        color: root._count === 1 ? root.colors[0] : "transparent"
        visible: root._count === 1
    }

    // GPU-rasterized 2/3-segment swatch (zero Canvas 2D context overhead)
    Shape {
        anchors.fill: parent
        visible: root._count >= 2 && root.width > 0 && root.height > 0
        preferredRendererType: Shape.CurveRenderer

        // Top half: first color
        ShapePath {
            fillColor: root._count >= 2 ? root.colors[0] : "transparent"
            strokeWidth: -1
            pathHints: ShapePath.PathSolid

            PathMove {
                x: 0
                y: root._r
            }

            PathArc {
                x: root.width
                y: root._r
                radiusX: root._r
                radiusY: root._r
                direction: PathArc.Clockwise
            }

            PathLine {
                x: 0
                y: root._r
            }
        }

        // Bottom-left: second color
        ShapePath {
            fillColor: root._count >= 2 ? root.colors[1] : "transparent"
            strokeWidth: -1
            pathHints: ShapePath.PathSolid

            PathMove {
                x: root._r
                y: root._r
            }

            PathLine {
                x: 0
                y: root._r
            }

            PathArc {
                x: root._r
                y: root.height
                radiusX: root._r
                radiusY: root._r
                direction: PathArc.Counterclockwise
            }

            PathLine {
                x: root._r
                y: root._r
            }
        }

        // Bottom-right: third color (or second color in 2-tone mode)
        ShapePath {
            fillColor: root._count >= 3 ? root.colors[2] : (root._count === 2 ? root.colors[1] : "transparent")
            strokeWidth: -1
            pathHints: ShapePath.PathSolid

            PathMove {
                x: root._r
                y: root._r
            }

            PathLine {
                x: root._r
                y: root.height
            }

            PathArc {
                x: root.width
                y: root._r
                radiusX: root._r
                radiusY: root._r
                direction: PathArc.Counterclockwise
            }

            PathLine {
                x: root._r
                y: root._r
            }
        }
    }
}

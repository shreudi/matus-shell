import QtQuick
import QtQuick.Shapes
import qs.Core

// Corner arc shape self-positioned to the matching parent edge.
Item {
    id: root

    enum CornerEnum {
        TopLeft,
        TopRight,
        BottomLeft,
        BottomRight
    }

    property int corner: RoundCorner.CornerEnum.TopLeft
    property int implicitSize: Theming.bulgeSize
    property color color: Theming.surface
    readonly property bool _isTopLeft: corner === RoundCorner.CornerEnum.TopLeft
    readonly property bool _isBottomLeft: corner === RoundCorner.CornerEnum.BottomLeft
    readonly property bool _isTopRight: corner === RoundCorner.CornerEnum.TopRight
    readonly property bool _isBottomRight: corner === RoundCorner.CornerEnum.BottomRight
    readonly property bool _isTop: _isTopLeft || _isTopRight
    readonly property bool _isBottom: _isBottomLeft || _isBottomRight
    readonly property bool _isLeft: _isTopLeft || _isBottomLeft
    readonly property bool _isRight: _isTopRight || _isBottomRight

    implicitWidth: implicitSize
    implicitHeight: implicitSize
    width: implicitWidth
    height: implicitHeight

    Shape {
        preferredRendererType: Shape.CurveRenderer
        width: root.implicitSize
        height: root.implicitSize
        anchors.top: root._isTop ? parent.top : undefined
        anchors.bottom: root._isBottom ? parent.bottom : undefined
        anchors.left: root._isLeft ? parent.left : undefined
        anchors.right: root._isRight ? parent.right : undefined

        ShapePath {
            id: shapePath

            strokeWidth: 0
            fillColor: root.color
            pathHints: ShapePath.PathSolid | ShapePath.PathNonIntersecting
            startX: {
                if (root._isTopLeft || root._isBottomLeft)
                    return 0

                return root.implicitSize
            }
            startY: {
                if (root._isTopLeft || root._isTopRight)
                    return 0

                return root.implicitSize
            }

            PathAngleArc {
                moveToStart: false
                centerX: root.implicitSize - shapePath.startX
                centerY: root.implicitSize - shapePath.startY
                radiusX: root.implicitSize
                radiusY: root.implicitSize
                startAngle: {
                    switch (root.corner) {
                    case RoundCorner.CornerEnum.TopLeft:
                        return 180
                    case RoundCorner.CornerEnum.TopRight:
                        return -90
                    case RoundCorner.CornerEnum.BottomLeft:
                        return 90
                    case RoundCorner.CornerEnum.BottomRight:
                        return 0
                    }
                    return 0
                }
                sweepAngle: 90
            }

            PathLine {
                x: shapePath.startX
                y: shapePath.startY
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.Core

// Static concave silhouette rendered as one filled path
Item {
    id: root

    enum CornerEnum {
        TopLeft,
        TopRight,
        BottomLeft,
        BottomRight
    }

    property color color: Theming.surface
    property real topLeftRadius: 0
    property real topRightRadius: 0
    property real bottomLeftRadius: 0
    property real bottomRightRadius: 0
    property real bodyX: 0
    property real bodyY: 0
    property real bodyWidth: width
    property real bodyHeight: height
    property var fillets: []

    readonly property string _pathData: {
        const x = root.bodyX
        const y = root.bodyY
        const width = Math.max(0, root.bodyWidth)
        const height = Math.max(0, root.bodyHeight)
        if (width <= 0 || height <= 0)
            return ""

        const maxRadius = Math.min(width, height) / 2
        const topLeft = Math.min(maxRadius, Math.max(0, root.topLeftRadius))
        const topRight = Math.min(maxRadius, Math.max(0, root.topRightRadius))
        const bottomLeft = Math.min(maxRadius, Math.max(0, root.bottomLeftRadius))
        const bottomRight = Math.min(maxRadius, Math.max(0, root.bottomRightRadius))
        let path = "M " + (x + topLeft) + " " + y
        path += " L " + (x + width - topRight) + " " + y
        path = root._appendArc(path, topRight, x + width, y + topRight, 1)
        path += " L " + (x + width) + " " + (y + height - bottomRight)
        path = root._appendArc(path, bottomRight, x + width - bottomRight, y + height, 1)
        path += " L " + (x + bottomLeft) + " " + (y + height)
        path = root._appendArc(path, bottomLeft, x, y + height - bottomLeft, 1)
        path += " L " + x + " " + (y + topLeft)
        path = root._appendArc(path, topLeft, x + topLeft, y, 1) + " Z"

        const fillets = root.fillets || []
        for (let i = 0; i < fillets.length; i++)
            path += root._filletPath(fillets[i])
        return path
    }

    function _appendArc(path, radius, x, y, sweep) {
        if (radius <= 0)
            return path + " L " + x + " " + y
        return path + " A " + radius + " " + radius + " 0 0 " + sweep + " " + x + " " + y
    }

    function _filletPath(fillet) {
        const x = Number(fillet.x ?? 0)
        const y = Number(fillet.y ?? 0)
        const size = Math.max(0, Number(fillet.size ?? 0))
        if (size <= 0)
            return ""

        let path = ""
        switch (fillet.corner ?? MatusConcavedRect.CornerEnum.TopLeft) {
        case MatusConcavedRect.CornerEnum.TopRight:
            path = " M " + (x + size) + " " + y + " L " + (x + size) + " " + (y + size)
            path = root._appendArc(path, size, x, y, 0)
            return path + " L " + (x + size) + " " + y + " Z"
        case MatusConcavedRect.CornerEnum.BottomLeft:
            path = " M " + x + " " + (y + size) + " L " + x + " " + y
            path = root._appendArc(path, size, x + size, y + size, 0)
            return path + " L " + x + " " + (y + size) + " Z"
        case MatusConcavedRect.CornerEnum.BottomRight:
            path = " M " + (x + size) + " " + (y + size) + " L " + (x + size) + " " + y
            path = root._appendArc(path, size, x, y + size, 1)
            return path + " L " + (x + size) + " " + (y + size) + " Z"
        default:
            path = " M " + x + " " + y + " L " + (x + size) + " " + y
            path = root._appendArc(path, size, x, y + size, 0)
            return path + " L " + x + " " + y + " Z"
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.color
            fillRule: ShapePath.WindingFill
            strokeWidth: 0
            pathHints: ShapePath.PathSolid

            PathSvg {
                path: root._pathData
            }
        }
    }
}

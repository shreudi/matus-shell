pragma ComponentBehavior: Bound

import QtQuick
import qs.Components.Animations

// Shared root for grid canvas background widgets with clamped supersampled renderScale
Item {
    id: root

    // Base the scale margin grows around; override when the visual footprint
    // is not width/height (e.g. fixed layout bases on the clock widgets).
    property real marginBaseX: width
    property real marginBaseY: height

    // Standard square tile cell shared by every modular widget (132x132, 12 spacing)
    readonly property real cellWidth: 132
    readonly property real cellHeight: 132
    readonly property real cellSpacing: 12
    readonly property real cellWidth2: root.cellWidth * 2 + root.cellSpacing
    readonly property real cellWidth3: root.cellWidth * 3 + root.cellSpacing * 2
    readonly property real cellHeight2: root.cellHeight * 2 + root.cellSpacing

    property real widgetScale: 1.0
    // False on array-backed widgets: every commit recreates them, so the entrance would replay on each move
    property bool popAnimEnabled: true
    readonly property real effectiveScale: root.widgetScale
    readonly property real renderScale: Math.max(1.0, Math.min(3.0, root.effectiveScale))
    readonly property real visualMarginX: root.marginBaseX * (root.effectiveScale - 1.0) / 2.0
    readonly property real visualMarginY: root.marginBaseY * (root.effectiveScale - 1.0) / 2.0
    readonly property real canvasX: {
        const p1 = root.parent
        const p2 = p1 ? p1.parent : null
        const p3 = p2 ? p2.parent : null
        const p4 = p3 ? p3.parent : null
        return (p4 ? p4.x : 0) + (p3 ? p3.x : 0) + (p2 ? p2.x : 0) + (p1 ? p1.x : 0) + root.x
    }
    readonly property real canvasY: {
        const p1 = root.parent
        const p2 = p1 ? p1.parent : null
        const p3 = p2 ? p2.parent : null
        const p4 = p3 ? p3.parent : null
        return (p4 ? p4.y : 0) + (p3 ? p3.y : 0) + (p2 ? p2.y : 0) + (p1 ? p1.y : 0) + root.y
    }
    readonly property real visualCanvasX: root.canvasX - root.visualMarginX
    readonly property real visualCanvasY: root.canvasY - root.visualMarginY

    // Pre-entrance state — PopAnim.start() animates both to their final values
    opacity: root.popAnimEnabled ? 0.0 : 1.0
    scale: root.popAnimEnabled ? 0.9 : 1.0

    Component.onCompleted: if (root.popAnimEnabled)
        Qt.callLater(popAnim.start)

    PopAnim {
        id: popAnim

        target: root
    }
}

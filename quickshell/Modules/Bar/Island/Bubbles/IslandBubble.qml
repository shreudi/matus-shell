pragma ComponentBehavior: Bound

import "../../../../Components/Animations/BlobJelly.js" as BlobJelly
import "../../../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import QtQuick
import qs.Core
import qs.Components.Animations

// Base wrapper for a single Dynamic Island bubble.
// Renders no fill/shadow of its own — IslandBubbleRail's BlobField draws the unified silhouette.
Item {
    id: root

    property var island: null
    property string bubbleId: ""
    property string bubbleKey: ""
    property bool isLeft: true
    property bool islandAtTop: true
    property real diameter: Theming.islandHeight
    property real expandedWidth: root.diameter
    property bool expanded: false
    property bool autoExpanded: false

    readonly property bool isHovered: bubbleHover.hovered
    readonly property bool isPressed: bubbleMouse.pressed
    readonly property bool isMaterial: !!(MatusConfig.bar.island.bubbleStyles && MatusConfig.bar.island.bubbleStyles[root.bubbleKey] === "material")
    readonly property bool isExpanded: root.expanded || root.autoExpanded
    readonly property real targetWidth: root.isExpanded ? Math.max(root.diameter, root.expandedWidth) : root.diameter
    readonly property real morphStretch: jelly.stretch
    readonly property real radius: root.diameter / 2
    readonly property var deformMatrix: jelly.matrixFor(root.width, root.height, false, !root.isLeft, false, 1, 0)
    property real hoverScale: root.isPressed ? 0.94 : (root.isHovered ? 1.14 : 1.0)
    property real hoverNudgeY: root.isHovered ? (root.islandAtTop ? Math.round(3 * Theming.paddingMultiplier) : -Math.round(3 * Theming.paddingMultiplier)) : 0

    signal clicked
    signal middleClicked
    signal rightClicked
    signal scrolled(int deltaY)

    function shapeFor(originX: real, originY: real): var {
        const s = root.hoverScale
        const r = (root.diameter / 2) * s
        const baseRect = jelly.rectFor(Qt.rect(originX, originY + root.hoverNudgeY, root.width, root.height), false, !root.isLeft, false, undefined, 0)
        const sw = baseRect.width * s
        const sh = baseRect.height * s
        const scaledRect = Qt.rect(baseRect.x - (sw - baseRect.width) / 2, baseRect.y - (sh - baseRect.height) / 2, sw, sh)
        return BlobFieldShapes.bodyShape(root.bubbleId, scaledRect, {
            tl: r,
            tr: r,
            br: r,
            bl: r
        }, {
            material: 1
        })
    }

    implicitWidth: root.diameter
    implicitHeight: root.diameter
    width: root.targetWidth
    height: root.diameter
    scale: root.hoverScale

    transform: Translate {
        y: root.hoverNudgeY
    }

    Behavior on hoverScale {
        enabled: MatusOverlays.shellReady

        NumberAnimation {
            duration: MatusMotion.durationFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandard
        }
    }

    Behavior on hoverNudgeY {
        enabled: MatusOverlays.shellReady

        NumberAnimation {
            duration: MatusMotion.durationFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandard
        }
    }

    Behavior on width {
        enabled: MatusOverlays.shellReady

        NumberAnimation {
            duration: MatusMotion.durationFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandard
        }
    }

    MatusJelly {
        id: jelly

        source: root.width
        gain: 0.008
        openGain: 0.004
        maxStretch: 0.22
    }

    // Track hover across the entire bubble including child buttons so expansion stays stable.
    HoverHandler {
        id: bubbleHover
    }

    MouseArea {
        id: bubbleMouse

        anchors.fill: parent
        z: 0
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton)
                root.middleClicked()
            else if (mouse.button === Qt.RightButton)
                root.rightClicked()
            else
                root.clicked()
        }
        onWheel: wheel => {
            root.scrolled(wheel.angleDelta.y)
        }
    }
}

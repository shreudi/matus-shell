pragma ComponentBehavior: Bound

import "../../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import "../../../Components/Animations/BlobJelly.js" as BlobJelly
import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Bar
import qs.Modules.UnifiedShell

Item {
    id: root

    property var bar: null
    property bool expanded: false
    property real maxWidth: 0
    property real maxHeight: 0
    property var morphCurve: MatusMotion.curveDefaultSpatial

    readonly property bool isIsland: bar && bar.geometry.isDynamicIslandActive
    // Bar edge as geometry Orientation/Edge; MatusConfig fallback covers the null-bar startup edge.
    readonly property int barOrientation: bar && bar.geometry ? bar.geometry.orientation : ((MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right") ? BarGeometry.Orientation.Vertical : BarGeometry.Orientation.Horizontal)
    readonly property int barEdge: bar && bar.geometry ? bar.geometry.edge : ((MatusConfig.bar.position === "bottom" || MatusConfig.bar.position === "right") ? BarGeometry.Edge.End : BarGeometry.Edge.Start)
    // The island hugs the screen's top edge (start-edge horizontal bars and every vertical bar).
    readonly property bool islandAtTop: root.barOrientation === BarGeometry.Orientation.Vertical || root.barEdge === BarGeometry.Edge.Start
    readonly property bool isPill: isIsland && bar.geometry.isDynamicIslandPill
    readonly property bool isNotch: isIsland && bar.geometry.isDynamicIslandNotch
    readonly property real roundedCornerRadius: MatusConfig.bar.island.roundCornerSize
    readonly property real islandRadius: roundedCornerRadius
    readonly property real compactRadius: root.height / 2
    readonly property real effectiveRadius: root.expanded || root.isNotch ? islandRadius : compactRadius
    readonly property int shadowMargin: Theming.shellShadowBlurMax
    // Jelly motion source: the morphing island's height in px (the drop axis).
    readonly property real _islandHeight: root.height > 0 ? root.height : (root.bar && root.bar.dynamicIsland ? root.bar.dynamicIsland.currentHeight : 0)
    readonly property real _revealProgress: root.bar ? root.bar.state.dynamicIslandSilhouetteProgress : 1
    // Free corners flatten into the screen edge as the island retracts (full radius once 30% revealed).
    readonly property real _cornerFlatten: BlobJelly.cornerFlatten(root._revealProgress)
    // Viewport deform from the local spring (independent modes only).
    readonly property var deformMatrix: {
        if (!(root.bar && root.isNotch && MatusConfig.bar.mode !== "connected"))
            return Qt.matrix4x4()
        return notchJelly.matrixFor(root.width, root._islandHeight, true, root.islandAtTop)
    }

    property real _pillSceneX: 0
    property real _pillSceneY: 0
    property real _notchSceneX: 0
    property real _notchSceneY: 0

    function _syncSceneOrigins(): void {
        if (!Theming.liquidGlassActive || !root.visible)
            return
        const content = root.Window.window ? root.Window.window.contentItem : null
        if (!content)
            return
        if (root.isPill) {
            const p = pillShape.mapToItem(content, 0, 0)
            if (Math.abs(p.x - root._pillSceneX) > 0.5)
                root._pillSceneX = p.x
            if (Math.abs(p.y - root._pillSceneY) > 0.5)
                root._pillSceneY = p.y
        } else if (root.isNotch && MatusConfig.bar.mode !== "connected") {
            const n = notchField.mapToItem(content, 0, 0)
            if (Math.abs(n.x - root._notchSceneX) > 0.5)
                root._notchSceneX = n.x
            if (Math.abs(n.y - root._notchSceneY) > 0.5)
                root._notchSceneY = n.y
        }
    }

    anchors.fill: parent

    onVisibleChanged: {
        if (root.visible)
            root._syncSceneOrigins()
    }

    Component.onCompleted: root._syncSceneOrigins()

    Connections {
        function onAfterAnimating() {
            root._syncSceneOrigins()
        }

        target: root.Window.window
        enabled: Theming.liquidGlassActive && root.visible
    }

    // Feed height directly (ungated) so grow reads as opening and shrink as closing.
    MatusJelly {
        id: notchJelly

        source: root._islandHeight
        gain: 0.012
    }

    // Fixed max-bounding-box shadow host with morphing pill centered inside.
    Item {
        id: shadowHost

        visible: root.visible && root.isPill
        width: Math.max(root.width, root.maxWidth) + 2 * (root.shadowMargin + root.roundedCornerRadius)
        height: Math.max(root.height, root.maxHeight) + 2 * root.shadowMargin
        anchors.centerIn: parent

        // Pill mode: group-opacity FBO flattens opaque fill + shadow (bypassed in Liquid Glass mode)
        Item {
            id: pillGroup

            visible: root.isPill
            anchors.fill: parent
            opacity: (!Theming.liquidGlassActive && MatusConfig.bar.island.transparent) ? Theming.shellSurfaceOpacity : 1.0
            layer.enabled: visible && !Theming.liquidGlassActive && MatusConfig.bar.island.transparent && Theming.shellSurfaceOpacity < 0.999

            Rectangle {
                id: pillShape

                anchors.centerIn: parent
                width: root.width > 0 ? root.width : (root.bar && root.bar.dynamicIsland ? root.bar.dynamicIsland.currentWidth : 0)
                height: root.height > 0 ? root.height : (root.bar && root.bar.dynamicIsland ? root.bar.dynamicIsland.currentHeight : 0)
                radius: root.effectiveRadius
                color: Theming.liquidGlassActive ? "transparent" : Theming.surface

                MatusShellShadow {
                    active: root.isPill
                }

                MatusLiquidGlass {
                    anchors.fill: parent
                    visible: Theming.liquidGlassActive && root.isPill
                    radius: pillShape.radius
                    screenX: root._pillSceneX
                    screenY: root._pillSceneY
                }

                Behavior on radius {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }
            }
        }

        // Crisp border painted outside the group-opacity FBO for pill mode
        Rectangle {
            anchors.centerIn: parent
            visible: root.isPill && Theming.shellBorderEnabled && !Theming.liquidGlassActive
            width: pillShape.width
            height: pillShape.height
            radius: pillShape.radius
            color: "transparent"
            border.width: Theming.shellBorderWidth
            border.color: Theming.shellBorderColor
        }
    }

    // Independent notch anchored flush to its screen edge so islandEdge stays offscreen
    // (excluded from shadowUnited in blobfield.frag, matching DrawerBackground).
    BlobField {
        id: notchField

        visible: root.visible && root.isNotch && MatusConfig.bar.mode !== "connected"
        width: Math.max(root.width, root.maxWidth) + 2 * (root.shadowMargin + root.roundedCornerRadius)
        height: Math.max(root.height, root.maxHeight) + root.shadowMargin
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.islandAtTop ? 0 : (parent.height - height)
        tint: Theming.surface
        floatTint: Theming.surface
        opacity: (!Theming.liquidGlassActive && MatusConfig.bar.island.transparent) ? Theming.shellSurfaceOpacity : 1.0
        layer.enabled: visible && !Theming.liquidGlassActive && MatusConfig.bar.island.transparent && Theming.shellSurfaceOpacity < 0.999
        shadowEnabled: MatusConfig.appearance.shadows.enabled
        shadowRadius: Theming.shellShadowBlurMax
        shadowColor: Theming.shellShadowColor
        shadowOpacity: Theming.shellShadowOpacity
        borderWidth: Theming.liquidGlassActive ? 0 : Theming.shellBorderWidth
        borderColor: Theming.shellBorderBaseColor
        borderOpacity: Theming.liquidGlassActive ? 0 : (MatusConfig.bar.island.transparent ? Theming.shellBorderLayerOpacity : Theming.shellBorderOpacity)
        liquidGlass: Theming.liquidGlassActive
        sceneOrigin: Qt.point(root._notchSceneX, root._notchSceneY)
        smoothing: 14
        shapes: {
            const islandWidth = root.width > 0 ? root.width : (root.bar && root.bar.dynamicIsland ? root.bar.dynamicIsland.currentWidth : 0)
            const islandHeight = root._islandHeight
            if (islandWidth <= 0 || islandHeight <= 0)
                return []
            const radius = root.roundedCornerRadius
            const edgeGuard = 2
            const x = (notchField.width - islandWidth) / 2
            const y = root.islandAtTop ? 0 : (notchField.height - islandHeight)
            const corners = BlobFieldShapes.edgeCorners(BlobFieldShapes.Horizontal, root.islandAtTop, root.effectiveRadius * root._cornerFlatten)
            const body = notchJelly.rectFor(Qt.rect(x, y, islandWidth, islandHeight), true, root.islandAtTop)
            const shapes = [BlobFieldShapes.bodyShape("island", body, corners, {
                    joins: "islandEdge",
                    fuse: radius,
                    material: 1
                })]
            if (radius > 0)
                shapes.push(BlobFieldShapes.edgeShape("islandEdge", Qt.rect(x - radius, root.islandAtTop ? -radius - edgeGuard : notchField.height + edgeGuard, islandWidth + 2 * radius, radius), 1))
            return shapes
        }
    }
}

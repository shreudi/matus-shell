pragma ComponentBehavior: Bound

import "../../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import "../../../Components/Animations/BlobJelly.js" as BlobJelly
import QtQuick
import qs.Core
import qs.Components.Visual
import qs.Modules.Bar

Item {
    id: root

    property bool hasBar: false
    property bool frameActive: false

    // Active-axis motion extent + anchor section id for bar-anchored popouts,
    // consumed by BarFieldShapes so the source section bounces on close.
    readonly property var barMotion: coupling
    readonly property real topRevealProgress: {
        let maxP = 0
        for (let i = 0; i < root._overlays.length; i++) {
            const p = root._overlays[i]
            if (p && p.isEdgeAnchored === true && p.contentSpatialProgress > maxP)
                maxP = p.contentSpatialProgress
        }
        return Math.max(0, Math.min(1, maxP))
    }
    // Connected popouts feed the unified blob field; float popouts use cards below.
    readonly property var fieldFeed: ({
            shapes: root._buildShapes(),
            dents: MatusOverlays.collectOverlayDents(root.frameActive ? root._overlays : root._barOverlays),
            shapeDent: root._shapeDent(),
            deforms: ({})
        })

    readonly property var _overlays: root.hasBar ? MatusOverlays.visibleOverlaysWhere(o => o.isPopout === true) : []
    readonly property var _barOverlays: root._overlays.filter(o => o.isEdgeAnchored !== true)
    readonly property var _focusPopout: MatusOverlays.focusOverlay(root._barOverlays)
    readonly property bool _barConnected: MatusConfig.bar.mode === "connected"
    readonly property real _acrossWidth: root._focusPopout ? root._focusPopout.acrossExtentFor(root._focusPopout.popupWidth) : 0
    readonly property real _acrossHeight: root._focusPopout ? root._focusPopout.acrossExtentFor(root._focusPopout.contentHeight) : 0

    function _motionAnchor(p: var): string {
        if (p.bar && p.bar.geometry && p.bar.geometry.isFloatFree) {
            const section = p.effectiveAnchorWidget ? p.bar.getSectionForWidgetItem(p.effectiveAnchorWidget) : p.effectiveAnchorSection
            return section === "left" ? "barLeft" : section === "right" ? "barRight" : "barMiddle"
        }
        return p.isLeft ? "barLeft" : p.isRight ? "barRight" : "barMiddle"
    }

    function _buildBarShape(p: var, index: int, material: int): var {
        const orientation = p.isSideOpen ? BlobFieldShapes.Vertical : BlobFieldShapes.Horizontal
        const edge = p.growthEdge
        const filletSize = p.roundedCornerRadius
        const corners = BlobFieldShapes.edgeCorners(orientation, edge === BarGeometry.Edge.Start, filletSize)
        // Hugging popouts keep their docked-edge corners at 0.
        if (p.isHugging) {
            if (p.isSideOpen) {
                if (p.isDockedTop)
                    corners[edge === BarGeometry.Edge.Start ? "tr" : "tl"] = 0
                if (p.isDockedBottom)
                    corners[edge === BarGeometry.Edge.Start ? "br" : "bl"] = 0
            } else {
                if (p.isLeft)
                    corners[edge === BarGeometry.Edge.Start ? "bl" : "tl"] = 0
                if (p.isRight)
                    corners[edge === BarGeometry.Edge.Start ? "br" : "tr"] = 0
            }
        }
        const acrossWidth = p.acrossExtentFor(p.popupWidth)
        const acrossHeight = p.acrossExtentFor(p.contentHeight)
        const flareLeft = orientation === BlobFieldShapes.Horizontal && (p.isRight || p.doubleRoundedCorners)
        const flareRight = orientation === BlobFieldShapes.Horizontal && (p.isLeft || p.doubleRoundedCorners)
        const flareTop = orientation === BlobFieldShapes.Vertical && (p.isDockedBottom || p.doubleRoundedCorners)
        const flareBottom = orientation === BlobFieldShapes.Vertical && (p.isDockedTop || p.doubleRoundedCorners)
        const bodyX = orientation === BlobFieldShapes.Vertical ? (edge === BarGeometry.Edge.Start ? 0 : Math.max(0, p.bgWidth - acrossWidth)) : (flareLeft ? filletSize : 0)
        const bodyY = orientation === BlobFieldShapes.Vertical ? (flareTop ? filletSize : 0) : (edge === BarGeometry.Edge.End ? Math.max(0, p.bgHeight - acrossHeight) : 0)
        const bodyWidth = orientation === BlobFieldShapes.Vertical ? acrossWidth : (p.bgWidth - bodyX - (flareRight ? filletSize : 0))
        const bodyHeight = orientation === BlobFieldShapes.Vertical ? Math.max(0, p.bgHeight - bodyY - (flareBottom ? filletSize : 0)) : acrossHeight
        const fuseScale = BlobJelly.fuseScale(Math.min(bodyWidth, bodyHeight), filletSize)
        const body = BlobJelly.rectFor(Qt.rect(p.bgX + bodyX, p.bgY + bodyY, Math.max(0, bodyWidth), Math.max(0, bodyHeight)), orientation === BlobFieldShapes.Horizontal, p.stretch, edge === BarGeometry.Edge.Start, p.compressJelly, p.jellyCrossPin)
        // Melt into the bar section it grew from; frame is the fallback.
        const joins = p.isLeft ? ["barLeft", "frame"] : p.isRight ? ["barRight", "frame"] : ["barMiddle", "frame"]
        return BlobFieldShapes.bodyShape("popout-" + index, body, corners, {
            joins: joins,
            fuse: filletSize * fuseScale,
            material: material
        })
    }

    function _buildTopShape(p: var, index: int, material: int): var {
        const across = p.acrossExtentFor(p.contentHeight)
        if (across <= 0)
            return null
        const fillet = p.roundedCornerRadius
        // Body footprint is the popup itself; connectionPadding only gives the flares room.
        const bodyX = p.bgX + (p.doubleRoundedCorners ? fillet : 0)
        const bodyY = root.frameActive ? p.bgY : 0
        const bodyWidth = p.popupWidth
        const bodyAcross = across + (root.frameActive ? 0 : p.bgY)
        const fuseScale = BlobJelly.fuseScale(Math.min(bodyWidth, bodyAcross), fillet)
        const body = BlobJelly.rectFor(Qt.rect(bodyX, bodyY, bodyWidth, bodyAcross), true, p.stretch, true, p.compressJelly)
        return BlobFieldShapes.bodyShape("popoutTop-" + index, body, BlobFieldShapes.edgeCorners(BlobFieldShapes.Horizontal, true, fillet), {
            joins: root.frameActive ? "frame" : "popoutTopEdge",
            fuse: fillet * fuseScale,
            material: material
        })
    }

    function _buildShapes(): var {
        const list = root._overlays
        if (list.length === 0)
            return []
        const shapes = []
        const material = root._barConnected ? 0 : 1
        let addedTopEdge = false
        for (let i = 0; i < list.length; i++) {
            const p = list[i]
            if (!p || !p.isConnected)
                continue
            if (p.isEdgeAnchored === true) {
                const topShape = root._buildTopShape(p, i, material)
                if (!topShape)
                    continue
                shapes.push(topShape)
                if (!root.frameActive && !addedTopEdge) {
                    addedTopEdge = true
                    const fillet = p.roundedCornerRadius
                    const winW = p.bar && p.bar.geometry ? p.bar.geometry.windowWidth : 0
                    shapes.push(BlobFieldShapes.edgeShape("popoutTopEdge", Qt.rect(-fillet, -fillet, winW + 2 * fillet, fillet), material))
                }
            } else {
                shapes.push(root._buildBarShape(p, i, material))
            }
        }
        return shapes
    }

    function _shapeDent(): var {
        const p = root._focusPopout
        const dent = p ? p.dent : null
        const geometry = p && p.bar ? p.bar.geometry : null
        if (!dent || !geometry || (!geometry.isFloatFree && !geometry.isWaterdrop))
            return null
        const acrossRadius = geometry.isFloatFree ? geometry.thickness : dent.radius
        return ({
                x: dent.x,
                y: dent.y,
                radiusX: p.isSideOpen ? acrossRadius : dent.radius,
                radiusY: p.isSideOpen ? dent.radius : acrossRadius,
                depth: dent.depth,
                target: "barMiddle"
            })
    }

    visible: root._overlays.length > 0
    anchors.fill: parent

    QtObject {
        id: coupling

        property real across: root._focusPopout ? (root._focusPopout.isSideOpen ? root._acrossWidth : root._acrossHeight) : 0
        property string anchor: root._focusPopout ? root._motionAnchor(root._focusPopout) : ""
        property bool compress: root._focusPopout ? root._focusPopout.compressJelly : false
    }

    // Floating-mode cards
    Repeater {
        model: root._overlays

        delegate: Rectangle {
            id: floatPopoutCard

            required property var modelData

            visible: modelData !== null && !modelData.isConnected && (modelData.isOpen || modelData.contentSpatialProgress > 0)
            x: modelData.bgX
            y: modelData.bgY
            width: modelData.bgWidth
            height: modelData.bgHeight
            radius: Theming.radiusLg
            color: Theming.liquidGlassActive ? "transparent" : Theming.surface
            border.width: Theming.liquidGlassActive ? 0 : Theming.shellBorderWidth
            border.color: Theming.shellBorderLayerColor

            transform: Translate {
                x: floatPopoutCard.modelData.floatOffsetX
                y: floatPopoutCard.modelData.floatOffsetY
            }

            MatusShellShadow {}

            MatusLiquidGlass {
                anchors.fill: parent
                visible: Theming.liquidGlassActive
                radius: floatPopoutCard.radius
                screenX: floatPopoutCard.x + floatPopoutCard.modelData.floatOffsetX
                screenY: floatPopoutCard.y + floatPopoutCard.modelData.floatOffsetY
            }
        }
    }
}

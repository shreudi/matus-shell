pragma ComponentBehavior: Bound

import "../../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import "../../../Components/Animations/BlobJelly.js" as BlobJelly
import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Modules.Bar

Item {
    id: root

    property var bar: null
    property bool hasBar: false
    property bool frameActive: false
    // Connected popout motion descriptor ({ across, anchor, compress }).
    property var popoutMotion: null

    readonly property var shapes: {
        if (!root.hasBar || !root.bar || !root.bar.geometry)
            return []
        if (root.bar.geometry.isWaterdrop)
            return [root._waterdropShape()]
        if (root.bar.geometry.isConnectedIsolated)
            return root._isolatedShapes()
        return []
    }

    // Close slap dent on the frame band under the bar (waterdrop/hugging only).
    readonly property var dent: jellyMiddle.dent

    // Deform matrices for BarContent sections, wired by ShellWindow.
    readonly property var leftDeformMatrix: root._sectionBindingMatrix("barLeft")
    readonly property var middleDeformMatrix: root._sectionBindingMatrix("barMiddle")
    readonly property var rightDeformMatrix: root._sectionBindingMatrix("barRight")

    readonly property real _cornerSize: MatusConfig.bar.roundCornerSize
    readonly property bool _isStartEdge: bar && bar.geometry ? bar.geometry.edge === BarGeometry.Edge.Start : true
    readonly property real _windowAlong: bar && bar.geometry ? (bar.geometry.isVertical ? bar.geometry.windowHeight : bar.geometry.windowWidth) : 0
    readonly property real _windowAcross: bar && bar.geometry ? (bar.geometry.isVertical ? bar.geometry.windowWidth : bar.geometry.windowHeight) : 0
    readonly property var _offsetDelta: bar && bar.geometry ? bar.geometry.offsetDelta(bar.state.alongOffset, 0) : Qt.rect(0, 0, 0, 0)

    // Shared along-axis layout for shapes and dent junctions.
    readonly property var _specs: {
        if (!root.bar || !root.bar.geometry)
            return []
        const bar = root.bar
        const g = bar.geometry
        if (g.isWaterdrop)
            return [
                {
                    id: "barMiddle",
                    alongPos: (root._windowAlong - (g.length + 2)) / 2,
                    alongSize: g.length + 2
                }
            ]
        const sideMargin = g.frameInset + g.sectionIslandSideMargin
        return [
            {
                id: "barLeft",
                alongPos: sideMargin,
                alongSize: bar.leftSectionAlongSize,
                exists: bar.hasLeftSection
            },
            {
                id: "barMiddle",
                alongPos: (root._windowAlong - bar.middleSectionAlongSize) / 2,
                alongSize: bar.middleSectionAlongSize,
                // hasMiddleSection is already island-gated in BarContent
                exists: bar.hasMiddleSection
            },
            {
                id: "barRight",
                alongPos: root._windowAlong - bar.rightSectionAlongSize - sideMargin,
                alongSize: bar.rightSectionAlongSize,
                exists: bar.hasRightSection
            }
        ]
    }

    // Open uses front-loaded jellyExtent; close recedes immediately so the slap hits the bare band.
    function _acrossExtent(g) {
        const progress = bar.state.revealProgress
        return bar.state.barReveal ? BlobJelly.jellyExtent(g.thickness, root._cornerSize, progress) : g.thickness * Math.max(0, progress)
    }

    function _extentSource() {
        if (!root.hasBar || !root.bar || !root.bar.geometry)
            return 0
        return root._acrossExtent(root.bar.geometry)
    }

    function _sectionSource(id) {
        if (!root.hasBar || !root.bar || !root.bar.geometry)
            return 0
        // Bar springs run hot, so popout close only nudges the anchored section.
        return root._extentSource() + (root.popoutMotion?.anchor === id ? root.popoutMotion.across * 0.01 : 0)
    }

    function _springFor(id) {
        return id === "barLeft" ? jellyLeft : id === "barRight" ? jellyRight : jellyMiddle
    }

    function _sectionBindingMatrix(id) {
        if (!root.bar || !root.bar.geometry)
            return Qt.matrix4x4()
        const g = root.bar.geometry
        if (!g.isWaterdrop && !g.isHugging && !g.isFloatFree)
            return Qt.matrix4x4()
        return root._sectionDeformMatrix(id, g)
    }

    function _sectionDeformMatrix(id, g) {
        if (root.popoutMotion?.anchor !== id)
            return Qt.matrix4x4()

        const specs = root._specs
        for (let i = 0; i < specs.length; i++) {
            const spec = specs[i]
            if (spec.id !== id || spec.exists === false || spec.alongSize <= 0)
                continue
            const width = g.isVertical ? g.thickness : spec.alongSize
            const height = g.isVertical ? spec.alongSize : g.thickness
            return root._springFor(id).matrixFor(width, height, !g.isVertical, root._isStartEdge, root.popoutMotion?.compress !== false)
        }
        return Qt.matrix4x4()
    }

    // Bezel-side corners stay 0 (flush in the frame band), the free edge rounds.
    function _corners(geometry) {
        return BlobFieldShapes.edgeCorners(geometry.orientation, geometry.edge === BarGeometry.Edge.Start, root._cornerSize)
    }

    // Bezel-side corners stay 0 when welded into the frame band.
    function _isolatedCorners(geometry, id) {
        const corners = root._corners(geometry)
        if (!root.frameActive)
            return corners
        if (geometry.isVertical) {
            if (geometry.edge === BarGeometry.Edge.Start) {
                if (id === "barLeft")
                    corners.tr = 0
                else if (id === "barRight")
                    corners.br = 0
            } else {
                if (id === "barLeft")
                    corners.tl = 0
                else if (id === "barRight")
                    corners.bl = 0
            }
            return corners
        }
        if (geometry.edge === BarGeometry.Edge.Start) {
            if (id === "barLeft")
                corners.bl = 0
            else if (id === "barRight")
                corners.br = 0
        } else {
            if (id === "barLeft")
                corners.tl = 0
            else if (id === "barRight")
                corners.tr = 0
        }
        return corners
    }

    function _sectionBody(s, across, g) {
        const rect = g.project({
            alongPos: s.alongPos,
            acrossPos: root._isStartEdge ? 0 : (root._windowAcross - across),
            alongSize: s.alongSize,
            acrossSize: across
        })
        return Qt.rect(rect.x + root._offsetDelta.x, rect.y + root._offsetDelta.y, rect.width, rect.height)
    }

    // Centered pill grown from the bezel with deep fuse for waterdrop flare.
    function _waterdropShape() {
        const bar = root.bar
        const g = bar.geometry
        const across = root._acrossExtent(g)
        const fuse = root._cornerSize * 2
        const fuseScale = BlobJelly.fuseScale(across, fuse)
        const body = pillJelly.rectFor(root._sectionBody(root._specs[0], across, g), !g.isVertical, root._isStartEdge, true)
        return BlobFieldShapes.bodyShape("barMiddle", body, root._corners(g), {
            joins: "frame",
            fuse: fuse * fuseScale
        })
    }

    function _isolatedShapes() {
        const bar = root.bar
        const g = bar.geometry
        const across = BlobJelly.jellyExtent(g.thickness, root._cornerSize + 2, bar.state.revealProgress)
        const fuseScale = BlobJelly.fuseScale(across, root._cornerSize)
        const shapes = []
        const specs = root._specs
        for (let i = 0; i < specs.length; i++) {
            const s = specs[i]
            if (!s.exists || s.alongSize <= 0)
                continue
            const body = root._sectionBody(s, across, g)
            shapes.push(BlobFieldShapes.bodyShape(s.id, body, root._isolatedCorners(g, s.id), {
                joins: "frame",
                fuse: root._cornerSize * fuseScale
            }))
        }
        return shapes
    }

    // Hot slap springs; stay at rest until a close slap wobbles the owning section.
    MatusJellySurface {
        id: jellyLeft

        source: root._sectionSource("barLeft")
        blobSlap: true
    }

    MatusJellySurface {
        id: jellyMiddle

        source: root._sectionSource("barMiddle")
        blobSlap: true
        dentEnabled: {
            if (!root.frameActive || !root.bar || !root.bar.geometry || root.popoutMotion?.anchor || root.bar.state.barReveal || root.bar.state.revealProgress > BlobJelly.closeSlapGate)
                return false
            return root.bar.geometry.isWaterdrop || root.bar.geometry.isHugging
        }
        dentX: {
            if (!root.bar || !root.bar.geometry)
                return 0
            const g = root.bar.geometry
            return (!g.isVertical ? root._windowAlong / 2 : (root._isStartEdge ? 0 : root._windowAcross)) + root._offsetDelta.x
        }
        dentY: {
            if (!root.bar || !root.bar.geometry)
                return 0
            const g = root.bar.geometry
            return (!g.isVertical ? (root._isStartEdge ? 0 : root._windowAcross) : root._windowAlong / 2) + root._offsetDelta.y
        }
        dentReach: root.bar && root.bar.geometry ? (root.bar.geometry.isWaterdrop ? (root.bar.geometry.length + 2) / 2 : root._windowAlong / 2) : 0
    }

    MatusJellySurface {
        id: jellyRight

        source: root._sectionSource("barRight")
        blobSlap: true
    }

    // Waterdrop pill blob spring (extent only, no popout coupling).
    MatusNotchJelly {
        id: pillJelly

        source: root._extentSource()
    }
}

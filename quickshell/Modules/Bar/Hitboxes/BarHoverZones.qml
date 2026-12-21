pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Modules.Bar

Item {
    id: root

    property var geometry: null
    property var state: null
    property var contentArea: null
    property var dynamicIsland: null

    property alias topHitbox: topHoverArea
    property alias bottomHitbox: bottomHoverArea
    property alias dynamicIslandBridgeHitbox: dynamicIslandHoverBridge
    property alias dynamicIslandEdgeHitbox: dynamicIslandEdgeHoverArea
    property alias dashboardTopHitbox: dashboardTopHoverArea

    // Null while inactive so ShellMask omits each region.
    readonly property Item topMaskItem: root.state.hoverZoneActive && MatusOverlays.activePopups === 0 ? topHoverArea : null
    readonly property Item bottomMaskItem: root.state.hoverZoneActive && root.state.barReveal && MatusOverlays.activePopups === 0 ? bottomHoverArea : null
    readonly property Item dynamicIslandBridgeMaskItem: root.state.hoverZoneActive && root.state.barReveal && MatusOverlays.activePopups === 0 && !root.geometry.isVertical ? dynamicIslandHoverBridge : null
    readonly property Item dynamicIslandEdgeMaskItem: root.state.dynamicIslandHoverZoneActive && root.geometry.isVertical && root.geometry.isDynamicIslandActive && MatusOverlays.activePopups === 0 ? dynamicIslandEdgeHoverArea : null
    readonly property Item dashboardTopMaskItem: root.geometry.isVertical && !root.geometry.isDynamicIslandActive && !root.state.fullscreen && !MatusLockService.locked && !MatusLockService.lockPending && !MatusEditMode.presented && MatusOverlays.activePopups === 0 ? dashboardTopHoverArea : null

    readonly property bool topHovered: topHoverZone.hovered
    readonly property bool bottomHovered: bottomHoverZone.hovered
    readonly property bool dynamicIslandBridgeHovered: dynamicIslandBridgeHoverZone.hovered
    readonly property bool dynamicIslandTopHovered: dynamicIslandTopHoverZone.hovered
    readonly property bool dashboardTopHovered: dashboardTopHoverZone.hovered
    // 879 is the DashHome width proxy this centered top strip must match.
    readonly property real topEdgeHoverWidth: Math.round(879 * Theming.paddingMultiplier)

    anchors.fill: parent

    // Publish the dashboard hover flag to BarState, which owns the overlay toggle.
    Binding {
        target: root.state
        property: "dashboardTopHovered"
        value: root.dashboardTopHovered
    }

    // Edge hover zone triggering auto-hide reveal without overlapping contentArea.
    Item {
        id: topHoverArea

        // On vertical bars start below the top-centered island/dashboard strip.
        readonly property real topStripHeight: root.geometry.isDynamicIslandActive ? dynamicIslandEdgeHoverArea.height : dashboardTopHoverArea.height
        readonly property real edgeGap: (root.geometry.mergedWithFrame ? 0 : root.geometry.frameInset) + (root.state.barReveal ? (root.geometry.edge === BarGeometry.Edge.Start ? root.geometry.padStart : root.geometry.padEnd) : 0) + Math.floor(Theming.barPadding / 2)
        readonly property real alongPos: root.geometry.isVertical ? topStripHeight : 0
        readonly property real alongSize: root.geometry.isVertical ? (root.geometry.windowHeight - alongPos) : root.geometry.windowWidth
        readonly property real acrossPos: root.geometry.edge === BarGeometry.Edge.Start ? 0 : ((root.geometry.isVertical ? root.geometry.windowWidth : root.geometry.windowHeight) - edgeGap)
        readonly property var hoverRect: root.geometry.project({
            alongPos: alongPos,
            acrossPos: acrossPos,
            alongSize: alongSize,
            acrossSize: edgeGap
        })

        visible: root.state.hoverZoneActive
        z: 9999
        x: hoverRect.x
        y: hoverRect.y
        width: hoverRect.width
        height: hoverRect.height

        HoverHandler {
            id: topHoverZone
        }
    }

    // Buffer zone adjacent to contentArea so auto-hide doesn't collapse off buttons.
    Item {
        id: bottomHoverArea

        readonly property real contentAcrossPos: root.geometry.isVertical ? root.contentArea.x : root.contentArea.y
        readonly property real contentAcrossSize: root.geometry.isVertical ? root.contentArea.width : root.contentArea.height
        readonly property real bufferAcrossPos: root.geometry.edge === BarGeometry.Edge.Start ? contentAcrossPos + contentAcrossSize : contentAcrossPos - Theming.barHeight
        readonly property var bufferRect: root.geometry.project({
            alongPos: 0,
            acrossPos: bufferAcrossPos,
            alongSize: root.geometry.isVertical ? root.geometry.windowHeight : root.geometry.windowWidth,
            acrossSize: Theming.barHeight
        })

        visible: root.state.hoverZoneActive && root.state.barReveal
        z: 9999
        x: bufferRect.x
        y: bufferRect.y
        width: bufferRect.width
        height: bufferRect.height

        HoverHandler {
            id: bottomHoverZone
        }
    }

    // Bridge between bar row and floating island so reveal survives crossing the gap.
    Item {
        id: dynamicIslandHoverBridge

        readonly property real dynamicIslandTopAbs: root.geometry.edge === BarGeometry.Edge.Start ? (root.geometry.dynamicIslandPad + Math.floor(Theming.barPadding / 2) + Math.round((Theming.barHeight - Theming.islandHeight) / 2)) : (root.geometry.windowHeight - (root.geometry.dynamicIslandPad + Math.floor(Theming.barPadding / 2) + Math.round((Theming.barHeight - Theming.islandHeight) / 2) + Theming.islandHeight))
        readonly property real dynamicIslandBottomAbs: root.geometry.edge === BarGeometry.Edge.Start ? (dynamicIslandTopAbs + Theming.islandHeight) : (root.geometry.windowHeight - (root.geometry.dynamicIslandPad + Math.floor(Theming.barPadding / 2) + Math.round((Theming.barHeight - Theming.islandHeight) / 2)))
        readonly property real bridgeAcrossPos: root.geometry.edge === BarGeometry.Edge.Start ? (root.contentArea.y + root.contentArea.height + Theming.barHeight) : dynamicIslandBottomAbs
        readonly property real bridgeAcrossSize: root.geometry.edge === BarGeometry.Edge.Start ? Math.max(0, dynamicIslandTopAbs - bridgeAcrossPos) : Math.max(0, (root.contentArea.y - Theming.barHeight) - dynamicIslandBottomAbs)
        readonly property var bridgeRect: root.geometry.project({
            alongPos: 0,
            acrossPos: bridgeAcrossPos,
            alongSize: root.geometry.windowWidth,
            acrossSize: bridgeAcrossSize
        })

        visible: root.state.hoverZoneActive && root.state.barReveal && root.geometry.isDynamicIslandPill && !root.geometry.isVertical
        z: 9999
        x: bridgeRect.x
        y: bridgeRect.y
        width: bridgeRect.width
        height: bridgeRect.height

        HoverHandler {
            id: dynamicIslandBridgeHoverZone
        }
    }

    // Top-edge trigger for vertical island; grows on reveal for hover forgiveness.
    Item {
        id: dynamicIslandEdgeHoverArea

        readonly property real stripAlongSize: (root.geometry.mergedWithFrame ? 0 : root.geometry.frameInset) + root.geometry.padAlong + (root.state.dynamicIslandReveal ? (root.dynamicIsland ? root.dynamicIsland.compactHeight : Theming.islandHeight) + Math.round(6 * Theming.paddingMultiplier) : Math.round(6 * Theming.paddingMultiplier))
        readonly property real stripAcrossSize: Math.min(root.geometry.windowWidth, root.topEdgeHoverWidth)
        readonly property var stripRect: root.geometry.project({
            alongPos: 0,
            acrossPos: (root.geometry.windowWidth - stripAcrossSize) / 2,
            alongSize: stripAlongSize,
            acrossSize: stripAcrossSize
        })

        visible: root.state.dynamicIslandHoverZoneActive && root.geometry.isVertical && root.geometry.isDynamicIslandActive
        z: 9999
        x: stripRect.x
        y: stripRect.y
        width: stripRect.width
        height: stripRect.height

        HoverHandler {
            id: dynamicIslandTopHoverZone
        }
    }

    // Vertical top-edge strip opening the dashboard popout (no dynamic island).
    Item {
        id: dashboardTopHoverArea

        readonly property real stripAlongSize: (root.geometry.mergedWithFrame ? 0 : root.geometry.frameInset) + Math.round(6 * Theming.paddingMultiplier)
        readonly property real stripAcrossSize: Math.min(root.geometry.windowWidth, root.topEdgeHoverWidth)
        readonly property var stripRect: root.geometry.project({
            alongPos: 0,
            acrossPos: (root.geometry.windowWidth - stripAcrossSize) / 2,
            alongSize: stripAlongSize,
            acrossSize: stripAcrossSize
        })

        visible: root.geometry.isVertical && !root.geometry.isDynamicIslandActive && !root.state.fullscreen && !MatusLockService.locked && !MatusLockService.lockPending && !MatusEditMode.presented
        z: 9999
        x: stripRect.x
        y: stripRect.y
        width: stripRect.width
        height: stripRect.height

        HoverHandler {
            id: dashboardTopHoverZone
        }
    }
}

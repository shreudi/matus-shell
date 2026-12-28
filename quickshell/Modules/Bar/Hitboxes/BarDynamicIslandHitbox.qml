pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Bar

Item {
    id: root

    property var geometry: null
    property var state: null
    property var contentArea: null
    property var dynamicIsland: null
    property bool expanded: false

    property alias hitbox: dynamicIslandHitbox
    property alias outsideCatcher: islandOutsideClickCatcher
    readonly property var hitboxRect: dynamicIslandHitbox.hitboxRect
    readonly property var offsetDelta: dynamicIslandHitbox.offsetDelta

    readonly property bool _islandRevealed: root.geometry.isDynamicIslandActive && (!(root.geometry.isVertical ? root.state.dynamicIslandEffectiveAutoHide : root.state.effectiveAutoHide) || (root.geometry.isVertical ? root.state.dynamicIslandReveal : root.state.barReveal))
    readonly property var _bubbleRail: root.dynamicIsland ? root.dynamicIsland.bubbleRail : null
    readonly property bool _bubblesActive: root._islandRevealed && root._bubbleRail !== null && root._bubbleRail.bubblesEnabled

    // Null while inactive so ShellMask omits the region.
    readonly property Item hitboxMaskItem: root._islandRevealed ? dynamicIslandHitbox : null
    readonly property Item outsideCatcherMaskItem: root.geometry.isDynamicIslandActive && root.expanded ? islandOutsideClickCatcher : null
    readonly property Item leftBubblesMaskItem: root._bubblesActive && root._bubbleRail.leftStripWidth > 0 ? leftBubblesHitbox : null
    readonly property Item rightBubblesMaskItem: root._bubblesActive && root._bubbleRail.rightStripWidth > 0 ? rightBubblesHitbox : null

    anchors.fill: parent

    // Fullscreen click-outside catcher for Dynamic Island
    MouseArea {
        id: islandOutsideClickCatcher

        anchors.fill: parent
        visible: root.geometry.isDynamicIslandActive && root.expanded
        z: 1
        onClicked: {
            if (root.dynamicIsland)
                root.dynamicIsland.close()
        }
    }

    Item {
        id: dynamicIslandHitbox

        readonly property real dynamicIslandWidth: root.dynamicIsland ? (root.dynamicIsland.width > 0 ? root.dynamicIsland.width : root.dynamicIsland.currentWidth) : 0
        readonly property real dynamicIslandHeight: root.dynamicIsland ? (root.dynamicIsland.height > 0 ? root.dynamicIsland.height : root.dynamicIsland.currentHeight) : 0
        readonly property real dynamicIslandNudgeY: root.dynamicIsland ? root.dynamicIsland.hoverNudgeY : 0
        readonly property real dynamicIslandAlongPos: root.geometry.isVertical ? ((root.geometry.isDynamicIslandNotch ? 0 : root.geometry.padAlong) + dynamicIslandNudgeY) : ((root.geometry.windowWidth - dynamicIslandWidth) / 2)
        readonly property real dynamicIslandAcrossPos: root.geometry.isVertical ? ((root.geometry.windowWidth - dynamicIslandWidth) / 2) : (root.geometry.edge === BarGeometry.Edge.Start ? ((root.geometry.isDynamicIslandNotch ? 0 : (root.geometry.dynamicIslandPad + Math.floor(Theming.barPadding / 2) + Math.round((root.contentArea.height - (root.dynamicIsland ? root.dynamicIsland.compactHeight : Theming.islandHeight)) / 2))) + dynamicIslandNudgeY) : (root.geometry.windowHeight - dynamicIslandHeight - (root.geometry.isDynamicIslandNotch ? 0 : (root.geometry.dynamicIslandPad + Math.floor(Theming.barPadding / 2) + Math.round((root.contentArea.height - (root.dynamicIsland ? root.dynamicIsland.compactHeight : Theming.islandHeight)) / 2))) + dynamicIslandNudgeY))
        readonly property var hitboxRect: root.geometry.project({
            alongPos: dynamicIslandAlongPos,
            acrossPos: dynamicIslandAcrossPos,
            alongSize: root.geometry.isVertical ? dynamicIslandHeight : dynamicIslandWidth,
            acrossSize: root.geometry.isVertical ? dynamicIslandWidth : dynamicIslandHeight
        })
        readonly property real alongOffset: root.geometry.isVertical ? (root.state.alongOffset + root.state.dynamicIslandRevealTranslateY) : root.state.alongOffset
        readonly property real acrossOffset: root.geometry.isVertical ? 0 : root.state.dynamicIslandRevealTranslateY
        readonly property var offsetDelta: root.geometry.offsetDelta(alongOffset, acrossOffset)

        visible: root.geometry.isDynamicIslandActive
        // Bake offset into x/y (not Translate) so Quickshell's mask Region rebuilds.
        x: hitboxRect.x + offsetDelta.x
        y: hitboxRect.y + offsetDelta.y
        width: hitboxRect.width
        height: hitboxRect.height
    }

    Item {
        id: leftBubblesHitbox

        readonly property real clearance: root._bubbleRail ? root._bubbleRail.effectiveClearance : 0
        readonly property real stripWidth: root._bubbleRail ? root._bubbleRail.leftStripWidth : 0
        readonly property real bubbleY: root._bubbleRail ? root._bubbleRail.effectiveY : 0

        visible: root._bubblesActive && stripWidth > 0
        x: dynamicIslandHitbox.hitboxRect.x + dynamicIslandHitbox.offsetDelta.x - clearance - stripWidth
        y: dynamicIslandHitbox.hitboxRect.y + bubbleY + dynamicIslandHitbox.offsetDelta.y
        width: stripWidth
        height: root._bubbleRail ? root._bubbleRail.diameter : 0
    }

    Item {
        id: rightBubblesHitbox

        readonly property real clearance: root._bubbleRail ? root._bubbleRail.effectiveClearance : 0
        readonly property real stripWidth: root._bubbleRail ? root._bubbleRail.rightStripWidth : 0
        readonly property real bubbleY: root._bubbleRail ? root._bubbleRail.effectiveY : 0

        visible: root._bubblesActive && stripWidth > 0
        x: dynamicIslandHitbox.hitboxRect.x + dynamicIslandHitbox.offsetDelta.x + dynamicIslandHitbox.hitboxRect.width + clearance
        y: dynamicIslandHitbox.hitboxRect.y + bubbleY + dynamicIslandHitbox.offsetDelta.y
        width: stripWidth
        height: root._bubbleRail ? root._bubbleRail.diameter : 0
    }
}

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

    // Null while inactive so ShellMask omits the region.
    readonly property Item hitboxMaskItem: root.geometry.isDynamicIslandActive && (!(root.geometry.isVertical ? root.state.dynamicIslandEffectiveAutoHide : root.state.effectiveAutoHide) || (root.geometry.isVertical ? root.state.dynamicIslandReveal : root.state.barReveal)) ? dynamicIslandHitbox : null
    readonly property Item outsideCatcherMaskItem: root.geometry.isDynamicIslandActive && root.expanded ? islandOutsideClickCatcher : null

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
        readonly property real dynamicIslandAlongPos: root.geometry.isVertical ? (root.geometry.isDynamicIslandNotch ? 0 : root.geometry.padAlong) : ((root.geometry.windowWidth - dynamicIslandWidth) / 2)
        readonly property real dynamicIslandAcrossPos: root.geometry.isVertical ? ((root.geometry.windowWidth - dynamicIslandWidth) / 2) : (root.geometry.edge === BarGeometry.Edge.Start ? (root.geometry.isDynamicIslandNotch ? 0 : (root.geometry.dynamicIslandPad + Math.floor(Theming.barPadding / 2) + Math.round((root.contentArea.height - (root.dynamicIsland ? root.dynamicIsland.compactHeight : Theming.islandHeight)) / 2))) : (root.geometry.windowHeight - dynamicIslandHeight - (root.geometry.isDynamicIslandNotch ? 0 : (root.geometry.dynamicIslandPad + Math.floor(Theming.barPadding / 2) + Math.round((root.contentArea.height - (root.dynamicIsland ? root.dynamicIsland.compactHeight : Theming.islandHeight)) / 2)))))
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
}

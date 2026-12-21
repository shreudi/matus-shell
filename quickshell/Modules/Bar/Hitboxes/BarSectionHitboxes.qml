pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property var geometry: null
    property var state: null
    property real areaAlongSize: 0
    property real leftAlongSize: 0
    property real middleAlongSize: 0
    property real rightAlongSize: 0
    property bool hasLeft: false
    property bool hasMiddle: false
    property bool hasRight: false

    property alias leftHitbox: leftSectionHitbox
    property alias middleHitbox: middleSectionHitbox
    property alias rightHitbox: rightSectionHitbox

    // Null while hidden or non-isolated so ShellMask omits each region.
    readonly property bool _revealed: root.state && (!root.state.effectiveAutoHide || root.state.barReveal)
    readonly property Item leftMaskItem: _revealed && root.geometry.isIsolated && root.hasLeft ? leftSectionHitbox : null
    readonly property Item middleMaskItem: _revealed && root.geometry.isIsolated && root.hasMiddle ? middleSectionHitbox : null
    readonly property Item rightMaskItem: _revealed && root.geometry.isIsolated && root.hasRight ? rightSectionHitbox : null

    anchors.fill: parent

    BarSectionHitbox {
        id: leftSectionHitbox

        geometry: root.geometry
        state: root.state
        alongPos: 0
        alongSize: root.leftAlongSize
        available: root.hasLeft
    }

    BarSectionHitbox {
        id: middleSectionHitbox

        geometry: root.geometry
        state: root.state
        alongPos: (root.areaAlongSize - root.middleAlongSize) / 2
        alongSize: root.middleAlongSize
        available: root.hasMiddle
    }

    BarSectionHitbox {
        id: rightSectionHitbox

        geometry: root.geometry
        state: root.state
        alongPos: root.areaAlongSize - root.rightAlongSize
        alongSize: root.rightAlongSize
        available: root.hasRight
    }
}

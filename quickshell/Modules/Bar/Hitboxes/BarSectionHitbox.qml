pragma ComponentBehavior: Bound

import QtQuick
import qs.Core

Item {
    id: root

    property var geometry: null
    property var state: null
    property real alongPos: 0
    property real alongSize: 0
    property bool available: false

    readonly property var hitboxRect: geometry.project({
        alongPos: alongPos,
        acrossPos: -Math.floor(Theming.barPadding / 2),
        alongSize: alongSize,
        acrossSize: geometry.thickness
    })
    readonly property var offsetDelta: geometry.offsetDelta(state.alongOffset, state.acrossOffset)

    visible: geometry.isIsolated && available
    // Bake offset into x/y (not Translate) so Quickshell's mask Region rebuilds.
    x: hitboxRect.x + root.offsetDelta.x
    y: hitboxRect.y + root.offsetDelta.y
    width: hitboxRect.width
    height: hitboxRect.height
}

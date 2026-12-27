pragma ComponentBehavior: Bound

import QtQuick
import qs.Core

Item {
    id: root

    property var bar: null

    // Reuses BarGeometry.barRect so background and content share one rect.
    readonly property var hugRect: bar && bar.geometry ? bar.geometry.barRect : Qt.rect(0, 0, 0, 0)
    readonly property var offsetDelta: bar && bar.state ? bar.state.offsetDelta : Qt.rect(0, 0, 0, 0)

    x: root.hugRect.x
    y: root.hugRect.y
    width: root.hugRect.width
    height: root.hugRect.height

    transform: Translate {
        x: root.offsetDelta.x
        y: root.offsetDelta.y
    }

    // Fused frame strip; the shellBackground layer owns the single fade.
    Rectangle {
        anchors.fill: parent
        color: Theming.surface
        border.width: Theming.shellBorderWidth
        border.color: Theming.shellBorderLayerColor
    }
}

// Static M3 empty-state shape cluster watermark.

import QtQuick
import qs.Core
import qs.Components.Shapes

Item {
    id: root

    property color color: Theming.withAlpha(Theming.surfaceVariantOn, 0.08)

    implicitWidth: 120 * Theming.paddingMultiplier
    implicitHeight: 96 * Theming.paddingMultiplier

    // Top arrow
    MaterialShape {
        shape: MaterialShape.Shape.Arrow
        implicitSize: 48 * Theming.paddingMultiplier
        color: root.color
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
    }

    // Bottom-left soft burst
    MaterialShape {
        shape: MaterialShape.Shape.SoftBurst
        implicitSize: 48 * Theming.paddingMultiplier
        color: root.color
        anchors.right: parent.horizontalCenter
        anchors.rightMargin: 4 * Theming.paddingMultiplier
        anchors.bottom: parent.bottom
    }

    // Bottom-right mirrored slanted shape
    MaterialShape {
        id: slanted

        shape: MaterialShape.Shape.Slanted
        implicitSize: 44 * Theming.paddingMultiplier
        color: root.color
        anchors.left: parent.horizontalCenter
        anchors.leftMargin: 4 * Theming.paddingMultiplier
        anchors.bottom: parent.bottom
        rotation: -5
        transform: Scale {
            xScale: -1
            origin.x: slanted.width / 2
            origin.y: slanted.height / 2
        }
    }
}

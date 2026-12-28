pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Visual

Item {
    id: root

    property var drawers: null

    readonly property bool _previewVisible: drawers ? drawers.previewBgVisible : false
    readonly property real _contentX: drawers ? drawers.previewBgX : 0
    readonly property real _contentY: drawers ? drawers.previewBgY : 0
    readonly property real _contentWidth: drawers ? drawers.previewBgWidth : 0
    readonly property real _contentHeight: drawers ? drawers.previewBgHeight : 0
    readonly property real _floatOffsetX: drawers ? drawers.previewFloatOffsetX : 0
    readonly property real _floatOffsetY: drawers ? drawers.previewFloatOffsetY : 0

    anchors.fill: parent
    visible: root._previewVisible

    Rectangle {
        id: previewCard

        x: Math.round(root._contentX)
        y: Math.round(root._contentY)
        width: root._contentWidth
        height: root._contentHeight
        radius: MatusConfig.dock.floatRadius
        color: Theming.liquidGlassActive ? "transparent" : Theming.surface
        border.width: Theming.liquidGlassActive ? 0 : Theming.shellBorderWidth
        border.color: Theming.shellBorderLayerColor

        transform: Translate {
            x: root._floatOffsetX
            y: root._floatOffsetY
        }

        MatusShellShadow {}

        MatusLiquidGlass {
            anchors.fill: parent
            visible: Theming.liquidGlassActive
            radius: previewCard.radius
            screenX: previewCard.x + root._floatOffsetX
            screenY: previewCard.y + root._floatOffsetY
        }
    }
}

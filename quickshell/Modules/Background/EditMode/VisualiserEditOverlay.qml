pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations

// Edit-mode selection target and options handle for the edge-attached visualiser.
Item {
    id: root

    property real canvasScale: 1.0

    readonly property string _pos: MatusConfig.visualiser.position
    readonly property bool _vertical: root._pos === "left" || root._pos === "right"
    readonly property real _frameInset: MatusConfig.bar.mode === "connected" ? MatusConfig.bar.connectedFrameThickness : 0
    readonly property real _bandDepth: root.parent ? Math.min(Math.round((root._vertical ? root.parent.width : root.parent.height) * 0.22), 220) : 0
    readonly property bool _isSelected: MatusEditMode.selectedWidget === "visualiser"
    readonly property bool _hovered: bandArea.containsMouse
    readonly property real _revealT: (MatusEditMode.presented && root.width > 0) ? MatusEditMode.revealAt(edgeBand.x + edgeBand.width / 2, root.width) : 0.0
    readonly property real _invScale: 1.0 / Math.max(0.2, root.canvasScale)

    function _anchorRect(mouseX, mouseY) {
        var pt = edgeBand.mapToItem(null, mouseX, mouseY)
        return {
            x: pt.x,
            y: pt.y,
            width: 1,
            height: 1
        }
    }

    x: 0
    y: 0
    width: root.parent ? root.parent.width : 0
    height: root.parent ? root.parent.height : 0

    // Edge band positioned along the configured screen edge
    Item {
        id: edgeBand

        x: root._pos === "right" ? root.width - root._bandDepth - root._frameInset : (root._pos === "left" ? root._frameInset : 0)
        y: root._pos === "bottom" ? root.height - root._bandDepth - root._frameInset : (root._pos === "top" ? root._frameInset : 0)
        width: root._vertical ? root._bandDepth : root.width
        height: root._vertical ? root.height : root._bandDepth

        // Edge band outline matching BackgroundWidgetWrapper selection styling
        Rectangle {
            readonly property real _settle: Math.max(0, Math.min(1, (root._revealT - 0.45) / 0.55))

            anchors.fill: parent
            radius: Theming.radiusLg
            color: root._isSelected ? Theming.withAlpha(Theming.primary, 0.06) : "transparent"
            border.width: ((root._isSelected ? 2.5 : (root._hovered ? 2.0 : 1.5)) * Theming.paddingMultiplier) * root._invScale
            border.color: {
                if (root._isSelected)
                    return Theming.primary
                if (root._hovered)
                    return Theming.withAlpha(Theming.primary, 0.85)
                if (root._settle < 0.99)
                    return Theming.withAlpha(Theming.primary, 0.35 + 0.55 * (1 - root._settle))
                return Theming.withAlpha(Theming.surfaceOn, 0.34)
            }
            opacity: root._revealT
            visible: opacity > 0.001

            Behavior on border.color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        // Band click / context-menu target
        MouseArea {
            id: bandArea

            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            onClicked: mouse => {
                MatusSoundService.playUi("widget-select")
                if (mouse.button === Qt.RightButton)
                    MatusEditMode.openWidgetMenu("visualiser", root._anchorRect(mouse.x, mouse.y))
                else
                    MatusEditMode.selectWidget("visualiser")
            }
        }
    }
}

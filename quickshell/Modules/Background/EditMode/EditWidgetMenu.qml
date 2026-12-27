pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Rows
import qs.Components.Visual

// Per-widget edit-mode context menu
Item {
    id: root

    readonly property int _rowWidth: Math.round(256 * Theming.paddingMultiplier)
    readonly property int _cardPad: Math.round(8 * Theming.paddingMultiplier)

    readonly property string _targetId: MatusEditMode.widgetMenuTarget
    readonly property var _entry: _targetId !== "" ? MatusWidgetRegistry.get(_targetId) : null
    readonly property bool _shown: MatusEditMode.widgetMenuOpen && !MatusEditMode.widgetMenuConfigOpen
    readonly property var _anchor: {
        var r = MatusEditMode.widgetMenuRect
        if (!r || !parent)
            return null
        return EditModeLogic.anchorBeside(r, implicitWidth, implicitHeight, parent.width, parent.height, Theming.spacing)
    }

    implicitWidth: menuCard.width
    implicitHeight: menuCard.height
    width: root.visible ? implicitWidth : 0
    height: root.visible ? implicitHeight : 0
    opacity: root._shown ? 1.0 : 0.0
    visible: opacity > 0.001

    x: root._anchor ? root._anchor.x : 0
    y: root._anchor ? root._anchor.y : 0

    on_ShownChanged: {
        if (root._shown) {
            menuScaleAnim.stop()
            menuCard.scale = 0.82
            menuScaleAnim.start()
        } else {
            menuScaleAnim.stop()
        }
    }

    Behavior on opacity {
        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }

    MatusAnim {
        id: menuScaleAnim

        target: menuCard
        property: "scale"
        to: 1.0
        type: MatusAnim.DefaultSpatial
    }

    Item {
        id: menuCard

        width: menuColumn.width + 2 * root._cardPad
        height: menuColumn.height + 2 * root._cardPad
        scale: 0.82
        transformOrigin: Item.Center

        // Background + shadow (group-opacity FBO when translucent; bypassed in Liquid Glass mode)
        Item {
            id: menuBg

            readonly property int _shadowMargin: Theming.shellShadowBlurMax

            anchors.fill: parent
            anchors.margins: -menuBg._shadowMargin
            opacity: Theming.liquidGlassActive ? 1.0 : Theming.shellSurfaceOpacity
            layer.enabled: root.visible && !Theming.liquidGlassActive && Theming.shellSurfaceOpacity < 0.999

            Rectangle {
                anchors.fill: parent
                anchors.margins: menuBg._shadowMargin
                radius: Theming.radiusLg
                color: Theming.liquidGlassActive ? "transparent" : Theming.surface

                MatusShellShadow {}

                MatusLiquidGlass {
                    anchors.fill: parent
                    visible: Theming.liquidGlassActive
                    radius: Theming.radiusLg
                    screenX: root.x
                    screenY: root.y
                }
            }
        }

        // Crisp border painted outside the group-opacity FBO
        Rectangle {
            z: 1
            anchors.fill: parent
            visible: Theming.shellBorderEnabled && !Theming.liquidGlassActive
            radius: Theming.radiusLg
            color: "transparent"
            border.width: Theming.shellBorderWidth
            border.color: Theming.shellBorderColor
        }

        Column {
            id: menuColumn

            anchors.centerIn: parent
            spacing: Math.round(2 * Theming.spacingMultiplier)

            // Widget identity header
            Item {
                width: root._rowWidth
                height: Math.round(26 * Theming.paddingMultiplier)

                MatusRowLayout {
                    anchors.fill: parent
                    showIconCircle: false
                    title: root._entry ? root._entry.name : ""
                }
            }

            // Widget options
            MatusConnectedRow {
                width: root._rowWidth
                first: true
                active: enabled
                nudgeOnHover: false
                iconName: "tune"
                title: "Widget options"
                enabled: root._entry !== null && (root._entry.settingsRoute ?? "") !== ""
                onClicked: MatusEditMode.widgetMenuConfigOpen = true
            }

            // Remove from desktop
            MatusConnectedRow {
                width: root._rowWidth
                last: true
                active: true
                nudgeOnHover: false
                iconName: "delete"
                title: "Remove from desktop"
                onClicked: {
                    var id = root._targetId
                    MatusEditMode.closeWidgetMenu()
                    MatusEditMode.removeWidget(id)
                }
            }
        }
    }
}

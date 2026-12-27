pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Interactive hero status card with clipped watermark and optional loading rail
Rectangle {
    id: root

    property var tone: null
    property string fallbackTone: "devices"
    property real cornerRadius: 28
    property bool interactive: true
    property real hoverScale: 1.005
    property real pressScale: 0.99
    property bool watermarkVisible: true
    property int watermarkShape: MaterialShape.Shape.Cookie12Sided
    property real watermarkSize: 180
    property real watermarkRightMargin: -48
    property real watermarkBottomMargin: -54
    property bool watermarkActive: false
    property real watermarkActiveAlpha: 0.055
    property real watermarkInactiveAlpha: 0.025
    property real watermarkRotation: 0.0
    property bool animateWatermarkRotation: false
    property bool loading: false
    default property alias content: contentItem.data

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone(root.fallbackTone)
    readonly property bool _effInteractive: root.enabled && root.interactive

    signal clicked

    radius: Math.round(root.cornerRadius * Theming.radiusMultiplier)
    color: root.effTone.row
    scale: root._effInteractive ? (cardMouse.pressed ? root.pressScale : (cardMouse.containsMouse ? root.hoverScale : 1.0)) : 1.0
    transformOrigin: Item.Center

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // Hover overlay
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        visible: root._effInteractive && cardMouse.containsMouse
        color: Theming.withAlpha(root.effTone.on, Theming.opacityHover)
    }

    // Click ripple
    MatusRipple {
        id: cardRipple

        anchors.fill: parent
        cornerRadius: root.radius
        clip: true
        rippleColor: root.effTone.acc
        enabled: root._effInteractive
    }

    // Whole-card click handler (sits behind foreground interactive controls)
    MouseArea {
        id: cardMouse

        anchors.fill: parent
        hoverEnabled: root._effInteractive
        enabled: root._effInteractive
        cursorShape: root._effInteractive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: mouse => cardRipple.triggerRipple(mouse.x, mouse.y)
        onClicked: root.clicked()
    }

    // Clipped corner watermark and optional bottom progress rail
    ClippingRectangle {
        visible: root.watermarkVisible || root.loading
        anchors.fill: parent
        radius: root.radius
        color: "transparent"

        MaterialShape {
            visible: root.watermarkVisible
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: Math.round(root.watermarkRightMargin * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(root.watermarkBottomMargin * Theming.paddingMultiplier)
            implicitSize: Math.round(root.watermarkSize * Theming.paddingMultiplier)
            shape: root.watermarkShape
            color: Theming.withAlpha(root.effTone.acc, root.watermarkActive ? root.watermarkActiveAlpha : root.watermarkInactiveAlpha)
            rotation: root.watermarkRotation

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Behavior on rotation {
                enabled: root.animateWatermarkRotation

                MatusAnim {
                    type: MatusAnim.DefaultSpatial
                }
            }
        }

        MatusLoadingIndicator {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            barHeight: Math.round(4 * Theming.paddingMultiplier)
            running: root.loading
            indicatorColor: root.effTone.acc
            trackColor: Theming.withAlpha(root.effTone.acc, 0.14)
        }
    }

    Item {
        id: contentItem

        anchors.fill: parent
    }
}

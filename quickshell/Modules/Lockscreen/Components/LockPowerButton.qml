pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Circular icon button with hold-to-confirm progress fill.
Rectangle {
    id: root

    property string iconName: ""
    property int buttonSize: Math.round(56 * Theming.paddingMultiplier)
    property int iconSize: Theming.iconSizeLg
    property color normalColor: Theming.surfaceOn
    property color actionColor: Theming.primary
    property bool requireHold: true
    property bool flat: MatusConfig.lockscreen.buttonStyle === "simple"
    property real hoverScale: 1.05
    property real pressScale: 0.94

    property bool _holding: false
    property real _holdProgress: 0
    readonly property bool _hovered: ma.containsMouse

    signal triggered
    signal focusRequested
    signal holdStarted
    signal holdCancelled

    function _triggerLeap(): void {
        if (!root.flat)
            materialBg.triggerLeap()
    }

    function _cancelHold(): void {
        if (!root._holding)
            return
        root._holding = false
        holdAnim.stop()
        root._holdProgress = 0
        root.holdCancelled()
    }

    width: root.buttonSize
    height: root.buttonSize
    implicitWidth: root.buttonSize
    implicitHeight: root.buttonSize
    radius: width / 2
    color: "transparent"
    scale: ma.containsPress ? root.pressScale : (root._hovered ? root.hoverScale : 1.0)
    transformOrigin: Item.Center

    on_HoveredChanged: {
        if (root._hovered)
            root._triggerLeap()
    }

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    NumberAnimation on _holdProgress {
        id: holdAnim

        from: 0
        to: 1
        duration: MatusMotion.durationExtraLong2
        running: false
        onFinished: {
            if (root._holding) {
                root._holding = false
                root._holdProgress = 0
                root.holdCancelled()
                root.triggered()
                root.focusRequested()
            }
        }
    }

    // Pill/circle morphing background
    LeapMaterialShape {
        id: materialBg

        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height)
        height: width
        visible: !root.flat
        shape: root._hovered ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Circle
        color: root._hovered ? Theming.withAlpha(root.actionColor, Theming.opacityPress) : Theming.primaryContainer
    }

    // Hold progress fill
    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        visible: root._holdProgress > 0
        z: 0

        Rectangle {
            anchors.fill: parent
            color: Theming.withAlpha(root.actionColor, Theming.opacityPress)
        }

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * root._holdProgress
            color: Theming.withAlpha(root.actionColor, 0.4)
        }
    }

    // Press ripple
    MatusRipple {
        id: ripple

        anchors.fill: parent
        cornerRadius: root.radius
        rippleColor: root.actionColor
        z: 1
    }

    // Action icon
    MatusIcon {
        anchors.fill: parent
        text: root.iconName
        color: root._hovered ? root.actionColor : (root.flat ? root.normalColor : Theming.primaryContainerOn)
        font.pixelSize: root.iconSize
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        z: 1

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    MouseArea {
        id: ma

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: function (mouse) {
            ripple.triggerRipple(mouse.x, mouse.y)
            if (!root.requireHold)
                return
            root._holding = true
            holdAnim.start()
            root.holdStarted()
        }
        onReleased: root._cancelHold()
        onExited: root._cancelHold()
        onCanceled: root._cancelHold()
        onClicked: {
            if (root.requireHold)
                return
            MatusSoundService.playUi("ui-click")
            root.triggered()
            root.focusRequested()
        }
    }
}

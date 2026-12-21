pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Circular button with hold-to-confirm progress fill.
Rectangle {
    id: root

    property string iconText: ""
    property color normalColor: Theming.surfaceOn
    property color hoverColor: Theming.primary
    property bool requireHold: true

    readonly property real _baseAlpha: (MatusConfig.configLoaded ? MatusConfig.lockscreen.elementTransparency : 88) / 100
    property real _holdProgress: 0

    signal triggered
    signal focusRequested
    signal holdStarted
    signal holdCancelled

    implicitWidth: Math.round(56 * Theming.paddingMultiplier)
    implicitHeight: Math.round(56 * Theming.paddingMultiplier)
    width: implicitWidth
    height: implicitHeight
    radius: width / 2
    color: Theming.withAlpha(Theming.surface, hoverMA.containsMouse ? Math.min(1.0, root._baseAlpha * 0.62) : (root._baseAlpha * 0.45))

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.DefaultEffects
        }
    }

    NumberAnimation on _holdProgress {
        id: holdAnim

        from: 0
        to: 1
        duration: MatusMotion.durationExtraLong2
        running: false
        onFinished: {
            if (hoverMA.holding) {
                hoverMA.holding = false
                root._holdProgress = 0
                root.triggered()
                root.focusRequested()
            }
        }
    }

    MatusIcon {
        anchors.centerIn: parent
        font.pixelSize: Theming.iconSizeLg
        text: root.iconText
        color: hoverMA.containsMouse ? root.hoverColor : root.normalColor

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.DefaultEffects
            }
        }
    }

    // Hold progress fill
    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        visible: root._holdProgress > 0

        Rectangle {
            anchors.fill: parent
            color: Theming.withAlpha(root.hoverColor, 0.12)
        }

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * root._holdProgress
            color: Theming.withAlpha(root.hoverColor, 0.4)
        }
    }

    MouseArea {
        id: hoverMA

        property bool holding: false

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: {
            if (!root.requireHold)
                return
            holding = true
            holdAnim.start()
            root.holdStarted()
        }
        onReleased: {
            if (!root.requireHold)
                return
            holding = false
            holdAnim.stop()
            root._holdProgress = 0
            root.holdCancelled()
        }
        onClicked: {
            if (root.requireHold)
                return
            root.triggered()
            root.focusRequested()
        }
        onExited: {
            if (!root.requireHold)
                return
            holding = false
            holdAnim.stop()
            root._holdProgress = 0
            root.holdCancelled()
        }
    }
}

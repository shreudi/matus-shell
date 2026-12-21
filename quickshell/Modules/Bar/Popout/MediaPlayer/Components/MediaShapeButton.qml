// Shape-backed media control button with press morph
import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

Item {
    id: root

    property var shape: MaterialShape.Shape.Circle
    // Morphs to pressedShape on press and holds for pressedRevertInterval ms
    property var pressedShape: null
    property string iconName: ""
    property real buttonSize: 60 * Theming.paddingMultiplier
    property real iconSize: Theming.iconSizeMd
    property bool active: false
    property bool clickable: true
    property bool nudgeOnHover: true
    property real hoverScale: 1.06
    property real pressedScale: 0.92
    property real nudgeY: Math.round(-1.2 * Theming.paddingMultiplier)
    property real pressY: Math.round(0.8 * Theming.paddingMultiplier)
    property int pressedRevertInterval: 400
    property int morphDuration: 350
    property int scaleDuration: 150

    property bool showPressed: false
    readonly property bool visualActive: root.active || (root.showPressed && root.pressedShape !== null)
    readonly property var effectiveShape: (root.showPressed && root.pressedShape !== null) ? root.pressedShape : root.shape

    signal clicked

    implicitWidth: buttonSize
    implicitHeight: buttonSize
    scale: root.clickable ? (ma.containsPress ? root.pressedScale : (ma.containsMouse ? root.hoverScale : 1.0)) : 1.0
    transformOrigin: Item.Center
    z: (ma.containsMouse || ma.containsPress) ? 3 : 1

    transform: Translate {
        y: (root.clickable && root.nudgeOnHover) ? (ma.containsPress ? root.pressY : (ma.containsMouse ? root.nudgeY : 0)) : 0

        Behavior on y {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }
    }

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // Keeps showPressed alive after mouse release
    Timer {
        id: pressedRevertTimer

        interval: root.pressedRevertInterval
        onTriggered: root.showPressed = false
    }

    // Layer enabled only while ripple runs (MultiEffect needs a texture maskSource)
    MaterialShape {
        id: shapeBg

        layer.enabled: ripple.running
        layer.smooth: true

        anchors.centerIn: parent
        implicitSize: root.buttonSize - 2 * Theming.spacing
        shape: root.effectiveShape
        transformOrigin: Item.Center
        color: {
            if (root.visualActive) {
                if (root.clickable && ma.containsPress)
                    return Theming.mix(Theming.primary, Theming.primaryOn, 0.7)
                if (root.clickable && ma.containsMouse)
                    return Theming.mix(Theming.primary, Theming.primaryOn, 0.87)
                return Theming.primary
            } else {
                if (root.clickable && ma.containsPress)
                    return Theming.mix(Theming.secondaryContainer, Theming.secondaryContainerOn, 0.54)
                if (root.clickable && ma.containsMouse)
                    return Theming.mix(Theming.secondaryContainer, Theming.secondaryContainerOn, 0.9)
                return Theming.secondaryContainer
            }
        }
        // Morph timing — plugin-native override of the 350ms default
        animationDuration: root.morphDuration
        animationEasing.type: Easing.BezierSpline
        animationEasing.bezierCurve: MatusMotion.curveFastSpatial

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    MatusRipple {
        id: ripple

        anchors.fill: shapeBg
        rippleColor: root.visualActive ? Theming.primaryOn : Theming.secondaryContainerOn
        z: 1
        visible: running

        layer.enabled: running
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: shapeBg
            maskSpreadAtMin: 1
            maskThresholdMin: 0.5
        }
    }

    MatusIcon {
        width: parent.width
        height: parent.height
        text: root.iconName
        color: root.visualActive ? Theming.primaryOn : Theming.secondaryContainerOn
        fill: (root.active || ma.containsMouse) ? 1.0 : 0.0
        font.pixelSize: root.iconSize
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        z: 2

        Behavior on fill {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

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
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: function (mouse) {
            if (root.clickable) {
                var mapped = ma.mapToItem(ripple, mouse.x, mouse.y)
                ripple.triggerRipple(mapped.x, mapped.y)
                if (root.pressedShape !== null) {
                    root.showPressed = true
                    pressedRevertTimer.stop()
                }
            } else {
                mouse.accepted = false
            }
        }
        onReleased: {
            if (root.pressedShape !== null)
                pressedRevertTimer.restart()
        }
        onCanceled: {
            if (root.pressedShape !== null)
                pressedRevertTimer.restart()
        }
        onClicked: {
            if (root.clickable)
                root.clicked()
        }
    }
}

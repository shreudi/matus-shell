// Shape-morphing play/pause button with rotation leap and spin
import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

Item {
    id: root

    property bool isPlaying: false
    property bool clickable: true
    property bool revealActive: true
    property real paddingMultiplier: Theming.paddingMultiplier
    property real pausedBaseSize: 65
    property real playingBaseSize: 100
    property real iconSize: Theming.iconSizeLg
    property bool nudgeOnHover: true
    property real hoverScale: 1.04
    property real pressedScale: 0.94
    property real nudgeY: Math.round(-1.5 * Theming.paddingMultiplier)
    property real pressY: Math.round(1.0 * Theming.paddingMultiplier)

    readonly property real buttonSize: (root.isPlaying ? root.playingBaseSize : root.pausedBaseSize) * root.paddingMultiplier
    // Derived from isPlaying to avoid a stale morph on initial render
    readonly property var playTransitionShape: root.isPlaying ? MaterialShape.Shape.SoftBurst : MaterialShape.Shape.Cookie6Sided

    readonly property real slowSpinDurationSec: 10.0
    property real lastSpinTime: 0
    // Keep rotation target aligned to multiples of 180 deg during spin
    property real targetRotation: 0

    signal clicked

    function startRotation(extra) {
        if (rotateAnim.running)
            rotateAnim.stop()
        const current = shapeBg.rotation
        targetRotation = (Math.floor(current / 180) * 180) + extra
        rotateAnim.from = current
        rotateAnim.to = targetRotation
        rotateAnim.start()
    }

    function playReveal() {
        startRotation(360)
    }

    onIsPlayingChanged: startRotation(180)

    onRevealActiveChanged: {
        // Open while playing — fire a 360° rotation reveal. No size/shape change.
        if (root.revealActive && root.isPlaying)
            playReveal()
    }

    Component.onCompleted: {
        if (root.revealActive && root.isPlaying)
            playReveal()
    }

    implicitWidth: buttonSize
    implicitHeight: buttonSize
    scale: root.clickable ? (ma.containsPress ? root.pressedScale : (ma.containsMouse ? root.hoverScale : 1.0)) : 1.0
    transformOrigin: Item.Center
    z: (ma.containsMouse || ma.containsPress) ? 4 : 2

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

    // Size tween once per state change — Motion-system easing, no spring solver
    Behavior on implicitWidth {
        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    Behavior on implicitHeight {
        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    // Gated on revealActive because FrameAnimation ignores visibility
    FrameAnimation {
        id: slowSpin

        running: root.revealActive && root.isPlaying && !rotateAnim.running
        onRunningChanged: if (running)
            root.lastSpinTime = 0
        onTriggered: {
            shapeBg.rotation += (slowSpin.elapsedTime - root.lastSpinTime) * (360.0 / root.slowSpinDurationSec)
            root.lastSpinTime = slowSpin.elapsedTime
        }
    }

    // Snap rotation to the 180 deg grid on completion
    NumberAnimation {
        id: rotateAnim

        target: shapeBg
        property: "rotation"
        duration: MatusMotion.durationSlowSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveDefaultSpatial

        onFinished: {
            shapeBg.rotation = targetRotation % 360
            targetRotation %= 360
        }
    }

    // Background shape
    MaterialShape {
        id: shapeBg

        anchors.fill: parent
        anchors.margins: Theming.spacing

        layer.enabled: ripple.running
        layer.smooth: true

        shape: root.playTransitionShape
        transformOrigin: Item.Center

        color: {
            if (root.isPlaying) {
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

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    MatusRipple {
        id: ripple

        anchors.fill: shapeBg
        rotation: shapeBg.rotation
        transformOrigin: Item.Center
        rippleColor: root.isPlaying ? Theming.primaryOn : Theming.secondaryContainerOn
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

    // Sized naturally by the text; centered via anchors (no oversized bounding box)
    MatusIcon {
        anchors.centerIn: parent

        text: root.isPlaying ? "pause" : "play_arrow"
        color: root.isPlaying ? Theming.primaryOn : Theming.secondaryContainerOn
        fill: (root.isPlaying || ma.containsMouse) ? 1.0 : 0.0
        font.pixelSize: root.iconSize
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
            } else {
                mouse.accepted = false
            }
        }
        onClicked: {
            if (root.clickable)
                root.clicked()
        }
    }
}

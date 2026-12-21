pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Cookie play/pause button for media widget variants
Item {
    id: root

    property var player: null
    // Catalog preview: show simulated state, never touch the real player
    property bool preview: false
    property bool previewPlaying: false
    property real buttonSize: 52
    property real iconSize: 24
    property real playingScale: 1.15

    readonly property bool isPlaying: root.preview ? root.previewPlaying : (root.player ? root.player.isPlaying : false)
    readonly property real _size: root.buttonSize * (root.isPlaying ? root.playingScale : 1)

    property real _lastSpinTime: 0
    property real _targetRotation: 0

    signal clicked

    function _startRotation(extra) {
        if (rotateAnim.running)
            rotateAnim.stop()
        const current = shapeBg.rotation
        root._targetRotation = (Math.floor(current / 180) * 180) + extra
        rotateAnim.from = current
        rotateAnim.to = root._targetRotation
        rotateAnim.start()
    }

    onIsPlayingChanged: root._startRotation(180)

    implicitWidth: root._size
    implicitHeight: root._size
    scale: ma.containsPress ? 0.94 : (ma.containsMouse ? 1.04 : 1.0)
    transformOrigin: Item.Center

    transform: Translate {
        y: ma.containsPress ? 1 : (ma.containsMouse ? -1.5 : 0)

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

    MaterialShape {
        id: shapeBg

        anchors.fill: parent
        anchors.margins: 2
        layer.enabled: ripple.running
        layer.smooth: true
        shape: root.isPlaying ? MaterialShape.Shape.Cookie12Sided : MaterialShape.Shape.Cookie6Sided
        transformOrigin: Item.Center
        color: {
            if (ma.containsPress)
                return Theming.mix(Theming.primary, Theming.primaryOn, 0.7)
            if (ma.containsMouse)
                return Theming.mix(Theming.primary, Theming.primaryOn, 0.87)
            return Theming.primary
        }

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    NumberAnimation {
        id: rotateAnim

        target: shapeBg
        property: "rotation"
        duration: MatusMotion.durationSlowSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveDefaultSpatial

        onFinished: {
            shapeBg.rotation = root._targetRotation % 360
            root._targetRotation %= 360
        }
    }

    FrameAnimation {
        id: slowSpin

        running: root.isPlaying && root.visible && !rotateAnim.running
        onRunningChanged: if (running)
            root._lastSpinTime = 0
        onTriggered: {
            shapeBg.rotation += (slowSpin.elapsedTime - root._lastSpinTime) * (360.0 / 10.0)
            root._lastSpinTime = slowSpin.elapsedTime
        }
    }

    MatusRipple {
        id: ripple

        anchors.fill: shapeBg
        rotation: shapeBg.rotation
        transformOrigin: Item.Center
        rippleColor: Theming.primaryOn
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
        anchors.centerIn: parent
        text: root.isPlaying ? "pause" : "play_arrow"
        color: Theming.primaryOn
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
        cursorShape: Qt.PointingHandCursor
        onPressed: function (mouse) {
            var mapped = ma.mapToItem(ripple, mouse.x, mouse.y)
            ripple.triggerRipple(mapped.x, mouse.y)
        }
        onClicked: {
            if (root.preview)
                return
            if (root.player)
                root.player.togglePlaying()
            root.clicked()
        }
    }
}

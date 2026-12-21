pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Components.Shapes

// Circular loading indicator morphing between M3 shapes (Pentagon excluded: off-center centroid).
Rectangle {
    id: root

    property bool loading: true
    property real implicitSize: 48
    property color containerColor: Theming.primaryContainer
    property color shapeColor: Theming.primary

    readonly property var shapes: [MaterialShape.Shape.SoftBurst, MaterialShape.Shape.Cookie9Sided, MaterialShape.Shape.Pill, MaterialShape.Shape.Sunny, MaterialShape.Shape.Cookie4Sided, MaterialShape.Shape.Oval]

    readonly property real stiffness: 180
    readonly property real dampingRatio: 0.99
    readonly property real visibilityThreshold: 0.005
    readonly property real leapRotationAmount: 60
    readonly property real leapScaleAmount: 0.14
    readonly property int morphInterval: 650

    readonly property real springWn: Math.sqrt(stiffness)
    readonly property real springWd: springWn * Math.sqrt(1 - dampingRatio * dampingRatio)
    readonly property real springZa: dampingRatio * springWn
    readonly property real springR: springZa / springWd
    readonly property real springDuration: Math.log(visibilityThreshold * Math.sqrt(1 - dampingRatio * dampingRatio)) / (-springZa)
    readonly property real springMaxVel: {
        const z = dampingRatio
        return springWn * Math.exp(-z * Math.acos(z) / Math.sqrt(1 - z * z))
    }

    property int shapeIndex: 0
    property real continuousRotation: 0
    property real bankedRotation: 0
    property real thisLeapRotation: 0
    property real leapScale: 1
    property bool springSettled: true

    readonly property bool effectiveVisible: root.visible && (root.Window.window !== undefined && root.Window.window !== null ? root.Window.window.visible : false)

    implicitWidth: implicitSize
    implicitHeight: implicitSize
    radius: Math.min(width, height) / 2
    color: containerColor

    RotationAnimation on continuousRotation {
        running: root.loading && root.effectiveVisible
        duration: 4666
        easing.type: Easing.Linear
        loops: Animation.Infinite
        from: 0
        to: 360
    }

    ElapsedTimer {
        id: springClock
    }

    Timer {
        interval: root.morphInterval
        running: root.loading && root.effectiveVisible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.bankedRotation = (root.bankedRotation + root.thisLeapRotation) % 360
            root.thisLeapRotation = 0
            root.shapeIndex = (root.shapeIndex + 1) % root.shapes.length
            root.leapScale = 1
            root.springSettled = false
            springClock.restart()
        }
    }

    FrameAnimation {
        running: root.loading && root.effectiveVisible && !root.springSettled
        onTriggered: {
            const t = springClock.elapsed()
            if (t >= root.springDuration) {
                root.thisLeapRotation = root.leapRotationAmount
                root.leapScale = 1
                root.springSettled = true
                return
            }
            const decay = Math.exp(-root.springZa * t)
            const pos = 1 - decay * (Math.cos(root.springWd * t) + root.springR * Math.sin(root.springWd * t))
            const vel = decay * (root.springWn * root.springWn / root.springWd) * Math.sin(root.springWd * t)
            root.thisLeapRotation = pos * root.leapRotationAmount
            root.leapScale = 1 + (vel / root.springMaxVel) * root.leapScaleAmount
        }
    }

    MaterialShape {
        id: innerShape

        anchors.centerIn: parent
        shape: root.shapes[root.shapeIndex]
        color: root.shapeColor
        implicitSize: root.implicitSize * 0.7
        scale: root.leapScale
        rotation: root.continuousRotation + root.bankedRotation + root.thisLeapRotation
    }
}

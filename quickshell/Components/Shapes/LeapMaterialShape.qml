import QtQuick
import Quickshell
import qs.Components.Animations

// MaterialShape with a reusable damped-spring rotation leap animation.
MaterialShape {
    id: root

    property real stiffness: 180
    property real dampingRatio: 0.99
    property real visibilityThreshold: 0.005
    property real leapStartAngle: -35

    readonly property real _springWn: Math.sqrt(root.stiffness)
    readonly property real _springWd: root._springWn * Math.sqrt(1 - root.dampingRatio * root.dampingRatio)
    readonly property real _springZa: root.dampingRatio * root._springWn
    readonly property real _springR: root._springZa / root._springWd
    readonly property real _springDuration: Math.log(root.visibilityThreshold * Math.sqrt(1 - root.dampingRatio * root.dampingRatio)) / (-root._springZa)

    property real _leapRotation: 0
    property bool _springSettled: true

    function triggerLeap(): void {
        if (!root._springSettled)
            return
        root._leapRotation = root.leapStartAngle
        root._springSettled = false
        springClock.restart()
    }

    transformOrigin: Item.Center
    rotation: root._leapRotation

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    ElapsedTimer {
        id: springClock
    }

    FrameAnimation {
        running: !root._springSettled && root.visible
        onTriggered: {
            const t = springClock.elapsed()
            if (t >= root._springDuration) {
                root._leapRotation = 0
                root._springSettled = true
                return
            }
            const decay = Math.exp(-root._springZa * t)
            const pos = 1 - decay * (Math.cos(root._springWd * t) + root._springR * Math.sin(root._springWd * t))
            root._leapRotation = root.leapStartAngle * (1 - pos)
        }
    }
}

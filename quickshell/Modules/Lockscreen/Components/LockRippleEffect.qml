pragma ComponentBehavior: Bound

import QtQuick
import qs.Core

Item {
    id: root

    property color rippleColor: Theming.surfaceOn

    property real _centerX: width / 2
    property real _centerY: height / 2
    property real _maxRadius: 0
    property real _rippleProgress: 0.0

    signal rippleFinished

    function startRipple(x: real, y: real): void {
        root._centerX = (x !== undefined && x > 0) ? x : width / 2
        root._centerY = (y !== undefined && y > 0) ? y : height / 2
        const maxDist = Math.max(Math.hypot(root._centerX, root._centerY), Math.hypot(width - root._centerX, root._centerY), Math.hypot(root._centerX, height - root._centerY), Math.hypot(width - root._centerX, height - root._centerY))
        root._maxRadius = (maxDist > 0 ? maxDist : Math.hypot(width, height)) * 1.15

        root._rippleProgress = 0.0
        rippleAnim.restart()
        activeTimer.restart()
    }

    anchors.fill: parent
    z: 100
    clip: true
    visible: rippleAnim.running || activeTimer.running

    Timer {
        id: activeTimer

        interval: MatusMotion.scaledMs(850)
        repeat: false
        onTriggered: root.rippleFinished()
    }

    SequentialAnimation {
        id: rippleAnim

        NumberAnimation {
            target: root
            property: "_rippleProgress"
            from: 0.0
            to: 1.0
            duration: MatusMotion.scaledMs(750)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveEmphasizedDecel
        }
    }

    ShaderEffect {
        id: rippleShader

        property real widthPx: root.width
        property real heightPx: root.height
        property real centerX: root._centerX
        property real centerY: root._centerY
        property real progress: root._rippleProgress
        property real maxRadius: root._maxRadius
        property color rippleColor: root.rippleColor

        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../../../Shaders/qsb/lockripple.frag.qsb")
    }
}

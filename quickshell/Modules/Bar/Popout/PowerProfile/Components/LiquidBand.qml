pragma ComponentBehavior: Bound

import QtQuick
import qs.Core

// Single-pass shader wave fill with rounded-rect mask
Item {
    id: root

    property real fillLevel: 0
    property color waveColor: Theming.primary
    property real cornerRadius: Theming.radiusLg
    property bool active: false

    property real phase: 0
    property real splashAmplitude: 0
    readonly property real clampedFill: Math.max(0, Math.min(1, root.fillLevel))
    readonly property real currentAmplitude: Theming.paddingMultiplier + root.splashAmplitude

    onActiveChanged: if (active)
        splashAnim.restart()

    FrameAnimation {
        running: root.active
        onTriggered: root.phase += 0.05 * frameTime * 60
    }

    // Opening splash decay (~1500ms — longer than any house motion token)
    NumberAnimation {
        id: splashAnim

        target: root
        property: "splashAmplitude"
        from: 8 * Theming.paddingMultiplier
        to: 0
        duration: MatusMotion.scaledMs(1500)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveStandardDecel
    }

    // Single GPU pass: rounded-rect mask × wave fill
    ShaderEffect {
        property real itemWidth: width
        property real itemHeight: height
        property real fill: root.clampedFill
        property real phase: root.phase
        property real amplitude: root.currentAmplitude
        property real cornerRadius: root.cornerRadius
        property color colorWave: root.waveColor

        anchors.fill: parent
        blending: true
        fragmentShader: Qt.resolvedUrl("../../../../../Shaders/qsb/liquidband.frag.qsb")

        onStatusChanged: {
            if (status === ShaderEffect.Error)
                MatusLogger.error("LiqB", "LiquidBand shader error: " + log)
        }
    }
}

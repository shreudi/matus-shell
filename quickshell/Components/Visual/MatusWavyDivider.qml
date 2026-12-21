pragma ComponentBehavior: Bound

import QtQuick
import qs.Core

// Sinusoidal wavy divider line rendered via GPU SDF shader.
Item {
    id: root

    property bool running: true
    property bool horizontal: false
    property color lineColor: Theming.primaryContainerOn
    property real thickness: Math.max(1.5, 2 * Theming.paddingMultiplier)
    property real amplitude: Math.round(5 * Theming.paddingMultiplier)
    property real frequency: 3.5

    // amplitude/thickness are already scaled — only the 4px gutter scales here
    implicitWidth: horizontal ? Math.round(120 * Theming.paddingMultiplier) : Math.round(root.amplitude * 2 + root.thickness + 4 * Theming.paddingMultiplier)
    implicitHeight: horizontal ? Math.round(root.amplitude * 2 + root.thickness + 4 * Theming.paddingMultiplier) : Math.round(120 * Theming.paddingMultiplier)

    ShaderEffect {
        property real itemWidth: width
        property real itemHeight: height
        property real thickness: root.thickness
        property real amplitude: root.amplitude
        property real frequency: root.frequency
        property real phase: waveProgress * 2 * Math.PI
        property real horizontal: root.horizontal ? 1.0 : 0.0
        property color lineColor: root.lineColor

        property real waveProgress: 0

        anchors.fill: parent
        blending: true
        fragmentShader: Qt.resolvedUrl("../../Shaders/qsb/wavydivider.frag.qsb")

        NumberAnimation on waveProgress {
            running: root.running && root.visible
            from: 0
            to: 1
            duration: MatusMotion.scaledMs(2200)
            easing.type: Easing.Linear
            loops: Animation.Infinite
        }
    }
}

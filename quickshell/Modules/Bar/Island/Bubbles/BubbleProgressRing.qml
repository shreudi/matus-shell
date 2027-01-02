pragma ComponentBehavior: Bound

import QtQuick
import qs.Core

// Circular progress ring drawn with an analytical SDF ShaderEffect (zero Shape tessellation).
Item {
    id: root

    property real progress: 0
    property color ringColor: Theming.primary
    property color trackColor: Theming.withAlpha(Theming.primary, 0.2)
    property real strokeWidth: Math.max(1, Math.round(2.2 * Theming.paddingMultiplier))
    property bool showTrack: true

    readonly property real _clampedProgress: Math.max(0, Math.min(1, root.progress))

    ShaderEffect {
        property real itemWidth: width
        property real itemHeight: height
        property real strokeWidth: root.strokeWidth
        property real progress: root._clampedProgress
        property real gapRad: 0
        property int mode: 0
        property color ringColor: root.ringColor
        property color trackColor: root.showTrack ? root.trackColor : "transparent"

        anchors.fill: parent
        blending: true
        fragmentShader: Qt.resolvedUrl("../../../../Shaders/qsb/progressring.frag.qsb")
    }
}

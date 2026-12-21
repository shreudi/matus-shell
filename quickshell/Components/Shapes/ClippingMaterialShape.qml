pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Shapes

// Clips content through a MaterialShape with analytic anti-aliasing.
Item {
    id: root

    property var shape: MaterialShape.Shape.Circle
    property color color: "transparent"
    property real maskRotation: 0
    property real maskWidth: width
    property real maskHeight: height
    property real maskY: 0
    property real maskX: 0
    property real maskScale: 1
    property int morphDuration: MatusMotion.durationFastSpatial
    property alias fromShape: mask.fromShape
    property alias toShape: mask.toShape
    property alias morphProgress: mask.morphProgress
    default property alias content: container.data

    property real implicitSize: 56

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    Item {
        id: container

        anchors.fill: parent
    }

    Item {
        id: maskLayer

        anchors.fill: parent
        visible: false
        layer.enabled: true

        MaterialShape {
            id: mask

            x: root.maskX
            y: root.maskY
            width: root.maskWidth
            height: root.maskHeight
            shape: root.shape
            color: "white"
            scale: root.maskScale
            rotation: root.maskRotation
            animationDuration: root.morphDuration
        }
    }

    ShaderEffectSource {
        id: contentSource

        sourceItem: container
        hideSource: true
        live: root.visible
    }

    ShaderEffect {
        property var rect: maskLayer
        property color backgroundColor: root.color
        property color borderColor: "transparent"
        property var content: contentSource

        anchors.fill: parent
        fragmentShader: "qrc:/Quickshell/Widgets/shaders/cliprect.frag.qsb"
    }
}

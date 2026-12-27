pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Components.Shapes

// Renders an outline ring matching any MaterialShape with zero FBO cost when disabled.
Item {
    id: root

    property int shape: MaterialShape.Shape.Circle
    property string shapeString: ""
    property real borderWidth: 0
    property color borderColor: "transparent"
    property real maskRotation: 0
    property int morphDuration: MatusMotion.durationFastSpatial

    Loader {
        anchors.fill: parent
        active: root.visible && root.borderWidth > 0 && root.borderColor.a > 0
        sourceComponent: ringComponent
    }

    Component {
        id: ringComponent

        Item {
            anchors.fill: parent

            // Full-size mask texture with inset inner shape cut out
            Item {
                id: innerMask

                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true

                MaterialShape {
                    anchors.fill: parent
                    anchors.margins: root.borderWidth
                    shape: root.shape
                    shapeString: root.shapeString
                    color: "black"
                    rotation: root.maskRotation
                    animationDuration: root.morphDuration
                }
            }

            // Outer silhouette with the inset inner shape inverted-masked out
            MaterialShape {
                anchors.fill: parent
                shape: root.shape
                shapeString: root.shapeString
                color: root.borderColor
                rotation: root.maskRotation
                animationDuration: root.morphDuration
                layer.enabled: true
                layer.smooth: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: innerMask
                    maskInverted: true
                    maskSpreadAtMin: 1
                    maskThresholdMin: 0.5
                }
            }
        }
    }
}

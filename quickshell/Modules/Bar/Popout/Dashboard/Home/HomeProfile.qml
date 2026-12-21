pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

Item {
    id: root

    property bool isOpen: false
    readonly property int avatarSize: Math.round(160 * Theming.paddingMultiplier)

    function resetEntrance() {
        shapeMorph.stop()
        faceShape.fromShape = MaterialShape.Shape.Circle
        faceShape.toShape = MaterialShape.Shape.Clover4Leaf
        faceShape.morphProgress = 0
    }

    function startEntrance() {
        shapeMorph.start()
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        resetEntrance()
        Qt.callLater(startEntrance)
    }

    // Safety net in case construction happens while already open
    Component.onCompleted: {
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    // Shape backdrop and content clip
    ClippingMaterialShape {
        id: faceShape

        anchors.centerIn: parent
        implicitSize: root.avatarSize
        shape: avatarMA.containsMouse ? MaterialShape.Shape.Cookie9Sided : MaterialShape.Shape.Clover4Leaf
        color: Theming.primaryContainer

        SequentialAnimation {
            id: shapeMorph

            PauseAnimation {
                duration: MatusMotion.scaledMs(120)
            }

            NumberAnimation {
                target: faceShape
                property: "morphProgress"
                from: 0
                to: 1
                duration: MatusMotion.durationDefaultSpatial
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveDefaultSpatial
            }
        }

        Image {
            id: faceImage

            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            mipmap: true
            sourceSize.width: width * 2
            sourceSize.height: height * 2
            source: MatusFaceService.faceUrl
            cache: false
            visible: status === Image.Ready
        }

        // Hover-darken
        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: (avatarMA.containsMouse && faceImage.status === Image.Ready) ? 0.35 : 0.0

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    // Person fallback
    MatusIcon {
        id: personIcon

        anchors.centerIn: faceShape
        text: "person"
        font.pixelSize: Math.round(root.avatarSize * 0.35)
        color: Theming.primaryContainerOn
        visible: faceImage.status !== Image.Ready
    }

    // Edit fade hover
    MatusIcon {
        anchors.centerIn: faceShape
        text: "photo_camera"
        font.pixelSize: Theming.iconSizeLg
        color: Theming.surfaceOn
        opacity: (avatarMA.containsMouse && faceImage.status === Image.Ready) ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Hover + click tracker
    MouseArea {
        id: avatarMA

        anchors.fill: faceShape
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: MatusFaceService.pickImage()
    }
}

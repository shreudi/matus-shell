pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

Item {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? HubRegistry.cardTone("devices")
    readonly property color activeColor: effTone.acc
    readonly property color activeColorOn: effTone.accOn

    // Heights and sizes
    readonly property real clusterHeight: Math.min(root.height, Math.round(119 * Theming.paddingMultiplier))
    readonly property real shapeSize: Math.round(clusterHeight * 0.55)
    readonly property real duoX: Math.round(shapeSize * 0.65)
    readonly property real clusterWidth: duoX + shapeSize

    implicitWidth: Math.round(153 * Theming.paddingMultiplier)
    implicitHeight: Math.round(99 * Theming.paddingMultiplier)

    // Connected overlapping cluster (Sound, Wi-Fi, Bluetooth)
    Item {
        id: clusterContainer

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: root.clusterWidth
        height: root.clusterHeight

        // Sound shape
        MaterialShape {
            id: soundShape

            x: 0
            y: Math.round((root.clusterHeight - root.shapeSize) / 2)
            width: root.shapeSize
            height: root.shapeSize
            shape: MaterialShape.Shape.Cookie6Sided
            color: root.effTone.acc
            opacity: MatusAudioService.outputMuted ? 0.65 : 1.0

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: MatusAudioService.outputMuted ? "volume_off" : "volume_up"
                font.pixelSize: Math.round(parent.height * 0.44)
                color: root.effTone.accOn
            }
        }

        // Wi-Fi shape
        MaterialShape {
            id: wifiShape

            x: root.duoX
            y: 0
            width: root.shapeSize
            height: root.shapeSize
            shape: MaterialShape.Shape.Cookie6Sided
            strokeWidth: Math.round(2.5 * Theming.paddingMultiplier)
            strokeColor: root.effTone.cont
            color: root.effTone.acc
            opacity: MatusNetworkService.wifiConnected ? 1.0 : 0.65

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "wifi"
                font.pixelSize: Math.round(parent.height * 0.44)
                color: root.effTone.accOn
            }
        }

        // Bluetooth shape
        MaterialShape {
            id: btShape

            x: root.duoX
            y: root.clusterHeight - root.shapeSize
            width: root.shapeSize
            height: root.shapeSize
            shape: MaterialShape.Shape.Cookie6Sided
            strokeWidth: Math.round(2.5 * Theming.paddingMultiplier)
            strokeColor: root.effTone.cont
            color: root.effTone.acc
            opacity: MatusBluetoothService.connected ? 1.0 : 0.65

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "bluetooth"
                font.pixelSize: Math.round(parent.height * 0.44)
                color: root.effTone.accOn
            }
        }
    }
}

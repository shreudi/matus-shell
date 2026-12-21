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

    readonly property var effTone: root.tone ?? HubRegistry.cardTone("services")
    readonly property real availH: Math.min(root.height, Math.round(98 * Theming.paddingMultiplier))
    readonly property real largeSize: Math.min(availH, Math.round(76 * Theming.paddingMultiplier))
    readonly property real rowSpacing: Math.round(6 * Theming.spacingMultiplier)
    readonly property real colSpacing: Math.round(8 * Theming.spacingMultiplier)

    // Expressive fun-scaled shapes
    readonly property real notifSize: Math.round(availH * 0.52)
    readonly property real coffeeSize: Math.round(availH * 0.44)

    readonly property bool isDnd: MatusNotificationService.popupsPaused

    implicitWidth: Math.round(150 * Theming.paddingMultiplier)
    implicitHeight: Math.round(98 * Theming.paddingMultiplier)

    // Cluster of tilted, expressive M3 shapes
    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.colSpacing

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.rowSpacing

            // Notifications
            MaterialShape {
                id: notifShape

                width: root.notifSize
                height: root.notifSize
                shape: MaterialShape.Shape.Clover4Leaf
                rotation: -14
                color: root.effTone.acc

                Behavior on rotation {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                MatusIcon {
                    anchors.centerIn: parent
                    text: root.isDnd ? "notifications_paused" : "notifications"
                    font.pixelSize: Math.round(root.notifSize * 0.50)
                    color: root.effTone.accOn
                }
            }

            // Keep Awake
            MaterialShape {
                id: coffeeShape

                anchors.horizontalCenter: notifShape.horizontalCenter
                anchors.horizontalCenterOffset: Math.round(root.coffeeSize * 0.30)
                width: root.coffeeSize
                height: root.coffeeSize
                shape: MaterialShape.Shape.Cookie9Sided
                rotation: 10
                color: root.effTone.acc

                Behavior on rotation {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                MatusIcon {
                    anchors.centerIn: parent
                    text: "coffee"
                    font.pixelSize: Math.round(root.coffeeSize * 0.52)
                    color: root.effTone.accOn
                }
            }
        }

        // Game Mode hero shape
        MaterialShape {
            id: gameModeShape

            width: root.largeSize
            height: root.largeSize
            shape: MaterialShape.Shape.Sunny
            rotation: 16
            color: root.effTone.acc

            Behavior on rotation {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "sports_esports"
                font.pixelSize: Math.round(root.largeSize * 0.44)
                color: root.effTone.accOn
            }
        }
    }
}

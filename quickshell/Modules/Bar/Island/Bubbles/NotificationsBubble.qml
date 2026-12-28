pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Notifications bubble: bell / DND icon + unread dot badge. Right-click toggles DND.
IslandBubble {
    id: root

    readonly property bool dnd: MatusNotificationService.dndEnabled
    readonly property int count: MatusNotificationService.notificationCount
    readonly property bool hasUnread: root.count > 0 && !root.dnd
    readonly property bool isViewOpen: root.island !== null && root.island.dashboardView === "notifications"
    readonly property color materialOuterColor: root.isViewOpen ? Theming.primaryContainer : (root.dnd ? Theming.tertiary : Theming.primary)
    readonly property color materialInnerColor: root.isViewOpen ? Theming.primaryContainerOn : (root.dnd ? Theming.tertiaryContainer : Theming.primaryContainer)
    readonly property color materialIconColor: root.isViewOpen ? Theming.primaryContainer : (root.dnd ? Theming.tertiary : Theming.primary)

    bubbleId: "bubble-notifications"
    onClicked: {
        if (root.island)
            root.island.toggleWithView("notifications")
    }
    onRightClicked: MatusNotificationService.toggleDnd()

    Item {
        anchors.fill: parent
        z: 1

        // Outer accent circle + inner scalloped container (M3 expressive badge)
        BubbleMaterialBadge {
            anchors.centerIn: parent
            visible: root.isMaterial
            diameter: root.diameter
            outerColor: root.materialOuterColor
            innerColor: root.materialInnerColor
            innerShape: root.isViewOpen ? MaterialShape.Shape.Clover4Leaf : MaterialShape.Shape.Cookie9Sided
            spinning: root.isMaterial && root.isViewOpen
        }

        BubbleIconMorph {
            anchors.centerIn: parent
            iconName: root.dnd ? "notifications_off" : "notifications"
            iconFill: root.isMaterial ? 1 : 0
            iconSize: root.isMaterial ? Theming.iconSizeSm : Theming.iconSize
            iconColor: root.isMaterial ? root.materialIconColor : (root.dnd ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint) : Theming.withAlpha(Theming.surfaceOn, Theming.opacityNearFull))
        }

        // Subtle unread indicator dot on the upper-right corner (simple style)
        Rectangle {
            readonly property real dotSize: Math.round(7 * Theming.paddingMultiplier)
            readonly property bool shown: !root.isMaterial && root.hasUnread

            opacity: shown ? 1 : 0
            scale: shown ? 1 : 0.35
            visible: opacity > 0.01
            width: dotSize
            height: dotSize
            radius: dotSize / 2
            color: Theming.primary
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: Math.round(7 * Theming.paddingMultiplier)
            anchors.verticalCenterOffset: -Math.round(7 * Theming.paddingMultiplier)

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        // High-contrast unread count pill (material style)
        Rectangle {
            readonly property real pad: Math.round(5 * Theming.paddingMultiplier)
            readonly property real pillHeight: Math.round(14 * Theming.paddingMultiplier)
            readonly property bool shown: root.isMaterial && root.hasUnread

            opacity: shown ? 1 : 0
            scale: shown ? 1 : 0.4
            visible: opacity > 0.01
            width: Math.max(height, countLabel.implicitWidth + pad)
            height: pillHeight
            radius: height / 2
            color: Theming.tertiaryContainer
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: Math.round(1 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(1 * Theming.paddingMultiplier)

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Behavior on width {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            MatusText {
                id: countLabel

                anchors.centerIn: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                features: ({
                        "tnum": 1
                    })
                text: root.count > 99 ? "99+" : String(root.count)
                color: Theming.tertiaryContainerOn
                size: Theming.fontSizeSmallest
                weight: MatusText.Weight.Medium
            }
        }
    }
}

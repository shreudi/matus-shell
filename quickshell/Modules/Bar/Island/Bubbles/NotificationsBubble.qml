pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Visual

// Notifications bubble: bell / DND icon + unread dot badge. Right-click toggles DND.
IslandBubble {
    id: root

    readonly property bool dnd: MatusNotificationService.dndEnabled
    readonly property int count: MatusNotificationService.notificationCount

    bubbleId: "bubble-notifications"
    onClicked: {
        if (root.island)
            root.island.toggleWithView("notifications")
    }
    onRightClicked: MatusNotificationService.toggleDnd()

    Item {
        anchors.fill: parent
        z: 1

        MatusIcon {
            anchors.centerIn: parent
            text: root.dnd ? "notifications_off" : "notifications"
            font.pixelSize: Theming.iconSize
            color: root.dnd ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint) : Theming.withAlpha(Theming.surfaceOn, Theming.opacityNearFull)
        }

        // Subtle unread indicator dot on the upper-right corner of the icon
        Rectangle {
            readonly property real dotSize: Math.round(7 * Theming.paddingMultiplier)

            visible: root.count > 0 && !root.dnd
            width: dotSize
            height: dotSize
            radius: dotSize / 2
            color: Theming.primary
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: Math.round(7 * Theming.paddingMultiplier)
            anchors.verticalCenterOffset: -Math.round(7 * Theming.paddingMultiplier)
        }
    }
}

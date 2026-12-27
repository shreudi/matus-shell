import QtQuick
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Bar.Components

MatusBarIconWidget {
    id: root

    widgetId: "notificationToggle"
    iconName: MatusNotificationService.dndEnabled ? "notifications_paused" : "notifications"
    onClicked: MatusOverlays.requestOverlay("notifications")

    Rectangle {
        id: badge

        readonly property real pad: Math.round(6 * Theming.paddingMultiplier)
        readonly property real badgeSize: Math.round(16 * Theming.paddingMultiplier)

        visible: MatusNotificationService.notificationCount > 0
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: -Math.round(4 * Theming.paddingMultiplier)
        width: Math.max(height, badgeText.implicitWidth + pad)
        height: badgeSize
        radius: height / 2
        color: root.isSimple || root.flat ? Theming.primary : Theming.tertiaryContainer
        z: 2

        MatusText {
            id: badgeText

            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            features: ({
                    "tnum": 1
                })
            text: MatusNotificationService.notificationCount > 99 ? "99+" : MatusNotificationService.notificationCount
            color: root.isSimple || root.flat ? Theming.primaryOn : Theming.tertiaryContainerOn
            size: Theming.fontSizeSmallest
            weight: MatusText.Weight.Medium
        }
    }
}

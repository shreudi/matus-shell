pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Notifications

Rectangle {
    id: root

    property bool isOpen: false
    property bool backdropActive: root.isOpen
    property var bar: null

    signal focusRequested

    onIsOpenChanged: {
        if (!isOpen)
            notifView.resetTab()
    }

    implicitWidth: Math.round(500 * Theming.paddingMultiplier)
    implicitHeight: Math.round(440 * Theming.paddingMultiplier)
    radius: Theming.radiusLg
    color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

    NotificationView {
        id: notifView

        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        isOpen: root.isOpen
        backdropActive: root.backdropActive
        onCloseRequested: root.focusRequested()
    }
}

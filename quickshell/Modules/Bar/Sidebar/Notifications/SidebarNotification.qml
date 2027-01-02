pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Components.Shapes
import qs.Modules.Notifications

Rectangle {
    id: root

    property bool isOpen: false
    property bool backdropActive: root.isOpen

    signal closeRequested

    radius: Theming.radiusLg
    color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

    onIsOpenChanged: {
        if (!isOpen)
            notifView.resetTab()
    }

    // Clipped decorative corner shape
    ClippingRectangle {
        anchors.fill: parent
        color: "transparent"
        topLeftRadius: root.radius
        topRightRadius: root.radius
        bottomLeftRadius: root.radius
        bottomRightRadius: root.radius

        MaterialShape {
            width: Math.round(280 * Theming.paddingMultiplier)
            height: width
            x: -width * 0.32
            y: parent.height - height * 0.62
            shape: MaterialShape.Shape.Sunny
            color: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
            rotation: 22
        }
    }

    NotificationView {
        id: notifView

        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        isOpen: root.isOpen
        backdropActive: root.backdropActive
        onCloseRequested: root.closeRequested()
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Visual

// Stub dashboard view for an unbuilt nav destination
Rectangle {
    id: root

    property string icon: "event"
    property string title: "Coming soon"
    property int baseWidth: 360
    property int baseHeight: 300

    implicitWidth: Math.round(baseWidth * Theming.paddingMultiplier)
    implicitHeight: Math.round(baseHeight * Theming.paddingMultiplier)
    radius: Theming.radiusLg
    color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

    // Centered icon + title
    Column {
        anchors.centerIn: parent
        spacing: Theming.spacingMd

        MatusIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.icon
            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
            font.pixelSize: Theming.iconSizeXXl
        }

        MatusText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.title
            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
            size: Theming.fontSizeNormal
        }
    }
}

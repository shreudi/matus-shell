pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Visual

Item {
    id: root

    property string icon: "widgets"
    property string title: "Placeholder"
    property string subtitle: "Work in progress"

    ColumnLayout {
        anchors.fill: parent
        spacing: Theming.spacingMd

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theming.radiusLg
            color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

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
                    size: Theming.fontSizeLarge
                    weight: MatusText.Weight.DemiBold
                }

                MatusText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.subtitle
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    size: Theming.fontSizeNormal
                }
            }
        }
    }
}

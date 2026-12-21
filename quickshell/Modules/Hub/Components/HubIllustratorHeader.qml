pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Icon + title/subtitle header shared by Hub settings illustrators.
RowLayout {
    id: root

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    Layout.fillWidth: true
    spacing: Math.round(10 * Theming.spacingMultiplier)

    MaterialShapeIcon {
        iconName: root.icon
        iconSize: Theming.iconSize
        padding: Math.round(6 * Theming.paddingMultiplier)
        containerColor: root.effTone.acc
        iconColor: root.effTone.accOn
        Layout.alignment: Qt.AlignVCenter
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Theming.spacingXs

        MatusText {
            text: root.title
            size: Theming.fontSizeLarge
            weight: MatusText.Weight.DemiBold
            color: root.effTone.on
        }

        MatusText {
            text: root.subtitle
            size: Theming.fontSizeSmallie
            color: Theming.withAlpha(root.effTone.on, Theming.opacityHint)
        }
    }
}

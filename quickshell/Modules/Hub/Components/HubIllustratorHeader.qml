pragma ComponentBehavior: Bound

import QtQuick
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
    property bool alwaysShowSubtitle: false
    property int shape: MaterialShape.Shape.Cookie9Sided
    property string rightText: ""
    property alias trailing: trailingSlot.data
    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property bool _compact: QsWindow.window?.compactRows ?? false

    Layout.fillWidth: true
    spacing: Math.round(10 * Theming.spacingMultiplier)

    MaterialShapeIcon {
        visible: root.icon !== ""
        restShape: root.shape
        iconName: root.icon
        iconSize: Theming.iconSize
        padding: Math.round(6 * Theming.paddingMultiplier)
        containerColor: root.effTone.acc
        iconColor: root.effTone.accOn
        Layout.alignment: Qt.AlignVCenter
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.alignment: Qt.AlignVCenter
        spacing: Theming.spacingXs

        MatusText {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 0
            elide: Text.ElideRight
            text: root.title
            size: Theming.fontSizeNormal
            weight: MatusText.Weight.Medium
            color: root.effTone.on
        }

        MatusText {
            visible: root.subtitle !== "" && (root.alwaysShowSubtitle || !root._compact)
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 0
            elide: Text.ElideRight
            text: root.subtitle
            size: Theming.fontSizeSmallie
            color: Theming.withAlpha(root.effTone.on, Theming.opacityHint)
        }
    }

    MatusText {
        visible: root.rightText !== ""
        Layout.alignment: Qt.AlignVCenter
        text: root.rightText
        size: Theming.fontSizeSmallie
        weight: MatusText.Weight.Medium
        color: Theming.withAlpha(root.effTone.on, Theming.opacityHint)
    }

    RowLayout {
        id: trailingSlot

        visible: children.length > 0
        Layout.alignment: Qt.AlignVCenter
        spacing: Theming.spacingSm
    }
}

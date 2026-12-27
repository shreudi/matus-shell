pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Connected notice/locked banner with Cookie6Sided icon and optional trailing slot.
MatusConnectedRect {
    id: root

    property string icon: "lock"
    property int shape: MaterialShape.Shape.Cookie6Sided
    property string title: ""
    property string subtitle: ""
    property alias trailing: trailingSlot.data

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    Layout.fillWidth: true
    implicitHeight: bannerRow.implicitHeight + Math.round(28 * Theming.paddingMultiplier)

    RowLayout {
        id: bannerRow

        anchors.fill: parent
        anchors.leftMargin: Math.round(18 * Theming.paddingMultiplier)
        anchors.rightMargin: Math.round(18 * Theming.paddingMultiplier)
        anchors.topMargin: Math.round(14 * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(14 * Theming.spacingMultiplier)

        MaterialShapeIcon {
            Layout.alignment: Qt.AlignVCenter
            restShape: root.shape
            iconName: root.icon
            iconSize: Theming.iconSizeSm
            padding: Math.round(11 * Theming.paddingMultiplier)
            containerColor: root.effTone.acc
            iconColor: root.effTone.accOn
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(2 * Theming.spacingMultiplier)

            MatusText {
                Layout.fillWidth: true
                text: root.title
                color: root.effTone.on
                size: Math.round(14 * Theming.fontMultiplier)
                weight: MatusText.Weight.DemiBold
            }

            MatusText {
                visible: root.subtitle !== ""
                Layout.fillWidth: true
                text: root.subtitle
                color: root.effTone.onVariant
                size: Math.round(12 * Theming.fontMultiplier)
                wrapMode: Text.WordWrap
            }
        }

        RowLayout {
            id: trailingSlot

            visible: children.length > 0
            Layout.alignment: Qt.AlignVCenter
            spacing: Theming.spacingSm
        }
    }
}

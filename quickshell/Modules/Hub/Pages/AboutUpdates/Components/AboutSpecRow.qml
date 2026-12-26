pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Rows
import qs.Components.Visual
import qs.Modules.Hub

// Grouped key-value row for System, Hardware, and Software spec lists.
MatusConnectedRect {
    id: root

    property string label: ""
    property string value: ""
    property string iconName: ""
    property bool mono: false
    property string badgeText: ""
    property string badgeIcon: ""
    property bool badgeHighlight: false

    readonly property var _hubTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    width: parent ? parent.width : 200
    implicitWidth: parent ? parent.width : 200
    implicitHeight: Math.max(Theming.rowHeightSlim, rowContent.implicitHeight + Math.round(18 * Theming.paddingMultiplier))
    color: root._hubTone.row

    RowLayout {
        id: rowContent

        anchors.fill: parent
        anchors.leftMargin: Math.round(16 * Theming.paddingMultiplier)
        anchors.rightMargin: Math.round(16 * Theming.paddingMultiplier)
        spacing: Math.round(12 * Theming.spacingMultiplier)

        // Optional leading icon
        MatusIcon {
            visible: root.iconName !== ""
            text: root.iconName
            font.pixelSize: Theming.iconSize
            color: root._hubTone.acc
        }

        // Key label
        MatusText {
            text: root.label
            size: Theming.fontSizeSmallie
            weight: MatusText.Weight.Medium
            color: root._hubTone.onVariant
            Layout.minimumWidth: Math.round(92 * Theming.paddingMultiplier)
        }

        Item {
            Layout.fillWidth: true
        }

        // Optional status badge pill
        Rectangle {
            visible: root.badgeText !== ""
            implicitHeight: Math.round(22 * Theming.paddingMultiplier)
            implicitWidth: badgeRow.implicitWidth + Math.round(12 * Theming.paddingMultiplier)
            radius: implicitHeight / 2
            color: root.badgeHighlight ? root._hubTone.acc : root._hubTone.well

            RowLayout {
                id: badgeRow

                anchors.centerIn: parent
                spacing: Math.round(4 * Theming.spacingMultiplier)

                MatusIcon {
                    visible: root.badgeIcon !== ""
                    text: root.badgeIcon
                    fill: 1
                    font.pixelSize: Math.round(12 * Theming.fontMultiplier)
                    color: root.badgeHighlight ? root._hubTone.accOn : root._hubTone.acc
                }

                MatusText {
                    text: root.badgeText
                    size: Theming.fontSizeSmallest
                    weight: MatusText.Weight.Medium
                    color: root.badgeHighlight ? root._hubTone.accOn : root._hubTone.on
                }
            }
        }

        // Value text
        MatusText {
            text: root.value !== "" ? root.value : "Unknown"
            size: root.mono ? Theming.fontSizeSmaller : Theming.fontSizeSmallie
            font.family: root.mono ? Theming.fontFamilyMono : Theming.fontFamily
            weight: MatusText.Weight.Medium
            color: root.value !== "" ? root._hubTone.on : root._hubTone.onVariant
            opacity: root.value !== "" ? 1.0 : Theming.opacityHint
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideMiddle
            Layout.maximumWidth: Math.round(root.width * 0.56)
        }
    }
}

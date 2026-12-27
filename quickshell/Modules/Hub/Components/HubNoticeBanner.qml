pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual

// Connected notice/locked banner with Cookie6Sided icon and optional badge or trailing slot.
MatusConnectedRect {
    id: root

    property string icon: "lock"
    property int shape: MaterialShape.Shape.Cookie6Sided
    property string title: ""
    property string subtitle: ""
    property string badgeText: ""
    property string badgeIcon: "terminal"
    property bool badgeMono: true
    property alias trailing: trailingSlot.data

    Layout.fillWidth: true
    color: root.effTone.row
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

        // Default tonal badge pill when badgeText is set without custom trailing content
        Rectangle {
            visible: trailingSlot.children.length === 0 && root.badgeText !== ""
            Layout.alignment: Qt.AlignVCenter
            implicitHeight: Math.round(28 * Theming.paddingMultiplier)
            implicitWidth: badgeRow.implicitWidth + Math.round(20 * Theming.paddingMultiplier)
            radius: implicitHeight / 2
            color: root.effTone.well

            RowLayout {
                id: badgeRow

                anchors.centerIn: parent
                spacing: Math.round(6 * Theming.spacingMultiplier)

                MatusIcon {
                    visible: root.badgeIcon !== ""
                    text: root.badgeIcon
                    color: root.effTone.acc
                    font.pixelSize: Math.round(14 * Theming.fontMultiplier)
                }

                MatusText {
                    text: root.badgeText
                    color: root.effTone.on
                    size: Math.round(12 * Theming.fontMultiplier)
                    weight: MatusText.Weight.Medium
                    font.family: root.badgeMono ? Theming.fontFamilyMono : Theming.fontFamily
                    elide: Text.ElideRight
                    Layout.maximumWidth: Math.round(180 * Theming.paddingMultiplier)
                }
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

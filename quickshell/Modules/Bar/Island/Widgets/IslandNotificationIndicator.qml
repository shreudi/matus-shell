pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Bar.Components

Item {
    id: root

    readonly property int count: MatusNotificationService.notificationCount
    readonly property bool dnd: MatusNotificationService.dndEnabled
    readonly property string notifIcon: dnd ? "notifications_paused" : "notifications"

    // Grouping contract (MatusBarIconWidget style)
    property string groupStyle: MatusConfig.bar.island.groupStyle
    property color groupColor: Theming.barGroupColor
    readonly property bool grouped: root.groupStyle === "segmented"
    readonly property bool ungrouped: root.groupStyle === "none"
    readonly property bool selfChrome: true

    readonly property int chipHeight: Math.round(MatusConfig.bar.iconButtonSize * Theming.paddingMultiplier)
    readonly property int padH: Math.round(8 * Theming.paddingMultiplier)
    readonly property bool chipVisible: !root.grouped && !root.ungrouped

    implicitWidth: root.ungrouped ? contentRow.implicitWidth : contentRow.implicitWidth + root.padH * 2
    implicitHeight: root.grouped ? Theming.barPillHeight : root.chipVisible ? root.chipHeight : contentRow.implicitHeight
    width: implicitWidth
    height: implicitHeight

    // Tonal capsule chip
    Rectangle {
        visible: root.chipVisible
        anchors.fill: parent
        radius: height / 2
        color: root.groupColor
    }

    RowLayout {
        id: contentRow

        anchors.centerIn: parent
        spacing: Math.round(4 * Theming.spacingMultiplier)

        MatusIcon {
            Layout.alignment: Qt.AlignVCenter
            // optical centering
            Layout.leftMargin: root.count > 0 ? -Math.round(Theming.iconSize * 0.16) : 0
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: Theming.iconSize
            text: root.notifIcon
            color: Theming.primary

            Behavior on color {
                MatusBarColorAnimation {}
            }
        }

        MatusText {
            visible: root.count > 0
            Layout.alignment: Qt.AlignVCenter
            verticalAlignment: Text.AlignVCenter
            text: root.count > 99 ? "99+" : String(root.count)
            color: Theming.surfaceOn
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
        }
    }
}

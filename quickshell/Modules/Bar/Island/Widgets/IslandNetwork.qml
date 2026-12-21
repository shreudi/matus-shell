pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Bar.Components

Item {
    id: root

    property int maxBars: MatusConfig.bar.island.network.bars
    readonly property bool isConnected: MatusNetworkService.networkStatus !== "disconnected"
    readonly property bool isEthernet: MatusNetworkService.ethernetConnected
    readonly property bool isWifi: MatusNetworkService.wifiConnected
    readonly property int wifiSignalStrength: MatusNetworkService.wifiSignalStrength

    readonly property string networkIcon: {
        if (!root.isConnected)
            return root.maxBars === 4 ? "android_cell_4_bar_off" : "android_cell_5_bar_off"

        if (root.isEthernet)
            return "lan"

        if (root.isWifi && root.wifiSignalStrength < 50 && root.maxBars === 5)
            return "android_cell_4_bar"

        return root.maxBars === 4 ? "android_cell_4_bar" : "android_cell_5_bar"
    }

    readonly property color networkColor: root.isConnected ? Theming.primary : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)

    // Grouping contract (MatusBarIconWidget style)
    property string groupStyle: MatusConfig.bar.island.groupStyle
    property color groupColor: Theming.barGroupColor
    readonly property bool grouped: root.groupStyle === "segmented"
    readonly property bool ungrouped: root.groupStyle === "none"
    readonly property bool selfChrome: true

    readonly property int chipSize: Math.round(MatusConfig.bar.iconButtonSize * Theming.paddingMultiplier)
    readonly property int padH: Math.round(8 * Theming.paddingMultiplier)
    readonly property bool chipVisible: !root.grouped && !root.ungrouped

    implicitWidth: root.ungrouped ? icon.implicitWidth : root.chipVisible ? Math.max(icon.implicitWidth, root.chipSize) : icon.implicitWidth + root.padH * 2
    implicitHeight: root.grouped ? Theming.barPillHeight : root.chipVisible ? root.chipSize : icon.implicitHeight
    width: implicitWidth
    height: implicitHeight

    // Tonal circle chip
    Rectangle {
        visible: root.chipVisible
        anchors.centerIn: parent
        width: root.chipSize
        height: width
        radius: width / 2
        color: root.groupColor
    }

    MatusIcon {
        id: icon

        anchors.centerIn: parent
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.pixelSize: Theming.iconSize
        text: root.networkIcon
        color: root.networkColor

        Behavior on color {
            MatusBarColorAnimation {}
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Bar.Components

Item {
    id: root

    property string batteryStyle: MatusConfig.bar.island.battery.style
    property bool showPercentage: MatusConfig.bar.island.battery.showPercentage
    readonly property bool isMaterial: batteryStyle === "material"

    // Grouping contract (MatusBarIconWidget style)
    property string groupStyle: MatusConfig.bar.island.groupStyle
    property color groupColor: Theming.barGroupColor
    readonly property bool grouped: root.groupStyle === "segmented"
    readonly property bool ungrouped: root.groupStyle === "none"
    readonly property bool selfChrome: true

    readonly property int percentage: MatusBatteryService.percentage
    readonly property bool isCharging: MatusBatteryService.isCharging

    readonly property color batteryIconColor: {
        if (!MatusBatteryService.isPresent)
            return Theming.primary

        if (root.percentage < 20 && !root.isCharging)
            return Theming.error

        return Theming.primary
    }

    readonly property color simpleBatteryColor: root.isCharging ? Theming.primary : root.batteryIconColor

    readonly property real batteryBodyWidth: Math.round(28 * Theming.paddingMultiplier)
    readonly property real batteryBodyHeight: Math.round(16 * Theming.paddingMultiplier)
    readonly property int chipSize: Math.round(MatusConfig.bar.iconButtonSize * Theming.paddingMultiplier)
    // Seam clearance while riding the fused pill in segmented mode
    readonly property int padH: Math.round(8 * Theming.paddingMultiplier)
    readonly property bool chipVisible: !root.grouped && !root.ungrouped

    implicitWidth: {
        const content = loader.item ? loader.item.implicitWidth : Math.round(30 * Theming.paddingMultiplier)
        if (root.chipVisible)
            return root.showPercentage ? content + root.padH * 2 : Math.max(content, root.chipSize)
        return root.grouped ? content + root.padH * 2 : content
    }
    implicitHeight: root.grouped ? Theming.barPillHeight : root.chipVisible ? root.chipSize : loader.item ? loader.item.implicitHeight : Theming.barPillHeight
    width: implicitWidth
    height: implicitHeight

    Rectangle {
        visible: root.chipVisible
        anchors.fill: parent
        radius: height / 2
        color: root.groupColor
    }

    Loader {
        id: loader

        anchors.centerIn: parent
        sourceComponent: (root.isMaterial && MatusBatteryService.isPresent) ? materialBattery : simpleBattery
    }

    // Simple style: bare Android status glyph
    Component {
        id: simpleBattery

        RowLayout {
            spacing: Theming.spacingSm

            MatusIcon {
                Layout.alignment: Qt.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                // battery_android (horizontal) glyphs need to be larger
                font.pixelSize: MatusBatteryService.levelGlyph.startsWith("battery_android") ? Theming.iconSizeXl : Theming.iconSize
                text: MatusBatteryService.levelGlyph
                color: root.simpleBatteryColor

                Behavior on color {
                    MatusBarColorAnimation {}
                }
            }

            MatusText {
                visible: root.showPercentage && MatusBatteryService.isPresent
                Layout.alignment: Qt.AlignVCenter
                verticalAlignment: Text.AlignVCenter
                text: root.percentage + "%"
                color: Theming.surfaceOn
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.Medium
            }
        }
    }

    // Material style: shared rounded capsule gauge with external charging bolt
    Component {
        id: materialBattery

        MatusBatteryCapsule {
            percentage: root.percentage
            isCharging: root.isCharging
            showPercentage: root.showPercentage
            bodyWidth: root.batteryBodyWidth
            bodyHeight: root.batteryBodyHeight
            fillColor: root.batteryIconColor
        }
    }
}

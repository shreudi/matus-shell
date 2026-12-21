pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Modules.Bar.Popout
import qs.Modules.Bar.Popout.SystemMonitor.Components

Item {
    id: root

    property var bar: null
    property alias isOpen: overlay.isOpen

    readonly property int popupWidth: Math.round(497 * Theming.paddingMultiplier) // 110 RAM/DISK card + 387 metric region
    readonly property int popupMaxMargin: 80
    readonly property int verticalBuffer: Theming.panelPadding * 2 + overlay.overshootBuffer
    readonly property real maxHeight: !bar || !bar.screen ? 600 : Math.max(300, bar.screen.height - popupMaxMargin)
    readonly property real sessionMaxHeight: Math.min(maxHeight, estimateContentHeight() + verticalBuffer)

    // RAM/DISK card height derives from this (2x + spacing) so edges stay flush
    readonly property int cardHeight: Math.round(108 * Theming.paddingMultiplier)

    readonly property bool cpuWarning: MatusResourceService.cpuUsage >= MatusConfig.bar.widgets.monitors.cpuWarningThreshold
    readonly property bool memoryWarning: MatusResourceService.memUsage >= MatusConfig.bar.widgets.monitors.memoryWarningThreshold
    readonly property bool tempWarning: MatusResourceService.cpuTemp >= MatusConfig.bar.widgets.monitors.tempWarningThreshold
    readonly property bool gpuWarning: MatusGpuService.gpuUsage >= MatusConfig.bar.widgets.monitors.gpuWarningThreshold
    readonly property bool gpuTempWarning: MatusGpuService.gpuTemp >= MatusConfig.bar.widgets.monitors.gpuTempWarningThreshold

    // "zzZ" when runtime-suspended, "--" when driver cannot report
    readonly property string gpuUsageText: {
        if (MatusGpuService.gpuState === "sleeping")
            return "zzZ"
        if (MatusGpuService.gpuState === "unsupported")
            return "--"
        return Math.round(MatusGpuService.gpuUsage) + "%"
    }

    signal closeFinished

    function open() {
        MatusLogger.log("Mon", "Opening system monitor panel")
        overlay.open()
    }

    function close() {
        MatusLogger.log("Mon", "Closing system monitor panel")
        overlay.close()
    }

    function toggle() {
        overlay.toggle()
    }

    function estimateContentHeight() {
        return Theming.panelPadding * 2 + 2 * root.cardHeight + Theming.spacingMd
    }

    function isWarning(key) {
        if (key === "cpu")
            return root.cpuWarning
        if (key === "memory")
            return root.memoryWarning
        if (key === "temp")
            return root.tempWarning
        if (key === "gpuTemp")
            return root.gpuTempWarning
        return root.gpuWarning
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        cpuCard.resetEntrance()
        cpuTempCard.resetEntrance()
        gpuCard.resetEntrance()
        gpuTempCard.resetEntrance()
        ramDiskCard.resetEntrance()
        Qt.callLater(() => {
            cpuCard.startEntrance()
            cpuTempCard.startEntrance()
            gpuCard.startEntrance()
            gpuTempCard.startEntrance()
            ramDiskCard.startEntrance()
        })
    }

    Component.onCompleted: {
        if (isOpen) {
            cpuCard.resetEntrance()
            cpuTempCard.resetEntrance()
            gpuCard.resetEntrance()
            gpuTempCard.resetEntrance()
            ramDiskCard.resetEntrance()
            Qt.callLater(() => {
                cpuCard.startEntrance()
                cpuTempCard.startEntrance()
                gpuCard.startEntrance()
                gpuTempCard.startEntrance()
                ramDiskCard.startEntrance()
            })
        }
    }

    anchors.fill: parent

    BarPopout {
        id: overlay

        bar: root.bar
        toggleWidgetId: "systemMonitor"
        popupWidth: root.popupWidth
        popupHeight: root.sessionMaxHeight
        contentHeight: contentInner.implicitHeight + Theming.panelPadding * 2
        onCloseRequested: root.close()
        onCloseFinished: root.closeFinished()

        RowLayout {
            id: contentInner

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theming.panelPadding
            spacing: Theming.spacingMd
            focus: true

            // Column 1: CPU Usage (blue bg) & GPU Temp (dark bg)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1.8
                spacing: Theming.spacingMd

                UsagesCard {
                    id: cpuCard

                    Layout.fillWidth: true
                    Layout.preferredHeight: root.cardHeight
                    isOpen: root.isOpen
                    label: "CPU Usage"
                    valueText: Math.round(MatusResourceService.cpuUsage) + "%"
                    fillLevel: MatusResourceService.cpuUsage / 100
                    shapePreset: MaterialShape.Shape.Gem
                    iconName: "memory"
                    isWarning: root.isWarning("cpu")
                }

                TempCard {
                    id: gpuTempCard

                    Layout.fillWidth: true
                    Layout.preferredHeight: root.cardHeight
                    isOpen: root.isOpen
                    label: "GPU Temp"
                    value: MatusGpuService.gpuTemp
                    valueText: MatusGpuService.gpuTemp > 0 ? "" : "--"
                    iconName: "device_thermostat"
                    isWarning: root.isWarning("gpuTemp")
                }
            }

            // Column 2: CPU Temp (dark bg) & GPU Usage (blue bg)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1.8
                spacing: Theming.spacingMd

                TempCard {
                    id: cpuTempCard

                    Layout.fillWidth: true
                    Layout.preferredHeight: root.cardHeight
                    isOpen: root.isOpen
                    label: "CPU Temp"
                    value: MatusResourceService.cpuTemp
                    iconName: "thermostat"
                    isWarning: root.isWarning("temp")
                }

                UsagesCard {
                    id: gpuCard

                    Layout.fillWidth: true
                    Layout.preferredHeight: root.cardHeight
                    isOpen: root.isOpen
                    label: "GPU Usage"
                    valueText: root.gpuUsageText
                    fillLevel: MatusGpuService.gpuReporting ? MatusGpuService.gpuUsage / 100 : 0
                    shapePreset: MaterialShape.Shape.Slanted
                    iconName: "developer_board"
                    isWarning: root.isWarning("gpu")
                }
            }

            // Column 3: RAM & DISK tall card (dark bg)
            RamDiskCard {
                id: ramDiskCard

                Layout.preferredWidth: Math.round(110 * Theming.paddingMultiplier)
                Layout.preferredHeight: 2 * root.cardHeight + Theming.spacingMd
                isOpen: root.isOpen
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Modules.Background.BackgroundWidgets.Components

// Floating M3 shape resource gauges (CPU, RAM, GPU, Disk, Battery) without a background container.
BackgroundWidgetRoot {
    id: root

    property bool vertical: false
    property string cardType: ""
    property string style: MatusConfig.backgroundWidgets.expressiveResources.style || "material"

    readonly property real _screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real _screenHeight: root.Window.window ? root.Window.window.height : Screen.height
    readonly property bool _isWaveMode: (MatusConfig.backgroundWidgets.expressiveResources.fillMode ?? "wave") === "wave"
    readonly property bool _cpuWarning: MatusResourceService.cpuUsage >= MatusConfig.bar.widgets.monitors.cpuWarningThreshold || (MatusResourceService.cpuTemp >= MatusConfig.bar.widgets.monitors.tempWarningThreshold && MatusResourceService.cpuTemp > 0)
    readonly property bool _memWarning: MatusResourceService.memUsage >= MatusConfig.bar.widgets.monitors.memoryWarningThreshold
    readonly property bool _gpuWarning: MatusGpuService.gpuAvailable && (MatusGpuService.gpuUsage >= MatusConfig.bar.widgets.monitors.gpuWarningThreshold || (MatusGpuService.gpuTemp >= MatusConfig.bar.widgets.monitors.gpuTempWarningThreshold && MatusGpuService.gpuTemp > 0))

    property real _phase: 0

    widgetScale: MatusConfig.backgroundWidgets.expressiveResources.scale ?? 1.0

    implicitWidth: shapeGrid.implicitWidth
    implicitHeight: shapeGrid.implicitHeight
    width: implicitWidth
    height: implicitHeight

    // Shared single phase ticker across all shapes (only runs when wave animation is active)
    FrameAnimation {
        running: root.visible && root._isWaveMode
        onTriggered: root._phase += 0.04 * frameTime * 60
    }

    // Floating shape grid adapting to horizontal, vertical, or single free-form mode
    Grid {
        id: shapeGrid

        anchors.left: parent.left
        anchors.top: parent.top
        columns: root.cardType !== "" ? 1 : (root.vertical ? 1 : 10)
        rows: root.cardType !== "" ? 1 : (root.vertical ? 10 : 1)
        spacing: root.cardType !== "" ? 0 : 16

        // CPU shape (Pentagon + temp badge)
        ExpressiveResourceShape {
            visible: root.cardType !== "" ? (root.cardType === "cpu") : MatusConfig.backgroundWidgets.expressiveResources.showCpu
            style: root.style
            renderScale: root.renderScale
            effectiveScale: root.effectiveScale
            canvasX: root.visualCanvasX + x * root.effectiveScale
            canvasY: root.visualCanvasY + y * root.effectiveScale
            screenWidth: root._screenWidth
            screenHeight: root._screenHeight
            shape: MaterialShape.Shape.Pentagon
            iconName: "memory"
            valuePercent: MatusResourceService.cpuUsage
            badgeText: MatusResourceService.cpuTemp > 0 ? MatusResourceService.cpuTemp + "°C" : ""
            badgeWarning: MatusResourceService.cpuTemp >= MatusConfig.bar.widgets.monitors.tempWarningThreshold && MatusResourceService.cpuTemp > 0
            isWarning: root._cpuWarning
            waveEnabled: root._isWaveMode
            phase: root._phase
            containerColor: Theming.primaryContainer
            accentColor: Theming.primary
            valueColor: Theming.primaryContainerOn
        }

        // RAM shape (Slanted squircle)
        ExpressiveResourceShape {
            visible: root.cardType !== "" ? (root.cardType === "ram") : MatusConfig.backgroundWidgets.expressiveResources.showRam
            style: root.style
            renderScale: root.renderScale
            effectiveScale: root.effectiveScale
            canvasX: root.visualCanvasX + x * root.effectiveScale
            canvasY: root.visualCanvasY + y * root.effectiveScale
            screenWidth: root._screenWidth
            screenHeight: root._screenHeight
            shape: MaterialShape.Shape.Slanted
            iconName: "memory_alt"
            valuePercent: MatusResourceService.memUsage
            isWarning: root._memWarning
            waveEnabled: root._isWaveMode
            phase: root._phase + 1.1
            containerColor: Theming.tertiaryContainer
            accentColor: Theming.tertiary
            valueColor: Theming.tertiaryContainerOn
        }

        // GPU shape (4-sided cookie + temp badge)
        ExpressiveResourceShape {
            visible: root.cardType !== "" ? (root.cardType === "gpu") : MatusConfig.backgroundWidgets.expressiveResources.showGpu
            style: root.style
            renderScale: root.renderScale
            effectiveScale: root.effectiveScale
            canvasX: root.visualCanvasX + x * root.effectiveScale
            canvasY: root.visualCanvasY + y * root.effectiveScale
            screenWidth: root._screenWidth
            screenHeight: root._screenHeight
            shape: MaterialShape.Shape.Cookie4Sided
            iconName: "developer_board"
            valuePercent: MatusGpuService.gpuUsage
            badgeText: MatusGpuService.gpuTemp > 0 ? MatusGpuService.gpuTemp + "°C" : ""
            badgeWarning: MatusGpuService.gpuAvailable && MatusGpuService.gpuTemp >= MatusConfig.bar.widgets.monitors.gpuTempWarningThreshold && MatusGpuService.gpuTemp > 0
            isWarning: root._gpuWarning
            waveEnabled: root._isWaveMode
            phase: root._phase + 2.2
            containerColor: Theming.secondaryContainer
            accentColor: Theming.secondary
            valueColor: Theming.secondaryContainerOn
        }

        // Disk shape (Gem rounded hexagon)
        ExpressiveResourceShape {
            visible: root.cardType !== "" ? (root.cardType === "disk") : MatusConfig.backgroundWidgets.expressiveResources.showDisk
            style: root.style
            renderScale: root.renderScale
            effectiveScale: root.effectiveScale
            canvasX: root.visualCanvasX + x * root.effectiveScale
            canvasY: root.visualCanvasY + y * root.effectiveScale
            screenWidth: root._screenWidth
            screenHeight: root._screenHeight
            shape: MaterialShape.Shape.Gem
            iconName: "storage"
            valuePercent: MatusResourceService.diskUsage
            isWarning: MatusResourceService.diskUsage >= 90
            waveEnabled: root._isWaveMode
            phase: root._phase + 3.3
            containerColor: Theming.secondaryContainer
            accentColor: Theming.secondary
            valueColor: Theming.secondaryContainerOn
        }

        // Battery shape (6-sided cookie)
        ExpressiveResourceShape {
            visible: root.cardType !== "" ? (root.cardType === "battery") : MatusConfig.backgroundWidgets.expressiveResources.showBattery
            style: root.style
            renderScale: root.renderScale
            effectiveScale: root.effectiveScale
            canvasX: root.visualCanvasX + x * root.effectiveScale
            canvasY: root.visualCanvasY + y * root.effectiveScale
            screenWidth: root._screenWidth
            screenHeight: root._screenHeight
            shape: MaterialShape.Shape.Cookie6Sided
            iconName: !MatusBatteryService.isPresent ? "power" : (MatusBatteryService.isCharging ? "battery_charging_full" : (MatusBatteryService.percentage <= 20 ? "battery_alert" : (MatusBatteryService.percentage <= 50 ? "battery_4_bar" : "battery_full")))
            valuePercent: !MatusBatteryService.isPresent ? 100 : MatusBatteryService.percentage
            badgeText: !MatusBatteryService.isPresent ? "AC" : (MatusBatteryService.isCharging ? "CHG" : "")
            isWarning: MatusBatteryService.isPresent && !MatusBatteryService.isCharging && MatusBatteryService.percentage <= 15
            waveEnabled: root._isWaveMode
            phase: root._phase + 4.4
            containerColor: Theming.primaryContainer
            accentColor: Theming.primary
            valueColor: Theming.primaryContainerOn
        }
    }
}

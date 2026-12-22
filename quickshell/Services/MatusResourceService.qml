pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Core
import qs.Services

// Hardware resource metrics fed by the Go daemon.
Item {
    id: root

    property int cpuUsage: 0
    property int memUsage: 0
    property int diskUsage: 0
    property int cpuTemp: 0
    property int memUsedMb: 0
    property int memTotalMb: 0
    property real diskTotalGb: 0
    property real diskUsedGb: 0

    readonly property bool _isPopoutOpen: MatusOverlays.activeOverlay !== null && MatusOverlays.activeOverlay.toggleWidgetId === "systemMonitor"

    // Demand signals mirror the surfaces' own gating (BarContent layouts, BackgroundWidgets loaders).
    readonly property bool _barMonitorVisible: MatusConfig.bar.leftLayout.indexOf("systemMonitor") >= 0 || MatusConfig.bar.middleLayout.indexOf("systemMonitor") >= 0 || MatusConfig.bar.rightLayout.indexOf("systemMonitor") >= 0
    readonly property bool _primaryFullscreen: Quickshell.screens.length > 0 && MatusHyprlandState.isMonitorFullscreen(Hyprland.monitorFor(Quickshell.screens[0]))
    readonly property bool _primaryEditPresented: Quickshell.screens.length > 0 && MatusEditMode.presented && MatusEditMode.monitor === Quickshell.screens[0].name
    readonly property bool _backgroundLoadable: MatusOverlays.shellReady && MatusConfig.configLoaded && MatusConfig.backgroundWidgets.enabled && (!_primaryFullscreen || _primaryEditPresented)
    readonly property bool _resourcesWidgetVisible: MatusConfig.backgroundWidgets.resources.enabled && (!MatusConfig.backgroundWidgets.resources.freePositioning || MatusConfig.backgroundWidgets.resources.showCpu || MatusConfig.backgroundWidgets.resources.showRam || MatusConfig.backgroundWidgets.resources.showGpu || MatusConfig.backgroundWidgets.resources.showDisk || MatusConfig.backgroundWidgets.resources.showBattery)
    readonly property bool _expressiveResourcesVisible: MatusConfig.backgroundWidgets.expressiveResources.enabled && (!MatusConfig.backgroundWidgets.expressiveResources.freePositioning || MatusConfig.backgroundWidgets.expressiveResources.showCpu || MatusConfig.backgroundWidgets.expressiveResources.showRam || MatusConfig.backgroundWidgets.expressiveResources.showGpu || MatusConfig.backgroundWidgets.expressiveResources.showDisk || MatusConfig.backgroundWidgets.expressiveResources.showBattery)
    readonly property bool _backgroundResourcesVisible: _backgroundLoadable && (_resourcesWidgetVisible || _expressiveResourcesVisible)

    // Demand-driven sampling: 1s while popout open, 10s for visible surfaces, paused otherwise
    readonly property int _desiredIntervalMs: _isPopoutOpen ? 1000 : (_barMonitorVisible || _backgroundResourcesVisible) ? 10000 : 0

    function _sendDesiredInterval() {
        if (!MatusDaemonService.isConnected)
            return
        MatusDaemonService.send("set_metrics_interval", {
            "intervalMs": _desiredIntervalMs
        })
        if (_desiredIntervalMs > 0)
            MatusDaemonService.send("get_metrics")
    }

    on_DesiredIntervalMsChanged: _sendDesiredInterval()

    Component.onCompleted: {
        MatusDaemonService.subscribe("metrics", function (data) {
            if (!data)
                return
            if (data.cpu) {
                root.cpuUsage = data.cpu.usage ?? 0
                root.cpuTemp = data.cpu.temp ?? 0
            }

            if (data.memory) {
                root.memUsage = data.memory.usage ?? 0
                root.memUsedMb = data.memory.usedMb ?? 0
                root.memTotalMb = data.memory.totalMb ?? 0
            }

            if (data.disk) {
                root.diskUsage = data.disk.usage ?? 0
                root.diskUsedGb = data.disk.usedGb ?? 0
                root.diskTotalGb = data.disk.totalGb ?? 0
            }
        })
        MatusDaemonService.subscribeConnected(function () {
            root._sendDesiredInterval()
        })
    }
}

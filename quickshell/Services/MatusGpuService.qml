pragma Singleton
pragma ComponentBehavior: Bound

import "../Core/MatusEqual.js" as MatusEqual
import QtQuick
import qs.Core
import qs.Services

// GPU usage and temperature metrics fed by the Go daemon (matus).
Item {
    id: root

    property int gpuUsage: 0
    property int gpuTemp: 0
    property string gpuType: "detecting" // "detecting" | "nvidia" | "generic" | "none"
    readonly property bool gpuAvailable: gpuType === "nvidia" || gpuType === "generic"
    property string gpuState: "active" // "active" | "sleeping" | "unsupported"
    readonly property bool gpuReporting: gpuState === "active"
    property var gpuList: []
    readonly property int gpuCount: gpuList.length
    readonly property int selectedIndex: gpuCount > 0 ? Math.max(0, Math.min(MatusConfig.bar.widgets.monitors.gpuSelection || 0, gpuCount - 1)) : 0
    readonly property var selectedGpu: gpuCount > 0 ? gpuList[selectedIndex] : null
    readonly property string gpuName: selectedGpu ? selectedGpu.name : ""

    function commitSample(usage, temp) {
        if (!isNaN(usage))
            root.gpuUsage = Math.max(0, Math.min(100, usage))
        if (!isNaN(temp))
            root.gpuTemp = temp
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("metrics", function (data) {
            if (!data || !data.gpu)
                return
            var gpu = data.gpu
            root.gpuType = gpu.type || "none"
            if (gpu.state && gpu.state !== root.gpuState)
                MatusLogger.log("Gpu", "Sampling state: " + root.gpuState + " -> " + gpu.state)
            root.gpuState = gpu.state || "active"
            // Arrays from metrics arrive as V4Sequence where Array.isArray() is false.
            if (gpu.list && !MatusEqual.objectArrayEqual(root.gpuList, gpu.list))
                root.gpuList = gpu.list

            if (gpu.available)
                root.commitSample(gpu.usage, gpu.temp)
            else
                root.commitSample(0, 0)

            if (gpu.selectedIndex !== undefined && root.gpuCount >= 2 && gpu.selectedIndex !== root.selectedIndex) {
                MatusDaemonService.send("set_gpu_selection", {
                    "index": root.selectedIndex
                })
            }
        })
    }

    Connections {
        function onGpuSelectionChanged() {
            if (root.gpuCount < 2)
                return
            root.gpuUsage = 0
            root.gpuTemp = 0
            MatusDaemonService.send("set_gpu_selection", {
                "index": root.selectedIndex
            })
            MatusLogger.log("Gpu", "Monitored GPU switched to index " + root.selectedIndex + ": " + root.gpuName)
        }

        target: MatusConfig.bar.widgets.monitors
    }
}

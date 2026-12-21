import QtQuick
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    title: "System Monitor Settings"
    isSubPage: true

    // Prime the GPU list on open/reconnect so the picker exists even while demand-paused.
    Component.onCompleted: {
        if (MatusDaemonService.isConnected)
            MatusDaemonService.send("get_metrics")
    }

    Connections {
        function onIsConnectedChanged() {
            if (MatusDaemonService.isConnected)
                MatusDaemonService.send("get_metrics")
        }

        target: MatusDaemonService
    }

    HubSectionHeader {
        text: "Styling"
        first: true
    }

    MatusConnectedRow {
        interactive: false
        iconName: "palette"
        title: "Style"
        active: true
        subtitle: MatusConfig.bar.widgets.monitors.style === "filled" ? "Solid disc with a pie-slice fill" : MatusConfig.bar.widgets.monitors.style === "simple" ? "Just icon and percentage" : "Gapped progress arcs with round caps"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Filled", "Outline", "Simple"]
                currentIndex: MatusConfig.bar.widgets.monitors.style === "outline" ? 1 : MatusConfig.bar.widgets.monitors.style === "simple" ? 2 : 0
                onSelected: function (index) {
                    const style = ["filled", "outline", "simple"][index]
                    MatusConfig.bar.widgets.monitors.style = style
                    MatusLogger.log("Set", "Monitor style: " + style)
                }
            }
        ]
    }

    MatusToggleRow {
        iconName: "percent"
        title: "Show percentage"
        active: MatusConfig.bar.widgets.monitors.showValue
        subtitle: MatusConfig.bar.widgets.monitors.showValue ? "Display usage % next to each ring" : "Show rings only"
        checked: MatusConfig.bar.widgets.monitors.showValue
        configKey: "bar.widgets.monitors.showValue"
    }

    MatusToggleRow {
        iconName: "animation"
        title: "Animate percentage"
        active: MatusConfig.bar.widgets.monitors.showValue
        subtitle: MatusConfig.bar.widgets.monitors.animateValue ? "Percentage slides in on each update" : "Percentage updates instantly"
        checked: MatusConfig.bar.widgets.monitors.animateValue
        configKey: "bar.widgets.monitors.animateValue"
    }

    MatusToggleRow {
        iconName: "text_fields"
        title: "Percentage only"
        active: MatusConfig.bar.widgets.monitors.showValue
        subtitle: MatusConfig.bar.widgets.monitors.percentageOnly ? "Only percentage, no icon or ring" : "Keep icon or ring with percentage"
        checked: MatusConfig.bar.widgets.monitors.percentageOnly
        configKey: "bar.widgets.monitors.percentageOnly"
    }

    HubSectionHeader {
        text: "Enabled Monitors"
    }

    MatusToggleRow {
        iconName: "memory"
        title: "CPU Usage ring"
        active: MatusConfig.bar.widgets.monitors.showCpu
        subtitle: MatusConfig.bar.widgets.monitors.showCpu ? "Show the CPU usage ring on the bar" : "Hide the CPU usage ring"
        checked: MatusConfig.bar.widgets.monitors.showCpu
        configKey: "bar.widgets.monitors.showCpu"
    }

    MatusToggleRow {
        iconName: "thermostat"
        title: "CPU Temperature ring"
        active: MatusConfig.bar.widgets.monitors.showTemp
        subtitle: MatusConfig.bar.widgets.monitors.showTemp ? "Show the CPU temperature ring on the bar" : "Hide the CPU temperature ring"
        checked: MatusConfig.bar.widgets.monitors.showTemp
        configKey: "bar.widgets.monitors.showTemp"
    }

    MatusToggleRow {
        iconName: "memory_alt"
        title: "Memory ring"
        active: MatusConfig.bar.widgets.monitors.showMemory
        subtitle: MatusConfig.bar.widgets.monitors.showMemory ? "Show the memory usage ring on the bar" : "Hide the memory usage ring"
        checked: MatusConfig.bar.widgets.monitors.showMemory
        configKey: "bar.widgets.monitors.showMemory"
    }

    // GPU picker.
    MatusConnectedRow {
        visible: MatusGpuService.gpuCount > 0
        interactive: false
        iconName: "developer_board"
        title: "Monitored GPU"
        active: true
        subtitle: MatusGpuService.gpuName

        rightChildren: [
            MatusSplitButton {
                mode: MatusSplitButton.Mode.TextOnly
                customWidth: Math.round(200 * Theming.paddingMultiplier)
                // Reads gpuCount and gpuList[i].name so probe updates re-evaluate
                model: {
                    var items = []
                    var count = MatusGpuService.gpuCount
                    for (var i = 0; i < count; i++)
                        items.push(MatusGpuService.gpuList[i].name)
                    return items
                }
                currentIndex: MatusGpuService.selectedIndex
                onSelected: function (index) {
                    MatusConfig.bar.widgets.monitors.gpuSelection = index
                    var gpu = MatusGpuService.gpuList[index]
                    MatusLogger.log("Set", "Monitored GPU: " + (gpu ? gpu.name : ""))
                }
            }
        ]
    }

    MatusToggleRow {
        iconName: "developer_board"
        title: "GPU Usage ring"
        active: MatusConfig.bar.widgets.monitors.showGpu
        subtitle: MatusConfig.bar.widgets.monitors.showGpu ? "Show the GPU usage ring on the bar" : "Hide the GPU usage ring"
        checked: MatusConfig.bar.widgets.monitors.showGpu
        configKey: "bar.widgets.monitors.showGpu"
    }

    MatusToggleRow {
        iconName: "device_thermostat"
        title: "GPU Temperature ring"
        active: MatusConfig.bar.widgets.monitors.showGpuTemp
        subtitle: MatusConfig.bar.widgets.monitors.showGpuTemp ? "Show the GPU temperature ring on the bar" : "Hide the GPU temperature ring"
        checked: MatusConfig.bar.widgets.monitors.showGpuTemp
        configKey: "bar.widgets.monitors.showGpuTemp"
    }

    HubSectionHeader {
        text: "Warning Thresholds"
    }

    MatusStepperRow {
        title: "CPU warning threshold"
        subtitle: "CPU ring turns red above this usage"
        iconName: "warning"
        configKey: "bar.widgets.monitors.cpuWarningThreshold"
        defaultValue: 90
        value: MatusConfig.bar.widgets.monitors.cpuWarningThreshold
        from: 50
        to: 100
        stepSize: 5
        suffix: "%"
    }

    MatusStepperRow {
        title: "Memory warning threshold"
        subtitle: "Memory ring turns red above this usage"
        iconName: "warning"
        configKey: "bar.widgets.monitors.memoryWarningThreshold"
        defaultValue: 95
        value: MatusConfig.bar.widgets.monitors.memoryWarningThreshold
        from: 50
        to: 100
        stepSize: 5
        suffix: "%"
    }

    MatusStepperRow {
        title: "Temperature warning threshold"
        subtitle: "Temperature ring turns red above this CPU temp"
        iconName: "warning"
        configKey: "bar.widgets.monitors.tempWarningThreshold"
        defaultValue: 80
        value: MatusConfig.bar.widgets.monitors.tempWarningThreshold
        from: 50
        to: 110
        stepSize: 5
        suffix: "°"
    }

    MatusStepperRow {
        title: "GPU warning threshold"
        subtitle: "GPU ring turns red above this usage"
        iconName: "warning"
        configKey: "bar.widgets.monitors.gpuWarningThreshold"
        defaultValue: 90
        value: MatusConfig.bar.widgets.monitors.gpuWarningThreshold
        from: 50
        to: 100
        stepSize: 5
        suffix: "%"
    }

    MatusStepperRow {
        title: "GPU temperature warning threshold"
        subtitle: "GPU temperature ring turns red above this temp"
        iconName: "warning"
        configKey: "bar.widgets.monitors.gpuTempWarningThreshold"
        defaultValue: 80
        value: MatusConfig.bar.widgets.monitors.gpuTempWarningThreshold
        from: 50
        to: 110
        stepSize: 5
        suffix: "°"
    }
}

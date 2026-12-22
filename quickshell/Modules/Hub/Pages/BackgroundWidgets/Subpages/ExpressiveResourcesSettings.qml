pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// Expressive resources settings — enable toggle, layout orientation, fill style, and per-shape toggles.
HubPageBase {
    id: root

    readonly property var _fillModeModel: [
        {
            "text": "Wave",
            "icon": "waves",
            "value": "wave"
        },
        {
            "text": "Flat",
            "icon": "align_vertical_bottom",
            "value": "flat"
        }
    ]

    readonly property var _styleModel: [
        {
            "text": "Wallpaper",
            "value": "wallpaper"
        },
        {
            "text": "Material",
            "value": "material"
        },
        {
            "text": "Blur",
            "value": "blur"
        }
    ]

    function _fillModeIndex(): int {
        var mode = MatusConfig.backgroundWidgets.expressiveResources.fillMode || "wave"
        for (let i = 0; i < _fillModeModel.length; i++) {
            if (_fillModeModel[i].value === mode)
                return i
        }
        return 0
    }

    function _styleIndex(): int {
        var s = MatusConfig.backgroundWidgets.expressiveResources.style || "material"
        for (let i = 0; i < _styleModel.length; i++) {
            if (_styleModel[i].value === s)
                return i
        }
        return 1
    }

    title: "Expressive Resources Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Expressive Resources"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.expressiveResources.enabled"
        iconName: "shapes"
        title: "Expressive resources"
        subtitle: "Floating M3 shape hardware usage gauges"
        active: MatusConfig.backgroundWidgets.expressiveResources.enabled
        checked: MatusConfig.backgroundWidgets.expressiveResources.enabled
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.expressiveResources.enabled
        configKey: "backgroundWidgets.expressiveResources.freePositioning"
        iconName: "dashboard_customize"
        title: "Free positioning"
        subtitle: "Drag and position each shape gauge freely across the desktop"
        active: MatusConfig.backgroundWidgets.expressiveResources.freePositioning
        checked: MatusConfig.backgroundWidgets.expressiveResources.freePositioning
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.expressiveResources.enabled && !MatusConfig.backgroundWidgets.expressiveResources.freePositioning
        configKey: "backgroundWidgets.expressiveResources.vertical"
        iconName: "view_column"
        title: "Vertical layout"
        subtitle: "Stack shape gauges vertically instead of in a row"
        active: MatusConfig.backgroundWidgets.expressiveResources.vertical
        checked: MatusConfig.backgroundWidgets.expressiveResources.vertical
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.expressiveResources.enabled
        interactive: false
        iconName: "waves"
        title: "Fill style"
        subtitle: "Animated liquid wave or flat level fill"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._fillModeModel
                currentIndex: root._fillModeIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.expressiveResources.fillMode = root._fillModeModel[index].value
                    MatusLogger.log("Set", "Expressive resources fill mode: " + root._fillModeModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.expressiveResources.enabled
        interactive: false
        iconName: "category"
        title: "Preset"
        subtitle: "Wallpaper, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._styleModel
                currentIndex: root._styleIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.expressiveResources.style = root._styleModel[index].value
                    MatusLogger.log("Set", "Expressive resources preset: " + root._styleModel[index].value)
                }
            }
        ]
    }

    HubSectionHeader {
        visible: MatusConfig.backgroundWidgets.expressiveResources.enabled
        text: "Shapes"
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.expressiveResources.enabled
        configKey: "backgroundWidgets.expressiveResources.showCpu"
        iconName: "memory"
        title: "Processor (CPU)"
        subtitle: "CPU load percentage and core temperature"
        active: MatusConfig.backgroundWidgets.expressiveResources.showCpu
        checked: MatusConfig.backgroundWidgets.expressiveResources.showCpu
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.expressiveResources.enabled
        configKey: "backgroundWidgets.expressiveResources.showRam"
        iconName: "memory_alt"
        title: "Memory (RAM)"
        subtitle: "Memory usage percentage"
        active: MatusConfig.backgroundWidgets.expressiveResources.showRam
        checked: MatusConfig.backgroundWidgets.expressiveResources.showRam
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.expressiveResources.enabled
        configKey: "backgroundWidgets.expressiveResources.showGpu"
        iconName: "developer_board"
        title: "Graphics (GPU)"
        subtitle: "GPU utilization and temperature"
        active: MatusConfig.backgroundWidgets.expressiveResources.showGpu
        checked: MatusConfig.backgroundWidgets.expressiveResources.showGpu
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.expressiveResources.enabled
        configKey: "backgroundWidgets.expressiveResources.showDisk"
        iconName: "storage"
        title: "Storage (Disk)"
        subtitle: "Primary disk utilization"
        active: MatusConfig.backgroundWidgets.expressiveResources.showDisk
        checked: MatusConfig.backgroundWidgets.expressiveResources.showDisk
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.expressiveResources.enabled
        configKey: "backgroundWidgets.expressiveResources.showBattery"
        iconName: "battery_charging_full"
        title: "Battery"
        subtitle: "Laptop battery percentage and charging state"
        active: MatusConfig.backgroundWidgets.expressiveResources.showBattery
        checked: MatusConfig.backgroundWidgets.expressiveResources.showBattery
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// Resources settings — enable toggle, layout orientation, fill style, and per-card toggles.
HubPageBase {
    id: root

    readonly property var _fillModeModel: [
        {
            "text": "Wave",
            "icon": "waves",
            "value": "wave"
        },
        {
            "text": "Linear",
            "icon": "align_vertical_bottom",
            "value": "linear"
        },
        {
            "text": "Shape",
            "icon": "shapes",
            "value": "shape"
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

    function _fillModeIndex() {
        var mode = MatusConfig.backgroundWidgets.resources.fillMode || "wave"
        for (let i = 0; i < _fillModeModel.length; i++) {
            if (_fillModeModel[i].value === mode)
                return i
        }
        return 0
    }

    function _styleIndex() {
        var s = MatusConfig.backgroundWidgets.resources.style || "material"
        for (let i = 0; i < _styleModel.length; i++) {
            if (_styleModel[i].value === s)
                return i
        }
        return 1
    }

    title: "System Resources Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "System Resources"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.resources.enabled"
        iconName: "monitoring"
        title: "System resources"
        subtitle: "Hardware usage and stat cards"
        active: MatusConfig.backgroundWidgets.resources.enabled
        checked: MatusConfig.backgroundWidgets.resources.enabled
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.resources.enabled
        configKey: "backgroundWidgets.resources.freePositioning"
        iconName: "dashboard_customize"
        title: "Free positioning"
        subtitle: "Drag and position each resource card freely across the desktop"
        active: MatusConfig.backgroundWidgets.resources.freePositioning
        checked: MatusConfig.backgroundWidgets.resources.freePositioning
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.resources.enabled && !MatusConfig.backgroundWidgets.resources.freePositioning
        configKey: "backgroundWidgets.resources.vertical"
        iconName: "view_column"
        title: "Vertical layout"
        subtitle: "Stack stat cards vertically instead of in a row"
        active: MatusConfig.backgroundWidgets.resources.vertical
        checked: MatusConfig.backgroundWidgets.resources.vertical
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.resources.enabled
        interactive: false
        iconName: "waves"
        title: "Fill style"
        subtitle: "Animated wave, smooth linear level, or morphing M3 shape"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._fillModeModel
                currentIndex: root._fillModeIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.resources.fillMode = root._fillModeModel[index].value
                    MatusLogger.log("Set", "Resources fill mode: " + root._fillModeModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.resources.enabled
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
                    MatusConfig.backgroundWidgets.resources.style = root._styleModel[index].value
                    MatusLogger.log("Set", "Resources preset: " + root._styleModel[index].value)
                }
            }
        ]
    }

    HubSectionHeader {
        visible: MatusConfig.backgroundWidgets.resources.enabled
        text: "Cards"
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.resources.enabled
        configKey: "backgroundWidgets.resources.showCpu"
        iconName: "memory"
        title: "Processor (CPU)"
        subtitle: "CPU load percentage and core temperature"
        active: MatusConfig.backgroundWidgets.resources.showCpu
        checked: MatusConfig.backgroundWidgets.resources.showCpu
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.resources.enabled
        configKey: "backgroundWidgets.resources.showRam"
        iconName: "memory_alt"
        title: "Memory (RAM)"
        subtitle: "Memory usage and used/total gigabytes"
        active: MatusConfig.backgroundWidgets.resources.showRam
        checked: MatusConfig.backgroundWidgets.resources.showRam
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.resources.enabled
        configKey: "backgroundWidgets.resources.showGpu"
        iconName: "developer_board"
        title: "Graphics (GPU)"
        subtitle: "GPU utilization and temperature"
        active: MatusConfig.backgroundWidgets.resources.showGpu
        checked: MatusConfig.backgroundWidgets.resources.showGpu
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.resources.enabled
        configKey: "backgroundWidgets.resources.showDisk"
        iconName: "storage"
        title: "Storage (Disk)"
        subtitle: "Primary disk utilization and capacity"
        active: MatusConfig.backgroundWidgets.resources.showDisk
        checked: MatusConfig.backgroundWidgets.resources.showDisk
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.resources.enabled
        configKey: "backgroundWidgets.resources.showBattery"
        iconName: "battery_charging_full"
        title: "Battery"
        subtitle: "Laptop battery percentage and charging state"
        active: MatusConfig.backgroundWidgets.resources.showBattery
        checked: MatusConfig.backgroundWidgets.resources.showBattery
    }
}

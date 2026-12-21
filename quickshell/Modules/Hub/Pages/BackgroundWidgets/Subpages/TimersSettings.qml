pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// Timers settings — enable toggle, style preset, and vertical layout switch.
HubPageBase {
    id: root

    readonly property var _presetModel: [
        {
            "text": "Glass",
            "value": "glass"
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

    function _presetIndex() {
        var s = MatusConfig.backgroundWidgets.timers.style || "material"
        for (let i = 0; i < _presetModel.length; i++) {
            if (_presetModel[i].value === s)
                return i
        }
        return 1
    }

    title: "Productivity Timers Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Productivity Timers"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.timers.enabled"
        iconName: "timer"
        title: "Productivity timers"
        subtitle: "Pomodoro, stopwatch and countdown cards"
        active: MatusConfig.backgroundWidgets.timers.enabled
        checked: MatusConfig.backgroundWidgets.timers.enabled
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.timers.enabled
        interactive: false
        iconName: "category"
        title: "Preset"
        subtitle: "Ambient glass reflection, frosted blur or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._presetModel
                currentIndex: root._presetIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.timers.style = root._presetModel[index].value
                    MatusLogger.log("Set", "Timers preset: " + root._presetModel[index].value)
                }
            }
        ]
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.timers.enabled
        configKey: "backgroundWidgets.timers.vertical"
        iconName: "view_column"
        title: "Vertical layout"
        subtitle: "Stack the three timer cards instead of a row"
        active: MatusConfig.backgroundWidgets.timers.vertical
        checked: MatusConfig.backgroundWidgets.timers.vertical
    }
}

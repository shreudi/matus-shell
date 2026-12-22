pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Rows
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.BackgroundWidgets.Components

// Timers settings — enable toggle, style preset, and vertical layout switch.
HubPageBase {
    id: root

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

    WidgetStyleRow {
        visible: MatusConfig.backgroundWidgets.timers.enabled
        configNode: MatusConfig.backgroundWidgets.timers
        logLabel: "Timers preset"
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

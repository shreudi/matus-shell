import QtQuick
import qs.Core
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    title: "Clock Tools Settings"
    isSubPage: true

    MatusToggleRow {
        iconName: "timer"
        title: "Show icon"
        active: MatusConfig.bar.widgets.clockTools.showIcon
        subtitle: MatusConfig.bar.widgets.clockTools.showIcon ? "Tool icon displayed next to the time readout" : "Text readout only"
        checked: MatusConfig.bar.widgets.clockTools.showIcon
        configKey: "bar.widgets.clockTools.showIcon"
    }

    MatusToggleRow {
        iconName: "waving_hand"
        title: "Use greeting"
        active: MatusConfig.bar.widgets.clockTools.useGreeting
        subtitle: MatusConfig.bar.widgets.clockTools.useGreeting ? "Show greeting when idle" : "Show custom label or Clock tools when idle"
        checked: MatusConfig.bar.widgets.clockTools.useGreeting
        configKey: "bar.widgets.clockTools.useGreeting"
    }

    MatusTextInputRow {
        visible: !MatusConfig.bar.widgets.clockTools.useGreeting
        iconName: "edit"
        title: "Idle label"
        subtitle: "Leave empty to show Clock tools"
        active: MatusConfig.bar.widgets.clockTools.idleText !== ""
        inputText: MatusConfig.bar.widgets.clockTools.idleText
        placeholderText: "Clock tools"
        commitOnFocusLoss: true
        configKey: "bar.widgets.clockTools.idleText"
        defaultValue: ""
    }
}

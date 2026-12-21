import QtQuick
import qs.Core
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    // Humanized idle durations for subtitles (e.g. 300 → "5 minutes")
    function formatIdleDuration(seconds) {
        if (seconds < 60)
            return seconds + " seconds"
        const minutes = Math.round(seconds / 60)
        return minutes + " minute" + (minutes === 1 ? "" : "s")
    }

    title: "Idle Settings"
    isSubPage: true

    // Lock Section
    HubSectionHeader {
        first: true
        text: "Lock Settings"
    }

    MatusToggleRow {
        configKey: "services.idle.lockEnabled"
        iconName: "lock"
        title: "Auto Lock"
        subtitle: MatusConfig.services.idle.lockEnabled ? "After " + root.formatIdleDuration(MatusConfig.services.idle.lockTimeout) + " idle" : "Disabled"
        active: MatusConfig.services.idle.lockEnabled
        checked: MatusConfig.services.idle.lockEnabled
    }

    MatusStepperRow {
        title: "Lock Timeout"
        iconName: "schedule"
        configKey: "services.idle.lockTimeout"
        defaultValue: 180
        value: MatusConfig.services.idle.lockTimeout
        from: 10
        to: 3600
        stepSize: 10
        suffix: "s"
        enabled: MatusConfig.services.idle.lockEnabled
        active: MatusConfig.services.idle.lockEnabled
    }

    MatusToggleRow {
        configKey: "services.idle.lockBeforeSleep"
        iconName: "lock_clock"
        title: "Lock Before Sleep"
        subtitle: MatusConfig.services.idle.lockBeforeSleep ? "Locks screen on suspend and screen off" : "Disabled"
        active: MatusConfig.services.idle.lockBeforeSleep
        checked: MatusConfig.services.idle.lockBeforeSleep
    }

    // Screen Off Section
    HubSectionHeader {
        text: "Screen Off Settings"
    }

    MatusToggleRow {
        configKey: "services.idle.screenOffEnabled"
        iconName: "bedtime"
        title: "Screen Off"
        subtitle: MatusConfig.services.idle.screenOffEnabled ? "After " + root.formatIdleDuration(MatusConfig.services.idle.screenOffTimeout) + " idle" : "Disabled"
        active: MatusConfig.services.idle.screenOffEnabled
        checked: MatusConfig.services.idle.screenOffEnabled
    }

    MatusStepperRow {
        title: "Screen Off Timeout"
        iconName: "schedule"
        configKey: "services.idle.screenOffTimeout"
        defaultValue: 300
        value: MatusConfig.services.idle.screenOffTimeout
        from: 10
        to: 3600
        stepSize: 10
        suffix: "s"
        enabled: MatusConfig.services.idle.screenOffEnabled
        active: MatusConfig.services.idle.screenOffEnabled
    }

    // Suspend Section
    HubSectionHeader {
        text: "Suspend Settings"
    }

    MatusToggleRow {
        configKey: "services.idle.suspendEnabled"
        iconName: "power_settings_new"
        iconActiveName: "bedtime"
        title: "Auto Suspend"
        subtitle: MatusConfig.services.idle.suspendEnabled ? "After " + root.formatIdleDuration(MatusConfig.services.idle.suspendTimeout) + " idle" : "Disabled"
        active: MatusConfig.services.idle.suspendEnabled
        checked: MatusConfig.services.idle.suspendEnabled
    }

    MatusStepperRow {
        title: "Suspend Timeout"
        iconName: "schedule"
        configKey: "services.idle.suspendTimeout"
        defaultValue: 600
        value: MatusConfig.services.idle.suspendTimeout
        from: 10
        to: 3600
        stepSize: 10
        suffix: "s"
        enabled: MatusConfig.services.idle.suspendEnabled
        active: MatusConfig.services.idle.suspendEnabled
    }
}

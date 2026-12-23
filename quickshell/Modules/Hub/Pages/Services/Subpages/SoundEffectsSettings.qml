pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    title: "Sound Effects"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Sound Effects"
    }

    MatusToggleRow {
        configKey: "services.sound.enabled"
        iconName: checked ? "volume_up" : "volume_off"
        title: "System sound effects"
        subtitle: checked ? "Play feedback sounds for UI and system events (May increase RAM usage)" : "All shell sound effects muted"
        active: checked
        checked: MatusConfig.services.sound.enabled
    }

    HubSectionHeader {
        text: "Volume"
    }

    MatusSliderRow {
        updateOnRelease: true
        soundEnabled: false
        iconName: value === 0 ? "volume_off" : "tune"
        title: "UI & System Effects Volume"
        subtitle: value === 0 ? "Muted" : "Buttons, lockscreen, battery, and capture sounds"
        configKey: "services.sound.uiVolume"
        value: MatusConfig.services.sound.uiVolume
        minValue: 0
        maxValue: 100
        unit: "%"
        defaultValue: 50
        enabled: MatusConfig.services.sound.enabled
        onSliderValueChanged: MatusSoundService.playPreview(MatusSoundService.keys.uiTick)
    }

    MatusSliderRow {
        updateOnRelease: true
        soundEnabled: false
        iconName: value === 0 ? "volume_off" : "notifications_active"
        title: "Alerts & Timers Volume"
        subtitle: value === 0 ? "Muted" : "Timers, alarms, and notification chimes"
        configKey: "services.sound.alertsVolume"
        value: MatusConfig.services.sound.alertsVolume
        minValue: 0
        maxValue: 100
        unit: "%"
        defaultValue: 75
        enabled: MatusConfig.services.sound.enabled
        onSliderValueChanged: MatusSoundService.playPreview(MatusSoundService.keys.complete)
    }

    HubSectionHeader {
        text: "Categories"
    }

    MatusToggleRow {
        configKey: "services.sound.uiInteractions"
        iconName: "touch_app"
        title: "UI Interactions"
        subtitle: checked ? "Play subtle clicks, toggles, and slider ticks" : "Disabled"
        active: checked
        checked: MatusConfig.services.sound.uiInteractions
        enabled: MatusConfig.services.sound.enabled
    }

    MatusToggleRow {
        configKey: "services.sound.panels"
        iconName: "layers"
        title: "Panels & Overlays"
        subtitle: checked ? "Play subtle transition sounds when opening or closing panels" : "Disabled"
        active: checked
        checked: MatusConfig.services.sound.panels
        enabled: MatusConfig.services.sound.enabled
    }

    MatusToggleRow {
        configKey: "services.sound.overview"
        iconName: "dashboard"
        title: "Workspace Overview"
        subtitle: checked ? "Play sounds when opening or closing workspace overview" : "Disabled"
        active: checked
        checked: MatusConfig.services.sound.overview
        enabled: MatusConfig.services.sound.enabled
    }

    MatusToggleRow {
        configKey: "services.sound.lockUnlock"
        iconName: "lock"
        title: "Lock & Unlock"
        subtitle: checked ? "Play sounds when locking or unlocking the session" : "Disabled"
        active: checked
        checked: MatusConfig.services.sound.lockUnlock
        enabled: MatusConfig.services.sound.enabled
    }

    MatusToggleRow {
        configKey: "services.sound.powerBattery"
        iconName: "battery_charging_full"
        title: "Power & Battery"
        subtitle: checked ? "Play sounds for charger plug/unplug and low battery" : "Disabled"
        active: checked
        checked: MatusConfig.services.sound.powerBattery
        enabled: MatusConfig.services.sound.enabled
    }

    MatusToggleRow {
        configKey: "services.sound.captureRecording"
        iconName: "photo_camera"
        title: "Capture & Recording"
        subtitle: checked ? "Play sounds for screenshots, color picker, and screen recording" : "Disabled"
        active: checked
        checked: MatusConfig.services.sound.captureRecording
        enabled: MatusConfig.services.sound.enabled
    }

    MatusToggleRow {
        configKey: "services.sound.timersAlarms"
        iconName: "alarm"
        title: "Timers & Alarms"
        subtitle: checked ? "Play sounds when timers, pomodoros, or alarms finish" : "Disabled"
        active: checked
        checked: MatusConfig.services.sound.timersAlarms
        enabled: MatusConfig.services.sound.enabled
    }

    MatusToggleRow {
        configKey: "services.sound.notifications"
        iconName: "notifications"
        title: "Notifications"
        subtitle: checked ? "Play a chime on incoming notifications (muted during DND)" : "Disabled"
        active: checked
        checked: MatusConfig.services.sound.notifications
        enabled: MatusConfig.services.sound.enabled
    }
}

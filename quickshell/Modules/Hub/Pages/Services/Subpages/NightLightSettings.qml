pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    title: "Night Light Settings"
    isSubPage: true

    // Released when the Hub window is destroyed.
    MatusServiceRef {
        service: MatusNightLightService
    }

    // Status
    HubSectionHeader {
        first: true
        text: "Status"
    }

    MatusToggleRow {
        iconName: "bedtime_off"
        iconActiveName: "bedtime"
        title: "Night Light"
        subtitle: MatusNightLightService.available ? (MatusNightLightService.nightLightEnabled ? MatusNightLightService.currentTemp + "K" : "Disabled") : "Hyprsunset not found"
        active: MatusNightLightService.nightLightEnabled
        checked: MatusNightLightService.nightLightEnabled
        onToggled: MatusNightLightService.toggle()
    }

    MatusToggleRow {
        iconName: "bedtime"
        title: "Enable Now"
        enabled: MatusNightLightService.available && MatusNightLightService.nightLightEnabled
        subtitle: MatusNightLightService.scheduleOverride ? "Returns at next scheduled night" : "Apply night temperature now"
        active: MatusNightLightService.scheduleOverride
        checked: MatusNightLightService.scheduleOverride
        onToggled: MatusNightLightService.scheduleOverride ? MatusNightLightService.clearOverride() : MatusNightLightService.enableNow()
    }

    // Temperature
    HubSectionHeader {
        text: "Temperature"
    }

    MatusStepperRow {
        title: "Night Temperature"
        iconName: "bedtime"
        configKey: "services.nightLight.nightTemp"
        defaultValue: 4500
        value: MatusConfig.services.nightLight.nightTemp
        from: 2500
        to: 6500
        stepSize: 100
        suffix: "K"
        enabled: MatusNightLightService.available && MatusNightLightService.nightLightEnabled
        active: MatusNightLightService.available && MatusNightLightService.nightLightEnabled
        onValueModified: MatusNightLightService.applySettings()
    }

    MatusStepperRow {
        title: "Day Temperature"
        iconName: "light_mode"
        configKey: "services.nightLight.dayTemp"
        defaultValue: 6500
        value: MatusConfig.services.nightLight.dayTemp
        from: 2500
        to: 6500
        stepSize: 100
        suffix: "K"
        enabled: MatusNightLightService.available && MatusNightLightService.nightLightEnabled
        active: MatusNightLightService.available && MatusNightLightService.nightLightEnabled
        onValueModified: MatusNightLightService.applySettings()
    }

    // Schedule
    HubSectionHeader {
        text: "Schedule"
    }

    MatusToggleRow {
        configKey: "services.nightLight.autoSchedule"
        iconName: "wb_twilight"
        title: "Automatic Schedule"
        subtitle: MatusConfig.services.nightLight.autoSchedule ? "Sunset & sunrise from weather" : "Manual times below"
        active: MatusConfig.services.nightLight.autoSchedule
        checked: MatusConfig.services.nightLight.autoSchedule
        onToggled: MatusNightLightService.applySettings()
    }

    // Auto mode: read-only info rows showing the live weather times
    MatusConnectedRow {
        visible: MatusConfig.services.nightLight.autoSchedule
        active: true
        interactive: false
        title: "Night Starts At"
        subtitle: "Sunset · " + (MatusWeatherService.sunset || "--:--")
        iconName: "bedtime"
    }

    MatusConnectedRow {
        visible: MatusConfig.services.nightLight.autoSchedule
        active: true
        interactive: false
        title: "Day Starts At"
        subtitle: "Sunrise · " + (MatusWeatherService.sunrise || "--:--")
        iconName: "light_mode"
    }

    MatusTextInputRow {
        visible: !MatusConfig.services.nightLight.autoSchedule
        active: isModified
        title: "Night Starts At"
        iconName: "bedtime"
        enabled: MatusNightLightService.nightLightEnabled
        configKey: "services.nightLight.nightTime"
        defaultValue: "18:00"
        inputText: MatusConfig.services.nightLight.nightTime
        placeholderText: "HH:MM"
        inputEnabled: MatusNightLightService.nightLightEnabled
        onTextSubmitted: MatusNightLightService.applySettings()
        onResetClicked: MatusNightLightService.applySettings()

        inputValidator: RegularExpressionValidator {
            regularExpression: /^([01]?\d|2[0-3]):[0-5]\d$/
        }
    }

    MatusTextInputRow {
        visible: !MatusConfig.services.nightLight.autoSchedule
        active: isModified
        title: "Day Starts At"
        iconName: "light_mode"
        enabled: MatusNightLightService.nightLightEnabled
        configKey: "services.nightLight.dayTime"
        defaultValue: "06:00"
        inputText: MatusConfig.services.nightLight.dayTime
        placeholderText: "HH:MM"
        inputEnabled: MatusNightLightService.nightLightEnabled
        onTextSubmitted: MatusNightLightService.applySettings()
        onResetClicked: MatusNightLightService.applySettings()

        inputValidator: RegularExpressionValidator {
            regularExpression: /^([01]?\d|2[0-3]):[0-5]\d$/
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    title: "Smooth Clock Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Smooth Clock"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.clock.smooth.enabled"
        iconName: "schedule"
        title: "Smooth clock"
        subtitle: "Lockscreen-style digital clock layout"
        active: MatusConfig.backgroundWidgets.clock.smooth.enabled
        checked: MatusConfig.backgroundWidgets.clock.smooth.enabled
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.clock.smooth.enabled
        configKey: "backgroundWidgets.clock.smooth.showDateAndWeather"
        iconName: "calendar_today"
        title: "Date & weather"
        subtitle: "Show date and live weather information alongside time"
        active: MatusConfig.backgroundWidgets.clock.smooth.showDateAndWeather
        checked: MatusConfig.backgroundWidgets.clock.smooth.showDateAndWeather
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services

// Night light schedule and override service supervised by the Go daemon.
Item {
    id: root

    property bool nightLightEnabled: false
    property bool available: false
    property int currentTemp: 4500
    property string currentMode: "night"
    property bool scheduleOverride: false

    function _setEnabled(enabled: bool): void {
        root.nightLightEnabled = enabled
        if (MatusState.stateLoaded)
            MatusState.nightLightEnabled = enabled
    }

    function _setOverride(override: bool, untilMs: double): void {
        root.scheduleOverride = override
        if (MatusState.stateLoaded) {
            MatusState.nightLightScheduleOverride = override
            MatusState.nightLightOverrideUntil = override ? untilMs : 0
        }
    }

    // Sunset is empty until weather first loads; the 18:00 fallback in
    // determineMode/nextNightStart must not clear or re-expire a live override.
    function _scheduleKnown(): bool {
        return !MatusConfig.services.nightLight.autoSchedule || !isNaN(root.parseTime(MatusWeatherService.sunset, NaN))
    }

    function syncAndApply(): void {
        if (!MatusConfig.configLoaded || !MatusState.stateLoaded || !MatusDaemonService.isConnected)
            return
        root.nightLightEnabled = MatusState.nightLightEnabled
        var untilMs = MatusState.nightLightOverrideUntil
        var liveOverride = root.nightLightEnabled && MatusState.nightLightScheduleOverride && untilMs > Date.now()
        if (liveOverride && (!root._scheduleKnown() || root.determineMode() !== "night")) {
            root._setOverride(true, untilMs)
            root.currentMode = "night"
        } else {
            root._setOverride(false, 0)
        }
        MatusDaemonService.send("get_nightlight")
        root.applySettings()
    }

    // No-ops kept for MatusServiceRef compatibility; scheduleTimer stays active whenever enabled.
    function retain() {
    }

    function release() {
    }

    function setEnabled(enabled: bool): void {
        if (!root.available)
            return
        root._setEnabled(enabled)
        root._setOverride(false, 0)
        root.applySettings()
    }

    function toggle(): void {
        if (!root.available)
            return
        MatusLogger.log("NL", "Toggling night light")
        root.setEnabled(!root.nightLightEnabled)
    }

    function enableNow(): void {
        if (!root.available || !root.nightLightEnabled)
            return
        if (root._scheduleKnown() && root.determineMode() === "night")
            return
        MatusLogger.log("NL", "Enable now: on forcing night temperature")
        root._setOverride(true, root.nextNightStart())
        root.currentMode = "night"
        root.applySettings()
    }

    function clearOverride(): void {
        if (!root.scheduleOverride)
            return
        MatusLogger.log("NL", "Enable now: off clearing override")
        root._setOverride(false, 0)
        root.applySettings()
    }

    function applySettings(): void {
        if (!root.nightLightEnabled) {
            MatusDaemonService.send("set_nightlight", {
                "enabled": false
            })
            return
        }

        if (root.scheduleOverride) {
            if (root._scheduleKnown()) {
                var untilMs = root.nextNightStart()
                if (MatusState.stateLoaded && MatusState.nightLightOverrideUntil !== untilMs)
                    root._setOverride(true, untilMs)
            }
            root.currentMode = "night"
        } else {
            root.currentMode = root.determineMode()
        }

        root.currentTemp = root.getTargetTemp()
        MatusDaemonService.send("set_nightlight", {
            "enabled": true,
            "currentTemp": root.currentTemp,
            "currentMode": root.currentMode
        })
    }

    function parseTime(str, fallback) {
        var parts = (str || "").split(":")
        return parts.length === 2 ? parseInt(parts[0]) * 60 + parseInt(parts[1]) : fallback
    }

    function determineMode() {
        var now = new Date()
        var nowMins = now.getHours() * 60 + now.getMinutes()
        var auto = MatusConfig.services.nightLight.autoSchedule
        var nightMins = root.parseTime(auto ? MatusWeatherService.sunset : MatusConfig.services.nightLight.nightTime, 1080)
        var dayMins = root.parseTime(auto ? MatusWeatherService.sunrise : MatusConfig.services.nightLight.dayTime, 360)

        return (nightMins >= dayMins) ? (nowMins >= nightMins || nowMins < dayMins ? "night" : "day") : (nowMins >= nightMins && nowMins < dayMins ? "night" : "day")
    }

    function nextNightStart(): double {
        var auto = MatusConfig.services.nightLight.autoSchedule
        var nightMins = root.parseTime(auto ? MatusWeatherService.sunset : MatusConfig.services.nightLight.nightTime, 1080)
        if (isNaN(nightMins))
            nightMins = 1080
        var now = new Date()
        var candidate = new Date(now.getFullYear(), now.getMonth(), now.getDate(), Math.floor(nightMins / 60), nightMins % 60)
        if (candidate.getTime() <= now.getTime())
            candidate.setDate(candidate.getDate() + 1)
        return candidate.getTime()
    }

    function getTargetTemp() {
        return root.currentMode === "night" ? MatusConfig.services.nightLight.nightTemp : MatusConfig.services.nightLight.dayTemp
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("nightlight", function (data) {
            if (!data)
                return
            root.available = data.available ?? false
            // enabled stays local: MatusState is the source of truth, the daemon defaults it false on restart
            root.currentTemp = data.currentTemp || 4500
            root.currentMode = data.currentMode || "night"
        })
        MatusDaemonService.subscribeConnected(function () {
            root.syncAndApply()
        })
        root.syncAndApply()
    }

    Timer {
        id: scheduleTimer

        interval: 60000
        repeat: true
        running: root.nightLightEnabled && root.available
        onTriggered: {
            var newMode = root.determineMode()
            if (root.scheduleOverride && newMode === "night" && root._scheduleKnown()) {
                MatusLogger.log("NL", "Scheduled night started, clearing override")
                root._setOverride(false, 0)
            }
            if (newMode !== root.currentMode) {
                MatusLogger.log("NL", "Mode transition: " + root.currentMode + " -> " + newMode)
                root.applySettings()
            }
        }
    }

    Connections {
        function onConfigLoadedChanged() {
            root.syncAndApply()
        }

        target: MatusConfig
    }

    Connections {
        function onStateLoadedChanged() {
            root.syncAndApply()
        }

        target: MatusState
    }
}

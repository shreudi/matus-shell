pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Services

// Shared OSD detection model consumed by Modules/Osd and DynamicIsland.
Item {
    id: root

    // Progress OSD (volume / brightness / battery); value is clamped 0-100, zeroed while muted
    property bool progressActive: false
    property string progressIcon: "volume_up"
    property real progressValue: 0
    property bool progressMuted: false
    property bool textActive: false
    property string textIcon: ""
    property string textText: ""
    property bool capslockOn: false

    readonly property bool fullscreenActive: MatusHyprlandState.isMonitorFullscreen(Hyprland.focusedMonitor)
    readonly property bool fullscreenSuppressed: fullscreenActive && (!MatusConfig.appearance.osdFullscreenPopups || MatusState.disableShellOnFullscreen)

    // 2s startup grace avoids false OSD popups from initial Pipewire/backlight reports
    property bool _suppressOsd: true
    property bool _numlockOn: true
    property bool _keyboardLocksInitialized: false

    function showProgressOsd(icon, value, muted) {
        if (root._suppressOsd || root.fullscreenSuppressed)
            return
        root.textActive = false
        root.progressIcon = icon
        root.progressValue = Math.max(0, Math.min(100, value))
        root.progressMuted = muted
        root.progressActive = true
        hideTimer.restart()
    }

    function showTextOsd(icon, text) {
        if (root._suppressOsd || root.fullscreenSuppressed)
            return
        root.progressActive = false
        root.textIcon = icon
        root.textText = text
        root.textActive = true
        hideTimer.restart()
    }

    function volumeIcon() {
        const vol = MatusAudioService.outputVolume
        return MatusAudioService.outputMuted ? "volume_off" : (vol === 0 ? "volume_mute" : vol < 50 ? "volume_down" : "volume_up")
    }

    Component.onCompleted: {
        // First daemon payload seeds lock state without firing an OSD on boot
        MatusDaemonService.subscribe("keyboard_locks", function (data) {
            if (!data)
                return
            const newCaps = data.capsLock ?? false
            const newNum = data.numLock ?? false

            if (root._keyboardLocksInitialized) {
                if (root.capslockOn !== newCaps) {
                    root.showTextOsd(newCaps ? "shift_lock" : "shift_lock_off", "Caps Lock: " + (newCaps ? "On" : "Off"))
                    MatusLogger.log("OSD", "Caps lock: " + (newCaps ? "on" : "off"))
                }
                if (root._numlockOn !== newNum) {
                    root.showTextOsd("keyboard_lock", "Num Lock: " + (newNum ? "On" : "Off"))
                    MatusLogger.log("OSD", "Num lock: " + (newNum ? "on" : "off"))
                }
            } else {
                root._keyboardLocksInitialized = true
            }

            root.capslockOn = newCaps
            root._numlockOn = newNum
        })
        MatusDaemonService.subscribeConnected(function () {
            MatusDaemonService.send("get_keyboard_locks")
        })
    }

    // Entering a suppressed fullscreen dismisses an already-visible OSD
    onFullscreenSuppressedChanged: {
        if (root.fullscreenSuppressed) {
            root.progressActive = false
            root.textActive = false
            MatusLogger.log("OSD", "Fullscreen suppressed, dismissing OSD")
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: false
        onTriggered: root._suppressOsd = false
    }

    Timer {
        id: hideTimer

        interval: 1500
        onTriggered: {
            root.progressActive = false
            root.textActive = false
        }
    }

    Connections {
        function onShowTextOsd(icon, text) {
            root.showTextOsd(icon, text)
        }

        target: MatusOverlays
    }

    Connections {
        function onOutputVolumeChanged() {
            if (MatusAudioService.osdSuppressed)
                return
            root.showProgressOsd(root.volumeIcon(), MatusAudioService.outputMuted ? 0 : MatusAudioService.outputVolume, MatusAudioService.outputMuted)
            MatusLogger.log("OSD", "Volume changed: " + MatusAudioService.outputVolume)
        }

        function onOutputMutedChanged() {
            if (MatusAudioService.osdSuppressed)
                return
            root.showProgressOsd(root.volumeIcon(), MatusAudioService.outputMuted ? 0 : MatusAudioService.outputVolume, MatusAudioService.outputMuted)
            MatusLogger.log("OSD", "Mute changed: " + MatusAudioService.outputMuted)
        }

        target: MatusAudioService
    }

    Connections {
        function onBrightnessChanged() {
            if (MatusDisplayService.osdSuppressed || !MatusDisplayService.available)
                return
            const bri = MatusDisplayService.brightness
            root.showProgressOsd(bri > 60 ? "brightness_high" : bri > 25 ? "brightness_medium" : "brightness_low", bri, false)
            MatusLogger.log("OSD", "Brightness changed: " + bri)
        }

        target: MatusDisplayService
    }

    Connections {
        id: batteryConn

        property bool prevCharging: false
        property int lastThresholdFired: -1

        function onIsChargingChanged() {
            if (root._suppressOsd || MatusBatteryService.testActive || !MatusBatteryService.isPresent)
                return
            const charging = MatusBatteryService.isCharging
            if (charging) {
                root.showProgressOsd("battery_charging_full", MatusBatteryService.percentage, false)
                batteryConn.lastThresholdFired = -1
            } else if (batteryConn.prevCharging) {
                root.showProgressOsd("battery_full", MatusBatteryService.percentage, false)
            }
            batteryConn.prevCharging = charging
            MatusLogger.log("OSD", "Charging state: " + (charging ? "plugged" : "unplugged") + " (" + MatusBatteryService.percentage + "%)")
        }

        function onPercentageChanged() {
            if (root._suppressOsd || MatusBatteryService.testActive || !MatusBatteryService.isPresent || MatusBatteryService.isCharging)
                return
            const pct = MatusBatteryService.percentage
            const thresholds = [20, 15, 10]
            let fired = -1
            for (let i = thresholds.length - 1; i >= 0; i--) {
                if (pct <= thresholds[i]) {
                    fired = thresholds[i]
                    break
                }
            }
            // Only fire when crossing into a new lower threshold; resets when charging starts
            if (fired !== -1 && fired !== batteryConn.lastThresholdFired) {
                batteryConn.lastThresholdFired = fired
                const icon = fired <= 10 ? "battery_alert" : "battery_1_bar"
                root.showTextOsd(icon, "Low Battery: " + pct + "%")
                MatusLogger.log("OSD", "Low battery threshold " + fired + " crossed (" + pct + "%)")

                if (fired <= 10) {
                    MatusNotificationService.sendNotification("battery_alert", "Critical Battery", "Battery at " + pct + "% — connect charger", true, "Matushell")
                }
            }
        }

        target: MatusBatteryService
        Component.onCompleted: batteryConn.prevCharging = MatusBatteryService.isCharging
    }

    Connections {
        id: networkConn

        property string prevStatus: MatusNetworkService.networkStatus
        property string prevSSID: MatusNetworkService.currentWifiSSID

        function onNetworkStatusChanged() {
            const current = MatusNetworkService.networkStatus
            if (root._suppressOsd) {
                networkConn.prevStatus = current
                return
            }
            if (current === "wifi") {
                const ssid = MatusNetworkService.currentWifiSSID
                if (ssid !== "")
                    root.showTextOsd("network_wifi", "Connected: " + ssid)
            } else if (current === "ethernet") {
                root.showTextOsd("lan", "Connected: Ethernet")
            } else if (current === "disconnected") {
                if (networkConn.prevStatus === "wifi")
                    root.showTextOsd("signal_wifi_off", "Disconnected: " + networkConn.prevSSID)
                else if (networkConn.prevStatus === "ethernet")
                    root.showTextOsd("signal_wifi_off", "Disconnected: Ethernet")
            }
            networkConn.prevStatus = current
        }

        function onCurrentWifiSSIDChanged() {
            const ssid = MatusNetworkService.currentWifiSSID
            if (ssid !== "") {
                networkConn.prevSSID = ssid
                if (!root._suppressOsd && MatusNetworkService.networkStatus === "wifi")
                    root.showTextOsd("network_wifi", "Connected: " + ssid)
            }
        }

        function onConnectionResult(status) {
            if (root._suppressOsd)
                return
            if (status === "failed" || status === "timeout" || status === "invalid_password") {
                const ssid = MatusNetworkService.connectingSSID
                const msg = status === "invalid_password" ? "Wrong password" : "Failed to connect"
                root.showTextOsd("signal_wifi_off", msg + (ssid ? ": " + ssid : ""))
            }
        }

        target: MatusNetworkService
    }

    Connections {
        id: bluetoothConn

        property string prevDevice: ""

        function onConnectionStatusChanged() {
            const status = MatusBluetoothService.connectionStatus
            const device = MatusBluetoothService.connectingDevice
            if (device !== "")
                bluetoothConn.prevDevice = device

            if (root._suppressOsd)
                return
            if (status === "connected")
                root.showTextOsd("bluetooth", "Connected: " + (device || bluetoothConn.prevDevice))
            else if (status === "disconnected")
                root.showTextOsd("bluetooth_disabled", "Disconnected: " + (device || bluetoothConn.prevDevice))
            else if (status === "failed")
                root.showTextOsd("bluetooth_disabled", "Connection failed: " + (device || bluetoothConn.prevDevice))
        }

        target: MatusBluetoothService
    }

    Connections {
        function onRawEvent(event) {
            if (event.name === "activelayout") {
                const parts = event.data.split(",")
                if (parts.length >= 2) {
                    const layout = parts[1].trim()
                    root.showTextOsd("keyboard", layout)
                    MatusLogger.log("OSD", "Layout changed: " + layout)
                }
            }
        }

        target: Hyprland
    }

    Connections {
        function onThemeModeChanged() {
            if (root._suppressOsd)
                return
            const icon = Theming.currentTheme === "dark" ? "dark_mode" : "light_mode"
            const label = Theming.currentTheme === "dark" ? "Dark Theme" : "Light Theme"
            root.showTextOsd(icon, label)
        }

        target: Theming
    }

    Connections {
        function onThemeChangeBlocked(reason) {
            root.showTextOsd("block", reason)
        }

        target: Theming
    }

    Connections {
        function onConfigReloadedExternally() {
            if (!root._suppressOsd)
                root.showTextOsd("sync", "Config Reloaded")
        }

        target: MatusConfig
    }
}

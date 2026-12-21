pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Core

Item {
    id: root

    // Fake battery states for testing UI on machines without a battery.
    enum TestMode {
        Off,
        Low,
        Normal,
        Charging,
        FullCharged
    }
    property int testMode: MatusBatteryService.TestMode.Off

    readonly property bool testActive: testMode !== MatusBatteryService.TestMode.Off
    readonly property bool testCharging: testMode === MatusBatteryService.TestMode.Charging
    readonly property bool testFull: testMode === MatusBatteryService.TestMode.FullCharged
    readonly property int testPercentage: testFull ? 100 : testMode === MatusBatteryService.TestMode.Low ? 15 : testMode === MatusBatteryService.TestMode.Normal ? 85 : 50
    readonly property int testHealth: testMode === MatusBatteryService.TestMode.Low ? 82 : 92
    readonly property string testStatus: testFull ? "Full" : testCharging ? "Charging" : "Discharging"
    readonly property string testTime: testFull ? "Charged" : testMode === MatusBatteryService.TestMode.Low ? "18m" : testCharging ? "32m" : "3h 46m"
    readonly property string testCapacity: "4700 mAh"
    readonly property string testVoltage: "3.862 V"

    property bool isPresent: testActive || (_device != null && _device.ready && _device.isLaptopBattery)

    property int percentage: {
        if (testActive)
            return testPercentage

        return _device && _device.ready ? Math.round(_device.percentage * 100) : 0
    }

    property string modelName: {
        if (testActive)
            return "Matushell Test Cell"
        var model = _device ? _device.model : ""
        return model !== "" ? model : "System Battery"
    }

    property bool isCharging: testActive ? testCharging : (_device ? _device.state === UPowerDeviceState.Charging : false)

    property bool isFull: testActive ? testFull : (_device ? _device.state === UPowerDeviceState.FullyCharged : false)

    property string status: {
        if (testActive)
            return testStatus

        if (!_device || !_device.ready)
            return "Unknown"

        switch (_device.state) {
        case UPowerDeviceState.Charging:
            return "Charging"
        case UPowerDeviceState.Discharging:
            return "Discharging"
        case UPowerDeviceState.FullyCharged:
            return "Full"
        case UPowerDeviceState.PendingCharge:
            return "Pending Charge"
        case UPowerDeviceState.PendingDischarge:
            return "Pending Discharge"
        default:
            return "Unknown"
        }
    }

    property bool healthSupported: testActive || (_batteryDevice != null && _batteryDevice.healthSupported)

    property int healthPercentage: {
        if (testActive)
            return testHealth

        if (!_batteryDevice || !_batteryDevice.healthSupported)
            return 0

        var h = _batteryDevice.healthPercentage
        if (h === 0)
            return 0

        return Math.round(h)
    }

    property string timeRemaining: {
        if (testActive)
            return testTime

        if (!_device || !_device.ready)
            return "--"

        if (isFull)
            return "Charged"

        var seconds = isCharging ? _device.timeToFull : _device.timeToEmpty
        if (!seconds || isNaN(seconds) || seconds <= 0)
            return "--"

        var totalMinutes = Math.round(seconds / 60)
        var h = Math.floor(totalMinutes / 60)
        var m = totalMinutes % 60

        if (h <= 0)
            return m + "m"

        if (m <= 0)
            return h + "h"

        return h + "h " + m + "m"
    }

    readonly property string sysfsPath: {
        if (!_batteryDevice || !_batteryDevice.nativePath)
            return ""
        if (_batteryDevice.nativePath.startsWith("/"))
            return _batteryDevice.nativePath
        return "/sys/class/power_supply/" + _batteryDevice.nativePath
    }

    property string rawVoltageText: ""
    property string rawCapacityText: ""

    property string capacity: {
        if (testActive)
            return testCapacity
        if (rawCapacityText !== "") {
            var val = parseInt(rawCapacityText, 10)
            if (!isNaN(val) && val > 0)
                return Math.round(val / 1000) + " mAh"
        }
        if (_batteryDevice && _batteryDevice.energyCapacity > 0)
            return (Math.round(_batteryDevice.energyCapacity * 10) / 10) + " Wh"
        return "--"
    }

    property string voltage: {
        if (testActive)
            return testVoltage
        if (rawVoltageText !== "") {
            var uv = parseInt(rawVoltageText, 10)
            if (!isNaN(uv) && uv > 0)
                return (uv / 1000000).toFixed(3) + " V"
        }
        return "--"
    }

    readonly property string healthCondition: {
        if (testActive)
            return "Good"
        if (!healthSupported)
            return "Good"
        if (healthPercentage >= 80)
            return "Good"
        if (healthPercentage >= 60)
            return "Fair"
        return "Poor"
    }

    // Shared battery glyph: cable if absent, bolt while charging, full at 98%+, 7-step ladder below.
    readonly property string levelGlyph: {
        if (!isPresent)
            return "cable"
        if (isCharging)
            return "bolt"
        if (isFull || percentage >= 98)
            return "battery_android_full"
        return "battery_android_" + Math.max(0, Math.min(6, Math.floor(percentage * 7 / 100)))
    }

    property var _device: UPower.displayDevice
    readonly property var _batteryDevice: {
        var devList = UPower.devices.values
        for (var i = 0; i < devList.length; ++i) {
            var dev = devList[i]
            if (dev.isLaptopBattery)
                return dev
        }
        return null
    }
    property bool _soundInitialized: false
    property bool _lowBatteryAlerted: false

    function _initSoundBaseline(): void {
        if (root._soundInitialized || !root.isPresent)
            return
        root._soundInitialized = true
        root._lowBatteryAlerted = !root.isCharging && root.percentage > 0 && root.percentage <= 15
    }

    onIsPresentChanged: {
        if (root.isPresent && !root._soundInitialized)
            root._initSoundBaseline()
    }

    onIsChargingChanged: {
        if (!root._soundInitialized || !root.isPresent || root.testActive)
            return
        if (root.isCharging) {
            root._lowBatteryAlerted = false
            MatusSoundService.play(MatusSoundService.keys.chargingStarted)
        } else if (!root.isFull && root._device && root._device.state !== UPowerDeviceState.PendingCharge) {
            MatusSoundService.play(MatusSoundService.keys.powerUnplug)
        }
    }

    onPercentageChanged: {
        if (!root._soundInitialized || !root.isPresent || root.testActive)
            return
        if (!root.isCharging && root.percentage > 0 && root.percentage <= 15 && !root._lowBatteryAlerted) {
            root._lowBatteryAlerted = true
            MatusSoundService.play(MatusSoundService.keys.lowBattery)
        } else if (root.percentage > 20) {
            root._lowBatteryAlerted = false
        }
    }

    Component.onCompleted: {
        root._initSoundBaseline()
        if (testActive)
            MatusLogger.warn("Bat", "Test mode active — battery data is fake")
    }

    FileView {
        path: root.sysfsPath !== "" ? root.sysfsPath + "/voltage_now" : ""
        watchChanges: true
        onLoaded: root.rawVoltageText = text().trim()
        onLoadFailed: root.rawVoltageText = ""
    }

    FileView {
        path: root.sysfsPath !== "" ? root.sysfsPath + "/charge_full" : ""
        watchChanges: true
        onLoaded: root.rawCapacityText = text().trim()
        onLoadFailed: root.rawCapacityText = ""
    }
}

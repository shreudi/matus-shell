pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import qs.Core

// Bluetooth service backed by Quickshell.Bluetooth; uses bluetoothctl only for pairing.
Item {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool btEnabled: (adapter && adapter.enabled) ?? false
    readonly property bool discovering: (adapter && adapter.discovering) ?? false
    readonly property bool connected: devices?.values.some(dev => dev && dev.connected) ?? false
    readonly property string statusIcon: connected ? "bluetooth_connected" : (btEnabled ? "bluetooth" : "bluetooth_disabled")
    readonly property var devices: adapter ? adapter.devices : null

    property ScriptModel pairedDevicesModel: ScriptModel {
        comparisonMode: ObjectComparison.Identity
        values: root._pairedDevices
    }

    property ScriptModel availableDevicesModel: ScriptModel {
        comparisonMode: ObjectComparison.Identity
        values: root._availableDevices
    }

    property var activeDevice: null
    property string connectingDevice: ""
    property string connectingDeviceAddress: ""
    property bool isPairing: false
    property string connectionStatus: ""
    readonly property bool hasTerminalStatus: connectionStatus === "connected" || connectionStatus === "disconnected" || connectionStatus === "failed"

    // Latch between setting discovering = true and BlueZ confirming via PropertiesChanged.
    property bool _discoveryPending: false
    // True while discoverability was turned on temporarily for scanning/pairing.
    property bool _discoverabilityLent: false
    // Cached arrays updated imperatively so per-device scan churn doesn't re-run ScriptModel bindings.
    property var _pairedDevices: []
    property var _availableDevices: []
    property int _connectRetriesUsed: 0

    function _refreshDeviceLists() {
        if (!root.devices) {
            root._pairedDevices = []
            root._availableDevices = []
            return
        }
        const paired = []
        const available = []
        const all = root.devices.values
        for (let i = 0; i < all.length; i++) {
            const dev = all[i]
            if (!dev)
                continue
            if (dev.paired)
                paired.push(dev)
            else if (root.discovering)
                available.push(dev)
        }
        paired.sort(root.sortDevices)
        available.sort(root.sortDevices)
        root._pairedDevices = paired
        root._availableDevices = available.slice(0, 20)
    }

    function sortDevices(a, b) {
        const aConnected = a.connected
        const bConnected = b.connected
        if (aConnected !== bConnected)
            return aConnected ? -1 : 1

        const aName = a.name || a.deviceName || ""
        const bName = b.name || b.deviceName || ""
        const aHasRealName = aName.includes(" ") && aName.length > 3
        const bHasRealName = bName.includes(" ") && bName.length > 3

        if (aHasRealName && !bHasRealName)
            return -1
        if (!aHasRealName && bHasRealName)
            return 1

        if (aHasRealName && bHasRealName)
            return aName.localeCompare(bName)

        return (a.address || "").localeCompare(b.address || "")
    }

    function getDisplayName(device) {
        return device.name || device.deviceName || device.address || "Unknown Device"
    }

    function getDeviceIcon(device) {
        if (!device)
            return "bluetooth"

        const name = (device.name || device.deviceName || "").toLowerCase()
        const icon = (device.icon || "").toLowerCase()

        const audioKeywords = ["headset", "audio", "headphone", "airpod", "arctis", "buds", "earbuds"]
        if (audioKeywords.some(keyword => icon.includes(keyword) || name.includes(keyword)))
            return "headset"

        if (icon.includes("mouse") || name.includes("mouse"))
            return "mouse"

        if (icon.includes("keyboard") || name.includes("keyboard"))
            return "keyboard"

        const phoneKeywords = ["phone", "iphone", "android", "samsung", "pixel"]
        if (phoneKeywords.some(keyword => icon.includes(keyword) || name.includes(keyword)))
            return "smartphone"

        if (icon.includes("watch") || name.includes("watch"))
            return "watch"

        if (icon.includes("speaker") || name.includes("speaker"))
            return "speaker"

        if (icon.includes("display") || name.includes("tv") || name.includes("monitor"))
            return "tv"

        if (icon.includes("printer") || name.includes("printer"))
            return "printer"

        if (icon.includes("camera") || name.includes("camera"))
            return "video_camera"

        if (icon.includes("joystick") || name.includes("controller") || name.includes("gamepad"))
            return "gamepad"

        return "bluetooth"
    }

    function findDevice(address) {
        const list = devices?.values ?? []
        for (const dev of list) {
            if (dev && dev.address === address)
                return dev
        }
        return null
    }

    function toggle() {
        if (!adapter) {
            MatusLogger.warn("BT", "No adapter available")
            return
        }
        MatusLogger.log("BT", "Toggling bluetooth " + (!adapter.enabled ? "on" : "off"))
        adapter.enabled = !adapter.enabled
    }

    function toggleDiscovery() {
        if (!adapter) {
            MatusLogger.warn("BT", "No adapter available")
            return
        }
        // A pending start counts as discovering — a stop issued mid-start races BlueZ.
        if (adapter.discovering || _discoveryPending) {
            stopDiscovery()
        } else {
            startDiscovery()
        }
    }

    function startDiscovery() {
        if (!adapter) {
            MatusLogger.warn("BT", "No adapter available")
            return
        }
        if (adapter.discovering || _discoveryPending)
            return
        MatusLogger.log("BT", "Starting discovery")
        _discoveryPending = true
        discoveryPendingFallback.restart()
        lendDiscoverability()
        adapter.discovering = true
    }

    function stopDiscovery() {
        if (!adapter) {
            MatusLogger.warn("BT", "No adapter available")
            return
        }
        if (!adapter.discovering && !_discoveryPending)
            return
        MatusLogger.log("BT", "Stopping discovery")
        _discoveryPending = false
        discoveryPendingFallback.stop()
        retractDiscoverability()
        adapter.discovering = false
    }

    // BlueZ persists Pairable:no across restarts, which silently blocks headset-initiated pairing.
    function normalizeAdapterCapabilities() {
        if (!adapter || !adapter.enabled)
            return
        if (!adapter.pairable) {
            MatusLogger.log("BT", "Enabling pairability")
            adapter.pairable = true
        }
    }

    // Temporarily enable discoverability for the scan window so headsets can see the host.
    function lendDiscoverability() {
        if (!adapter || !adapter.enabled || adapter.discoverable)
            return
        _discoverabilityLent = true
        adapter.discoverable = true
    }

    function retractDiscoverability() {
        if (!_discoverabilityLent)
            return
        _discoverabilityLent = false
        if (adapter && adapter.discoverable)
            adapter.discoverable = false
    }

    function connectDevice(device) {
        if (!device) {
            MatusLogger.warn("BT", "Cannot connect to null device")
            return
        }

        const addr = device.address || ""
        if (!addr)
            return
        if (device.connected) {
            MatusLogger.warn("BT", "Device already connected: " + getDisplayName(device))
            return
        }
        if (device.state === BluetoothDeviceState.Connecting || device.state === BluetoothDeviceState.Disconnecting) {
            MatusLogger.warn("BT", "Device busy: " + getDisplayName(device))
            return
        }
        if (connectingDevice !== "") {
            MatusLogger.warn("BT", "Already connecting to " + connectingDevice)
            return
        }

        connectingDevice = getDisplayName(device)
        connectingDeviceAddress = addr
        activeDevice = device
        isPairing = false
        connectionStatus = "connecting"
        operationTimeout.restart()
        MatusLogger.log("BT", "Connecting to " + connectingDevice)
        // Native pre-trust (Dux Shell pattern): trusted bonds auto-reconnect and skip service authorization prompts
        device.trusted = true
        device.connect()
    }

    function disconnectDevice(device) {
        if (!device) {
            MatusLogger.warn("BT", "Cannot disconnect from null device")
            return
        }

        const addr = device.address || ""
        if (!addr)
            return
        if (!device.connected) {
            MatusLogger.warn("BT", "Device not connected: " + getDisplayName(device))
            return
        }
        if (connectingDevice !== "") {
            MatusLogger.warn("BT", "Already connecting to " + connectingDevice)
            return
        }

        connectingDevice = getDisplayName(device)
        connectingDeviceAddress = addr
        activeDevice = device
        isPairing = false
        connectionStatus = "disconnecting"
        operationTimeout.restart()
        MatusLogger.log("BT", "Disconnecting from " + connectingDevice)
        device.disconnect()
    }

    function pairDevice(device) {
        if (!device) {
            MatusLogger.warn("BT", "Cannot pair with null device")
            return
        }

        const addr = device.address || ""
        if (!addr)
            return
        if (device.paired) {
            MatusLogger.log("BT", "Device already paired: " + getDisplayName(device))
            connectDevice(device)
            return
        }
        if (connectingDevice !== "") {
            MatusLogger.warn("BT", "Already connecting to " + connectingDevice)
            return
        }

        connectingDevice = getDisplayName(device)
        connectingDeviceAddress = addr
        activeDevice = device
        isPairing = true
        connectionStatus = "pairing"
        operationTimeout.restart()
        MatusLogger.log("BT", "Pairing with " + connectingDevice)

        // bluetoothctl owns the pairing agent, so interactive PIN flows work
        btPair.command = ["bluetoothctl", "pair", addr]
        btPair.running = true
    }

    function unpairDevice(address) {
        const dev = findDevice(address)
        if (!dev) {
            MatusLogger.warn("BT", "Cannot unpair unknown device: " + address)
            return
        }

        MatusLogger.log("BT", "Unpairing " + getDisplayName(dev))
        dev.forget()
    }

    // Devices often open a bare post-bond ACL link without profiles and drop it; verify it holds.
    function continuePairAfterBond(device) {
        if (device.connected || device.state === BluetoothDeviceState.Connected) {
            MatusLogger.log("BT", "Connected after bonding, verifying link holds: " + getDisplayName(device))
            bondHoldVerify.restart()
            return
        }
        beginPostBondConnect(device)
    }

    function beginPostBondConnect(device) {
        MatusLogger.log("BT", "Bonded, trusting and connecting " + connectingDevice)
        connectionStatus = "connecting"
        operationTimeout.restart()
        device.trusted = true
        _connectRetriesUsed = 0
        // Skip duplicate Connect() while a self-connect is already in flight.
        if (device.state === BluetoothDeviceState.Connecting)
            return
        device.connect()
    }

    function finishOperation(status) {
        MatusLogger.log("BT", "Operation finished: " + status)
        operationTimeout.stop()
        // Set status first so OSD reads connectingDevice before it is cleared.
        connectionStatus = status
        clearOperation()
    }

    function clearOperation() {
        connectingDevice = ""
        connectingDeviceAddress = ""
        activeDevice = null
        isPairing = false
        _connectRetriesUsed = 0
    }

    onConnectionStatusChanged: {
        if (hasTerminalStatus)
            statusClearTimer.restart()
    }

    Component.onCompleted: {
        MatusLogger.log("BT", "Bluetooth service initialized")
        if (!adapter) {
            MatusLogger.warn("BT", "No bluetooth adapter available")
        } else {
            MatusLogger.log("BT", "Adapter available: " + (adapter.name || adapter.adapterId || "Unknown"))
            normalizeAdapterCapabilities()
        }
        _refreshDeviceLists()
    }

    // Hot-plugged adapters don't emit initial changed signals for persisted flags.
    onAdapterChanged: normalizeAdapterCapabilities()

    onDevicesChanged: _refreshDeviceLists()

    onDiscoveringChanged: _refreshDeviceLists()

    // Native connect/disconnect reports no QML errors; track success via connectedChanged and rollback via stateChanged.
    Connections {
        function onConnectedChanged() {
            if (root.activeDevice.connected && root.connectionStatus === "connecting") {
                root.finishOperation("connected")
            } else if (!root.activeDevice.connected && root.connectionStatus === "disconnecting") {
                root.finishOperation("disconnected")
            }
        }

        function onStateChanged() {
            if (root.connectionStatus === "connecting" && root.activeDevice.state === BluetoothDeviceState.Disconnected) {
                // Retry fresh-bond connects with backoff while BlueZ registers profiles.
                if (root.isPairing && root._connectRetriesUsed < 3) {
                    pairConnectRetry.interval = [1000, 3000, 5000][root._connectRetriesUsed]
                    root._connectRetriesUsed++
                    pairConnectRetry.restart()
                    return
                }
                root.finishOperation("failed")
            } else if (root.connectionStatus === "disconnecting" && root.activeDevice.state === BluetoothDeviceState.Connected) {
                root.finishOperation("failed")
            }
        }

        target: root.activeDevice
    }

    // adapter.devices is a constant ObjectModel; add/remove emits valuesChanged, not devicesChanged.
    Connections {
        function onValuesChanged() {
            root._refreshDeviceLists()
        }

        target: root.devices
    }

    // Per-device flips that feed _refreshDeviceLists(); one inert
    // Connections per known device, torn down with the device
    Instantiator {
        model: root.devices ? root.devices.values : []

        delegate: Connections {
            required property var modelData

            function onPairedChanged() {
                root._refreshDeviceLists()
            }

            function onConnectedChanged() {
                root._refreshDeviceLists()
            }

            function onNameChanged() {
                root._refreshDeviceLists()
            }

            function onDeviceNameChanged() {
                root._refreshDeviceLists()
            }

            function onAddressChanged() {
                root._refreshDeviceLists()
            }

            target: modelData
        }
    }

    Process {
        id: btPair

        running: false

        onExited: function (exitCode) {
            if (root.connectingDeviceAddress === "")
                return

            // Verify against BlueZ paired state regardless of exit code.
            if (exitCode !== 0)
                MatusLogger.warn("BT", "Pair command exited " + exitCode + " for " + root.connectingDevice + ", verifying bond anyway")

            MatusLogger.log("BT", "Pair command finished, verifying bond for " + root.connectingDevice)
            pairVerify.triesLeft = 32
            pairVerify.restart()
        }
    }

    // Polls reactive BlueZ paired state for up to ~8s after bluetoothctl exits.
    Timer {
        id: pairVerify

        property int triesLeft: 0

        interval: 250
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            // Operation may have been finished elsewhere while polling
            if (root.connectingDeviceAddress === "") {
                pairVerify.stop()
                return
            }

            triesLeft--
            const dev = root.findDevice(root.connectingDeviceAddress)
            if (dev && dev.paired) {
                pairVerify.stop()
                root.continuePairAfterBond(dev)
            } else if (triesLeft <= 0) {
                pairVerify.stop()
                MatusLogger.warn("BT", "No bond after pair command for " + root.connectingDevice + " — is the device in pairing mode?")
                root.finishOperation("failed")
            }
        }
    }

    // Backoff reconnect for fresh bonds while BlueZ registers profiles.
    Timer {
        id: pairConnectRetry

        repeat: false
        onTriggered: {
            // Operation may have been finished elsewhere while waiting
            if (root.connectingDeviceAddress === "" || root.connectionStatus !== "connecting")
                return
            const dev = root.findDevice(root.connectingDeviceAddress)
            if (!dev || !dev.paired || dev.connected || dev.state === BluetoothDeviceState.Connecting)
                return
            MatusLogger.log("BT", "Retrying post-bond connect: " + root.connectingDevice)
            root.operationTimeout.restart()
            dev.trusted = true
            dev.connect()
        }
    }

    // Confirms a device's post-bond self-connect holds before declaring success.
    Timer {
        id: bondHoldVerify

        interval: 5000
        repeat: false
        onTriggered: {
            const dev = root.findDevice(root.connectingDeviceAddress)
            if (!dev || !dev.paired)
                return
            // operation finished or device vanished while holding
            if (dev.connected || dev.state === BluetoothDeviceState.Connected) {
                MatusLogger.log("BT", "Post-bond link held: " + root.connectingDevice)
                root.finishOperation("connected")
                return
            }
            MatusLogger.log("BT", "Post-bond link dropped, connecting properly: " + root.connectingDevice)
            root.beginPostBondConnect(dev)
        }
    }

    // Client-side timeout cap (60s for interactive pairing, 20s otherwise).
    Timer {
        id: operationTimeout

        interval: root.connectionStatus === "pairing" ? 60000 : 20000
        repeat: false
        onTriggered: {
            if (root.connectionStatus === "connecting" || root.connectionStatus === "pairing" || root.connectionStatus === "disconnecting") {
                MatusLogger.warn("BT", "Operation timed out: " + root.connectionStatus)
                root.finishOperation("failed")
            }
        }
    }

    // Auto-clear transient status
    Timer {
        id: statusClearTimer

        interval: 3000
        repeat: false
        onTriggered: {
            if (root.hasTerminalStatus)
                root.connectionStatus = ""
        }
    }

    // Safety valve if StartDiscovery fails and Discovering never flips true.
    Timer {
        id: discoveryPendingFallback

        interval: 2000
        repeat: false
        onTriggered: {
            if (root.adapter && root.adapter.discovering)
                return
            root._discoveryPending = false
            root.retractDiscoverability()
        }
    }

    Connections {
        function onEnabledChanged() {
            MatusLogger.log("BT", "Adapter enabled: " + root.adapter.enabled)
            if (root.adapter.enabled)
                normalizeAdapterCapabilities()
        }

        function onDiscoveringChanged() {
            if (root._discoveryPending && root.adapter.discovering) {
                root._discoveryPending = false
                discoveryPendingFallback.stop()
            }
            MatusLogger.log("BT", "Adapter discovering: " + root.adapter.discovering)
        }

        target: root.adapter
        ignoreUnknownSignals: true
    }
}

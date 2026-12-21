pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Overlays
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Bar.Sidebar.Dialogs.Details.Components

Rectangle {
    id: root

    property var bar: null
    property string pendingForgetAddress: ""
    property bool progressVisible: false
    property bool manualScan: false

    // Reads `connected` directly so per-device flips re-evaluate even when ScriptModel keeps identity.
    readonly property var _savedDevices: {
        const devices = MatusBluetoothService.pairedDevicesModel.values ?? []
        const out = []
        for (const dev of devices) {
            if (dev)
                out.push(dev)
        }
        return out
    }

    readonly property var statusMessages: ({
            "connected": "Connected",
            "disconnected": "Disconnected",
            "failed": "Connection failed"
        })

    readonly property var errorStatuses: ["failed"]

    // Warm-detail expansion hook (called by MatusDetailHost on every expand).
    function detailExpanded() {
        root.openLifecycle()
    }

    // Called on cold load and every warm re-expand (Component.onCompleted won't re-run).
    function openLifecycle() {
        if (MatusBluetoothService.hasTerminalStatus)
            MatusBluetoothService.connectionStatus = ""
        if (!MatusBluetoothService.btEnabled) {
            offCookie.triggerLeap()
            return
        }
        // Discovery kept running while warm — revive visuals only
        if (MatusBluetoothService.discovering)
            progressShowDelay.restart()
        else
            MatusBluetoothService.startDiscovery()
    }

    anchors.fill: parent
    color: "transparent"
    clip: true

    Component.onCompleted: {
        MatusLogger.log("BtDetail", "Bluetooth detail opened, starting discovery")
        root.openLifecycle()
    }

    Component.onDestruction: {
        if (MatusBluetoothService.discovering)
            MatusBluetoothService.stopDiscovery()
    }

    // Delayed discovery start after adapter power-on (prevents Resource Not Ready error)
    Timer {
        id: discoveryDelay

        interval: 1000
        repeat: false
        onTriggered: {
            if (MatusBluetoothService.btEnabled)
                MatusBluetoothService.startDiscovery()
        }
    }

    // Progress bar delayed reveal on scan
    Timer {
        id: progressShowDelay

        interval: 700
        repeat: false
        onTriggered: {
            if (MatusBluetoothService.discovering) {
                root.progressVisible = true
                progressHideTimer.restart()
            }
        }
    }

    // Scan timeout cap (prevents infinite scan visual)
    Timer {
        id: progressHideTimer

        interval: 7000
        repeat: false
        onTriggered: root.progressVisible = false
    }

    // React to BT adapter and scanning state changes
    Connections {
        function onBtEnabledChanged() {
            if (!MatusBluetoothService.btEnabled) {
                MatusBluetoothService.stopDiscovery()
                offCookie.triggerLeap()
            } else {
                discoveryDelay.restart()
            }
        }

        function onDiscoveringChanged() {
            if (MatusBluetoothService.discovering) {
                if (root.manualScan) {
                    root.manualScan = false
                    root.progressVisible = true
                    progressHideTimer.restart()
                } else {
                    progressShowDelay.restart()
                }
            } else {
                root.progressVisible = false
                root.manualScan = false
                progressShowDelay.stop()
                progressHideTimer.stop()
            }
        }

        target: MatusBluetoothService
    }

    // Main layout container
    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: Theming.spacingMd
        anchors.bottomMargin: Theming.spacingMd
        anchors.leftMargin: Theming.spacingSm
        anchors.rightMargin: Theming.spacingSm
        spacing: Theming.spacingSm

        // Scrollable device list
        MatusFadeFlickable {
            id: devicesFlickable

            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: devicesColumn.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            fadeTop: false

            // Inset so hover-scaled rows stay inside the clip bounds
            Column {
                id: devicesColumn

                x: Theming.spacing
                width: parent.width - 2 * Theming.spacing
                spacing: Theming.spacingMd

                // Saved devices section — connected device listed first
                Column {
                    visible: MatusBluetoothService.btEnabled && root._savedDevices.length > 0
                    width: parent.width
                    spacing: 2 * Theming.spacingXs

                    DeviceListSectionHeader {
                        label: "Saved devices"
                    }

                    Repeater {
                        id: savedRepeater

                        model: root._savedDevices

                        delegate: BluetoothDeviceRow {
                            deviceName: modelData.name || modelData.deviceName || modelData.address || "Unknown Device"
                            deviceIcon: MatusBluetoothService.getDeviceIcon(modelData)
                            first: index === 0
                            last: index === savedRepeater.count - 1
                            isConnected: modelData.connected
                            isBusy: MatusBluetoothService.connectingDeviceAddress === modelData.address
                            busyStatus: isBusy ? MatusBluetoothService.connectionStatus : ""
                            isPaired: true

                            onConnectRequested: {
                                MatusLogger.log("BtDetail", "Connect: " + modelData.address)
                                MatusBluetoothService.connectDevice(modelData)
                            }
                            onDisconnectRequested: {
                                MatusLogger.log("BtDetail", "Disconnect: " + modelData.address)
                                MatusBluetoothService.disconnectDevice(modelData)
                            }
                            onForgetRequested: {
                                confirmPopup.show("Forget Device?", deviceName, "You will need to pair again to use this device.", "Forget")
                                root.pendingForgetAddress = modelData.address
                            }
                        }
                    }
                }

                // Available devices section (nearby, discovery only)
                Column {
                    visible: MatusBluetoothService.discovering
                    width: parent.width
                    spacing: 2 * Theming.spacingXs

                    DeviceListSectionHeader {
                        label: "Available devices"
                        interactive: true
                        onClicked: {
                            root.manualScan = true
                            MatusBluetoothService.toggleDiscovery()
                        }
                    }

                    Repeater {
                        id: availableRepeater

                        model: MatusBluetoothService.availableDevicesModel

                        delegate: BluetoothDeviceRow {
                            deviceName: modelData.name || modelData.deviceName || modelData.address || "Unknown Device"
                            deviceIcon: MatusBluetoothService.getDeviceIcon(modelData)
                            first: index === 0
                            last: index === availableRepeater.count - 1
                            // Unbonded devices can transiently report connected during implicit-pair attempts.
                            isConnected: modelData.connected
                            isBusy: MatusBluetoothService.connectingDeviceAddress === modelData.address
                            busyStatus: isBusy ? MatusBluetoothService.connectionStatus : ""
                            isPaired: false

                            onPairRequested: {
                                MatusLogger.log("BtDetail", "Pair: " + modelData.address)
                                MatusBluetoothService.pairDevice(modelData)
                            }
                            onDisconnectRequested: MatusBluetoothService.disconnectDevice(modelData)
                        }
                    }
                }

                // Empty hint when nothing is saved and discovery is off
                MatusText {
                    visible: MatusBluetoothService.btEnabled && !MatusBluetoothService.discovering && root._savedDevices.length === 0
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "No devices found"
                    color: Theming.surfaceVariantOn
                    size: Theming.fontSizeSmaller
                    opacity: Theming.opacityHint
                }

                // Rescan action when nothing was found
                Item {
                    visible: MatusBluetoothService.btEnabled && !MatusBluetoothService.discovering && root._savedDevices.length === 0
                    width: parent.width
                    height: visible ? rescanButton.height : 0

                    MatusButton {
                        id: rescanButton

                        anchors.centerIn: parent
                        size: MatusButton.Size.S
                        iconName: "refresh"
                        text: "Rescan"
                        textAlignment: Text.AlignHCenter
                        onClicked: {
                            MatusLogger.log("BtDetail", "Rescan via button")
                            MatusBluetoothService.startDiscovery()
                        }
                    }
                }

                // BT-off placeholder with cookie animation
                Item {
                    visible: !MatusBluetoothService.btEnabled
                    width: parent.width
                    height: visible ? devicesFlickable.height : 0

                    MaterialStateCookie {
                        id: offCookie

                        opacity: MatusBluetoothService.btEnabled ? 0 : 1
                        shape: MaterialShape.Shape.Cookie7Sided
                        size: 190 * Theming.paddingMultiplier
                        contentMode: MaterialStateCookie.ContentMode.IconAndText
                        iconName: "bluetooth_disabled"
                        labelText: "Bluetooth Off"
                        verticalCenterOffset: -Theming.spacingMd // move slightly up

                        Behavior on opacity {
                            MatusAnim {
                                type: MatusAnim.SlowEffects
                            }
                        }
                    }
                }
            }
        }
    }

    // Confirm popup for unpairing
    MatusConfirmPopup {
        id: confirmPopup

        bar: root.bar
        confirmColor: Theming.error
        confirmTextColor: Theming.errorOn
        onConfirmed: {
            if (root.pendingForgetAddress !== "") {
                MatusLogger.log("BtDetail", "Forget: " + root.pendingForgetAddress)
                MatusBluetoothService.unpairDevice(root.pendingForgetAddress)
                root.pendingForgetAddress = ""
            }
        }
    }

    // Connection status bar
    ConnectionStateBar {
        isError: root.errorStatuses.includes(MatusBluetoothService.connectionStatus)
        statusText: MatusBluetoothService.btEnabled ? root.statusMessages[MatusBluetoothService.connectionStatus] ?? "" : ""
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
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
    property var tone: null
    property Component headerComponent: null
    property bool scrollableHeader: false
    property Component footerComponent: null
    property bool showScanRail: false
    property string pendingForgetAddress: ""
    property bool progressVisible: false
    property bool manualScan: false

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property var _popupBar: root.bar ?? (QsWindow.window?.screen ? ({
                "screen": QsWindow.window.screen
            }) : (Quickshell.screens.length > 0 ? ({
                    "screen": Quickshell.screens[0]
                }) : null))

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
            if (root.effTone === null)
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
                if (root.effTone === null)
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
        anchors.topMargin: root.headerComponent !== null ? 0 : Theming.spacingMd
        anchors.bottomMargin: Theming.spacingMd
        anchors.leftMargin: root.headerComponent !== null ? 0 : Theming.spacingSm
        anchors.rightMargin: root.headerComponent !== null ? 0 : Theming.spacingSm
        spacing: Theming.spacingSm

        // Optional pinned page header (used when scrollableHeader is false)
        Loader {
            visible: root.headerComponent !== null && !root.scrollableHeader
            active: root.headerComponent !== null && !root.scrollableHeader
            Layout.fillWidth: true
            Layout.leftMargin: Theming.spacingMd
            Layout.rightMargin: Theming.spacingMd
            sourceComponent: root.headerComponent
        }

        // Optional scan progress rail below header
        Item {
            visible: root.showScanRail
            Layout.fillWidth: true
            Layout.leftMargin: Theming.spacingMd
            Layout.rightMargin: Theming.spacingMd
            implicitHeight: Math.max(scanRail.barHeight, 1)

            MatusLoadingIndicator {
                id: scanRail

                anchors.fill: parent
                running: root.progressVisible || MatusBluetoothService.discovering
                indicatorColor: root.effTone ? root.effTone.acc : Theming.primary
                trackColor: root.effTone ? root.effTone.well : Theming.secondaryContainer
            }
        }

        // Scrollable device list
        MatusFadeFlickable {
            id: devicesFlickable

            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: devicesColumn.implicitHeight + (root.scrollableHeader ? Math.round(12 * Theming.paddingMultiplier) : 0)
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            fadeTop: root.scrollableHeader

            // Inset so hover-scaled rows stay inside the clip bounds
            Column {
                id: devicesColumn

                x: root.headerComponent !== null ? Theming.spacingMd : Theming.spacing
                y: root.scrollableHeader ? Math.round(4 * Theming.paddingMultiplier) : 0
                width: parent.width - 2 * x
                spacing: Theming.spacingMd

                // Optional scrollable page header (Hub Settings)
                Loader {
                    id: scrollableHeaderLoader

                    visible: root.headerComponent !== null && root.scrollableHeader
                    active: root.headerComponent !== null && root.scrollableHeader
                    width: parent.width
                    sourceComponent: root.headerComponent
                }

                // Saved devices section — connected device listed first
                Column {
                    visible: MatusBluetoothService.btEnabled && root._savedDevices.length > 0
                    width: parent.width
                    spacing: 2 * Theming.spacingXs

                    DeviceListSectionHeader {
                        tone: root.effTone
                        label: "Saved devices"
                    }

                    Repeater {
                        id: savedRepeater

                        model: root._savedDevices

                        delegate: BluetoothDeviceRow {
                            tone: root.effTone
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
                    visible: MatusBluetoothService.btEnabled && MatusBluetoothService.discovering
                    width: parent.width
                    spacing: 2 * Theming.spacingXs

                    DeviceListSectionHeader {
                        tone: root.effTone
                        label: "Available devices"
                        interactive: true
                        onClicked: {
                            root.manualScan = true
                            MatusBluetoothService.toggleDiscovery()
                        }
                    }

                    MatusText {
                        visible: availableRepeater.count === 0
                        width: parent.width
                        topPadding: Theming.spacingSm
                        bottomPadding: Theming.spacingSm
                        leftPadding: Theming.spacingSm
                        text: "Nothing new found yet. Put the other device in pairing mode."
                        color: root.effTone ? root.effTone.onVariant : Theming.surfaceVariantOn
                        size: Theming.fontSizeSmaller
                        opacity: Theming.opacityHint
                        wrapMode: Text.WordWrap
                    }

                    Repeater {
                        id: availableRepeater

                        model: MatusBluetoothService.availableDevicesModel

                        delegate: BluetoothDeviceRow {
                            tone: root.effTone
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
                    color: root.effTone ? root.effTone.onVariant : Theming.surfaceVariantOn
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
                        tone: root.effTone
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

                // Optional footer controls (e.g. Discoverable / Pairable in Hub)
                Loader {
                    visible: root.footerComponent !== null
                    active: root.footerComponent !== null
                    width: parent.width
                    sourceComponent: root.footerComponent
                }

                // BT-off placeholder with cookie animation (Sidebar only; Hub hero card shows off state)
                Item {
                    visible: root.effTone === null && !MatusBluetoothService.btEnabled
                    width: parent.width
                    height: visible ? Math.max(Math.round(240 * Theming.paddingMultiplier), devicesFlickable.height - (scrollableHeaderLoader.visible ? scrollableHeaderLoader.height + devicesColumn.spacing : 0)) : 0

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

        bar: root._popupBar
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
        tone: root.effTone
        isError: root.errorStatuses.includes(MatusBluetoothService.connectionStatus)
        statusText: MatusBluetoothService.btEnabled ? root.statusMessages[MatusBluetoothService.connectionStatus] ?? "" : ""
    }
}

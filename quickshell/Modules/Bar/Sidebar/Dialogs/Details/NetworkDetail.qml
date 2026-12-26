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
    property bool hideEmptyAvailable: false
    property bool showScanRail: false
    property bool showWifiWhileEthernet: false
    property string pendingPasswordSsid: ""
    property string pendingPasswordBssid: ""
    property string pendingEnterpriseSsid: ""
    property bool progressVisible: false
    property bool manualScan: false
    property bool scanStarted: false
    property int _savedNetworkCount: 0
    property int _availableNetworkCount: 0

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property var _popupBar: root.bar ?? (QsWindow.window?.screen ? ({
                "screen": QsWindow.window.screen
            }) : (Quickshell.screens.length > 0 ? ({
                    "screen": Quickshell.screens[0]
                }) : null))
    readonly property bool showEthernet: MatusNetworkService.ethernetConnected && !root.showWifiWhileEthernet
    readonly property bool _showWifiList: (!root.showEthernet) && MatusNetworkService.wifiEnabled

    readonly property var statusMessages: ({
            "invalid_password": "Wrong password",
            "invalid_credentials": "Wrong credentials",
            "timeout": "Connection timed out",
            "failed": "Connection failed",
            "connected": "Connected"
        })

    readonly property var errorStatuses: ["invalid_password", "invalid_credentials", "timeout", "failed"]

    // Warm-detail expansion hook (called by MatusDetailHost on every expand).
    function detailExpanded() {
        root.openLifecycle()
    }

    // Called on cold load and every warm re-expand (Component.onCompleted won't re-run).
    function openLifecycle() {
        root._rebuildSections()
        if (MatusNetworkService.hasTerminalStatus)
            MatusNetworkService.connectionStatus = ""
        if (root.showEthernet)
            return
        if (!MatusNetworkService.wifiEnabled) {
            if (root.effTone === null)
                offCookie.triggerLeap()
            return
        }
        root.scanStarted = true
        if (MatusNetworkService.isScanning)
            // scan kept running while warm — revive visuals only
            progressShowDelay.restart()
        else
            MatusNetworkService.scanWifi()
    }

    function _rebuildSections() {
        const m = MatusNetworkService.wifiNetworks
        let savedCount = 0
        let availableCount = 0
        for (let i = 0; i < m.count; i++) {
            if (m.get(i).savedSection)
                savedCount++
            else
                availableCount++
        }
        root._savedNetworkCount = savedCount
        root._availableNetworkCount = availableCount
    }

    function _connectNetwork(ssid, enterprise, secured, saved) {
        MatusLogger.log("NetDetail", "Connect: " + ssid)
        if (enterprise)
            root.showEnterprisePopup(ssid)
        else if (secured && !saved)
            root.showPasswordPopup(ssid, "")
        else
            MatusNetworkService.connectToWifi(ssid)
    }

    function showPasswordPopup(targetSsid, targetBssid) {
        pendingPasswordSsid = targetSsid
        pendingPasswordBssid = targetBssid
        wifiPasswordPopup.show()
    }

    function showEnterprisePopup(targetSsid) {
        pendingEnterpriseSsid = targetSsid
        wifiEnterprisePopup.show()
    }

    anchors.fill: parent
    color: "transparent"

    Component.onCompleted: {
        MatusLogger.log("NetDetail", "Network detail opened, triggering scan")
        root.openLifecycle()
    }

    Component.onDestruction: {
        if (MatusNetworkService.isScanning)
            MatusNetworkService.stopScan()
    }

    // Progress bar delayed reveal on scan
    Timer {
        id: progressShowDelay

        interval: 700
        repeat: false
        onTriggered: {
            if (MatusNetworkService.isScanning) {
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

    // Main layout container
    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: root.headerComponent !== null ? 0 : Theming.spacingMd
        anchors.bottomMargin: Theming.spacingMd
        anchors.leftMargin: root.headerComponent !== null ? 0 : Theming.spacingSm
        anchors.rightMargin: root.headerComponent !== null ? 0 : Theming.spacingSm
        spacing: Theming.spacingSm

        // Optional pinned page header (Sidebar / Wi-Fi off fallback)
        Loader {
            id: headerLoader

            visible: root.headerComponent !== null && !(root.scrollableHeader && root._showWifiList)
            active: root.headerComponent !== null && !(root.scrollableHeader && root._showWifiList)
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            Layout.leftMargin: Theming.spacingMd + Theming.spacingSm
            Layout.rightMargin: Theming.spacingMd + Theming.spacingSm
            Layout.topMargin: Math.round(4 * Theming.paddingMultiplier)
            sourceComponent: root.headerComponent
        }

        // Keeps the pinned header top-aligned in Hub when Wi-Fi list and off-cookie are hidden
        Item {
            visible: headerLoader.visible && !root._showWifiList && !(root.effTone === null && !root.showEthernet && !MatusNetworkService.wifiEnabled) && !root.showEthernet
            Layout.fillWidth: true
            Layout.fillHeight: true
        }

        // Optional scan progress rail below header
        Item {
            visible: root.showScanRail
            Layout.fillWidth: true
            Layout.leftMargin: Theming.spacingMd + Theming.spacingSm
            Layout.rightMargin: Theming.spacingMd + Theming.spacingSm
            implicitHeight: Math.max(scanRail.barHeight, 1)

            MatusLoadingIndicator {
                id: scanRail

                anchors.fill: parent
                running: root.progressVisible || MatusNetworkService.isScanning
                indicatorColor: root.effTone ? root.effTone.acc : Theming.primary
                trackColor: root.effTone ? root.effTone.well : Theming.secondaryContainer
            }
        }

        // Virtualized Wi-Fi list
        ListView {
            id: networkList

            visible: root._showWifiList
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: root.headerComponent !== null ? Theming.spacingMd : Theming.spacing
            Layout.rightMargin: root.headerComponent !== null ? Theming.spacingMd : Theming.spacing
            model: MatusNetworkService.wifiNetworks
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            spacing: 2 * Theming.spacingXs
            clip: true
            header: (root.headerComponent !== null && root.scrollableHeader) ? scrollableHeaderComp : null
            section.property: "savedSection"
            section.criteria: ViewSection.FullString

            section.delegate: Item {
                id: sectionHeader

                required property string section

                readonly property real _topGap: section === "false" && root._savedNetworkCount > 0 ? Theming.spacingMd - networkList.spacing : 0

                implicitHeight: header.implicitHeight + _topGap

                DeviceListSectionHeader {
                    id: header

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: sectionHeader._topGap
                    tone: root.effTone
                    label: sectionHeader.section === "true" ? "Saved networks" : "Available networks"
                    interactive: sectionHeader.section === "false" && !MatusNetworkService.isScanning
                    onClicked: {
                        MatusLogger.log("NetDetail", "Rescan via header tap")
                        root.manualScan = true
                        MatusNetworkService.scanWifi()
                    }
                }
            }

            layer.enabled: visible && contentHeight > height

            layer.effect: MatusFadeEffect {
                view: networkList
                fadeTop: root.scrollableHeader
            }

            delegate: Item {
                id: networkDelegate

                required property int index
                required property string ssid
                required property int signal
                required property bool secured
                required property bool enterprise
                required property bool saved
                required property bool connected
                required property bool savedSection

                width: networkList.width
                height: row.height

                NetworkDeviceRow {
                    id: row

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Theming.spacingSm
                    anchors.rightMargin: Theming.spacingSm
                    tone: root.effTone
                    index: networkDelegate.index
                    ssid: networkDelegate.ssid
                    signal: networkDelegate.signal
                    secured: networkDelegate.secured
                    enterprise: networkDelegate.enterprise
                    saved: networkDelegate.saved
                    connected: networkDelegate.connected
                    savedSection: networkDelegate.savedSection
                    first: networkDelegate.index === 0 || MatusNetworkService.wifiNetworks.get(networkDelegate.index - 1).savedSection !== networkDelegate.savedSection
                    last: networkDelegate.index === networkList.count - 1 || MatusNetworkService.wifiNetworks.get(networkDelegate.index + 1).savedSection !== networkDelegate.savedSection
                    isConnected: networkDelegate.connected
                    isConnectingNetwork: MatusNetworkService.isConnecting && networkDelegate.ssid === MatusNetworkService.connectingSSID
                    interactive: !networkDelegate.connected && !MatusNetworkService.isConnecting

                    onConnectRequested: root._connectNetwork(ssid, enterprise, secured, saved)
                    onDisconnectRequested: {
                        MatusLogger.log("NetDetail", "Disconnect: " + ssid)
                        MatusNetworkService.disconnectWifi()
                    }
                    onForgetRequested: {
                        confirmPopup.show("Forget Network?", ssid, "This device will not connect to this network automatically.", "Forget")
                    }
                }
            }

            footer: (root._availableNetworkCount === 0 && (!root.hideEmptyAvailable || MatusNetworkService.isScanning)) ? emptyAvailableNetworks : null

            Component {
                id: scrollableHeaderComp

                Item {
                    width: networkList.width
                    implicitHeight: scHeaderLoader.implicitHeight + Math.round(14 * Theming.paddingMultiplier)

                    Loader {
                        id: scHeaderLoader

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: Math.round(4 * Theming.paddingMultiplier)
                        anchors.leftMargin: Theming.spacingSm
                        anchors.rightMargin: Theming.spacingSm
                        sourceComponent: root.headerComponent
                    }
                }
            }

            Component {
                id: emptyAvailableNetworks

                Column {
                    width: networkList.width
                    spacing: 2 * Theming.spacingXs

                    Item {
                        width: parent.width
                        height: root._savedNetworkCount > 0 ? Theming.spacingMd - networkList.spacing : 0
                    }

                    DeviceListSectionHeader {
                        tone: root.effTone
                        label: "Available networks"
                        interactive: !MatusNetworkService.isScanning
                        onClicked: {
                            MatusLogger.log("NetDetail", "Rescan via header tap")
                            root.manualScan = true
                            MatusNetworkService.scanWifi()
                        }
                    }

                    MatusText {
                        visible: root.scanStarted && !MatusNetworkService.isScanning
                        width: parent.width
                        topPadding: Theming.spacingSm
                        bottomPadding: Theming.spacing
                        leftPadding: Theming.spacing
                        text: "No networks found"
                        color: root.effTone ? root.effTone.onVariant : Theming.surfaceVariantOn
                        size: Theming.fontSizeSmaller
                        opacity: Theming.opacityHint
                    }

                    Item {
                        visible: root.scanStarted && !MatusNetworkService.isScanning
                        width: parent.width
                        height: visible ? rescanButton.height : 0

                        MatusResetButton {
                            id: rescanButton

                            anchors.centerIn: parent
                            tone: root.effTone
                            isModified: true
                            iconName: "refresh"
                            onClicked: {
                                MatusLogger.log("NetDetail", "Rescan via button")
                                root.manualScan = true
                                MatusNetworkService.scanWifi()
                            }
                        }
                    }
                }
            }

            MatusTrackpadWheel {
                flickable: networkList
            }
        }

        // Wi-Fi off placeholder with cookie animation (Sidebar only; Hub hero card shows off state)
        Item {
            visible: root.effTone === null && !root.showEthernet && !MatusNetworkService.wifiEnabled
            Layout.fillWidth: true
            Layout.fillHeight: true

            MaterialStateCookie {
                id: offCookie

                opacity: MatusNetworkService.wifiEnabled ? 0 : 1
                shape: MaterialShape.Shape.Cookie6Sided
                size: 190 * Theming.paddingMultiplier
                contentMode: MaterialStateCookie.ContentMode.IconAndText
                iconName: "signal_wifi_off"
                labelText: "Wi-Fi off"
                verticalCenterOffset: -Theming.spacingSm // move slightly up

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.SlowEffects
                    }
                }
            }
        }

        // Ethernet status placeholder view
        Item {
            visible: root.showEthernet
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            Column {
                anchors.centerIn: parent
                spacing: Theming.spacingMd

                MatusIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "settings_ethernet"
                    color: MatusNetworkService.ethernetConnected ? (root.effTone ? root.effTone.acc : Theming.primary) : Theming.surfaceVariantOn
                    font.pixelSize: Theming.iconSizeXXl
                    opacity: MatusNetworkService.ethernetConnected ? 1 : Theming.opacityHint
                }

                MatusText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: MatusNetworkService.ethernetConnected ? "Ethernet Connected" : "Ethernet Disconnected"
                    color: Theming.surfaceVariantOn
                    size: Theming.fontSizeNormal
                }

                MatusText {
                    visible: MatusNetworkService.ethernetConnected && MatusNetworkService.ethernetName
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: MatusNetworkService.ethernetName || ""
                    color: Theming.surfaceVariantOn
                    size: Theming.fontSizeSmall
                    opacity: Theming.opacitySecondary
                }

                MatusText {
                    visible: MatusNetworkService.ethernetConnected && MatusNetworkService.ethernetIP
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: MatusNetworkService.ethernetIP || ""
                    color: Theming.surfaceVariantOn
                    font.family: Theming.fontFamilyMono
                    size: Theming.fontSizeSmall
                    opacity: Theming.opacitySecondary
                }

                MatusText {
                    visible: !MatusNetworkService.ethernetConnected
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Connect an Ethernet cable"
                    color: Theming.surfaceVariantOn
                    size: Theming.fontSizeSmall
                    opacity: Theming.opacitySecondary
                }
            }
        }
    }

    // Wi-Fi password popup
    MatusConfirmPopup {
        id: wifiPasswordPopup

        bar: root._popupBar
        mode: MatusConfirmPopup.Mode.Password
        confirmColor: root.effTone ? root.effTone.acc : Theming.primary
        confirmTextColor: root.effTone ? root.effTone.accOn : Theming.primaryOn
        title: "Wi-Fi Password"
        subtitle: root.pendingPasswordSsid
        inputLabel: "Password"
        confirmLabel: "Connect"
        confirmEnabled: inputText.length > 0
        onConfirmed: {
            MatusNetworkService.connectToWifi(root.pendingPasswordSsid, inputText, root.pendingPasswordBssid)
        }
        onCancelled: {
            MatusNetworkService.connectionStatus = ""
        }
    }

    // Enterprise (WPA-EAP / 802.1X) credentials popup
    MatusConfirmPopup {
        id: wifiEnterprisePopup

        bar: root._popupBar
        mode: MatusConfirmPopup.Mode.Credentials
        confirmColor: root.effTone ? root.effTone.acc : Theming.primary
        confirmTextColor: root.effTone ? root.effTone.accOn : Theming.primaryOn
        title: "Wi-Fi Login"
        subtitle: root.pendingEnterpriseSsid
        identityLabel: "Identity"
        inputLabel: "Password"
        confirmLabel: "Connect"
        confirmEnabled: identityText.length > 0 && inputText.length > 0
        onConfirmed: {
            MatusNetworkService.connectToEnterpriseWifi(root.pendingEnterpriseSsid, identityText, inputText)
        }
        onCancelled: {
            MatusNetworkService.cancelPendingConnect()
        }
    }

    // Confirm popup for forgetting network
    MatusConfirmPopup {
        id: confirmPopup

        bar: root._popupBar
        confirmColor: Theming.error
        confirmTextColor: Theming.errorOn
        onConfirmed: {
            MatusLogger.log("NetDetail", "Confirmed forget network")
            MatusNetworkService.forgetWifiNetwork(subtitle)
        }
    }

    // React to network state and connection signals
    Connections {
        function onNetworksUpdated() {
            MatusLogger.log("NetDetail", "Networks updated, count: " + MatusNetworkService.wifiNetworks.count)
            root._rebuildSections()
        }

        function onConnectionChanged() {
            MatusLogger.log("NetDetail", "Connection changed")
            root._rebuildSections()
        }

        function onPasswordRequired(ssid) {
            MatusLogger.log("NetDetail", "Password required for: " + ssid)
            root.showPasswordPopup(ssid, "")
        }

        function onEnterpriseCredentialsRequired(ssid) {
            MatusLogger.log("NetDetail", "Enterprise credentials required for: " + ssid)
            root.showEnterprisePopup(ssid)
        }

        function onWifiEnabledChanged() {
            if (!MatusNetworkService.wifiEnabled) {
                if (MatusNetworkService.isScanning)
                    MatusNetworkService.stopScan()
                if (root.effTone === null)
                    offCookie.triggerLeap()
            } else if (!root.showEthernet) {
                MatusNetworkService.scanWifi()
            }
        }

        function onIsScanningChanged() {
            if (MatusNetworkService.isScanning) {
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

        target: MatusNetworkService
    }

    // Connection status bar overlay
    ConnectionStateBar {
        tone: root.effTone
        isError: root.errorStatuses.includes(MatusNetworkService.connectionStatus)
        statusText: root.statusMessages[MatusNetworkService.connectionStatus] ?? ""
    }
}

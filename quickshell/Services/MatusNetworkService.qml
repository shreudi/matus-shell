pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import Quickshell.Networking
import qs.Core

// Network service backed by Quickshell.Networking (only IP lookup and EAP use Process).
Item {
    id: root

    readonly property string networkStatus: {
        if (ethernetConnected)
            return "ethernet"
        if (wifiConnected)
            return "wifi"
        return "disconnected"
    }

    readonly property string primaryConnection: {
        if (ethernetConnected)
            return ethernetName
        if (wifiConnected)
            return currentWifiSSID
        return ""
    }

    readonly property var allDevices: Networking.devices?.values ?? []

    // First wifi / wired device (covers the typical single-device case).
    readonly property var wifiDev: allDevices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wiredDev: allDevices.find(d => d.type === DeviceType.Wired) ?? null

    // Connected wifi network (the one network object with connected === true).
    readonly property var connectedNet: {
        const dev = wifiDev
        if (!dev)
            return null
        const nets = dev.networks?.values ?? []
        for (const n of nets) {
            if (n.connected)
                return n
        }
        return null
    }

    property string ethernetIP: ""
    readonly property string ethernetInterface: wiredDev?.name ?? ""
    readonly property bool ethernetConnected: wiredDev?.connected ?? false
    readonly property string ethernetName: wiredDev?.network?.name ?? ""

    readonly property string wifiInterface: wifiDev?.name ?? ""
    readonly property bool wifiConnected: wifiDev?.connected ?? false
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiAvailable: wifiDev !== null
    readonly property string currentWifiSSID: connectedNet?.name ?? ""
    readonly property int wifiSignalStrength: Math.round((connectedNet?.signalStrength ?? 0) * 100)

    // Connectivity glyph shared by the bar pill, CC section, and dashboard:
    // signal bars on wifi, lan on ethernet, off glyph otherwise.
    readonly property string signalIcon: {
        if (wifiConnected) {
            if (wifiSignalStrength > 75)
                return "network_wifi"
            if (wifiSignalStrength > 50)
                return "network_wifi_3_bar"
            if (wifiSignalStrength > 25)
                return "network_wifi_2_bar"
            return "network_wifi_1_bar"
        }
        if (ethernetConnected)
            return "lan"
        return "signal_wifi_off"
    }

    readonly property alias wifiNetworks: wifiListModel

    // Debounced trigger to sync target networks model
    readonly property int networksTrigger: {
        const dev = root.wifiDev
        if (!dev)
            return 0
        const list = dev.networks?.values ?? []
        let sum = 0
        for (const n of list) {
            sum += Math.round(n.signalStrength * 100) + (n.connected ? 1 : 0) + (n.known ? 1 : 0)
        }
        return sum
    }

    // ssidToConnectionName: derived from known networks for consumer compat.
    // With the native API "known" is the saved state, so name maps to itself.
    readonly property var ssidToConnectionName: {
        const map = {}
        const dev = wifiDev
        if (!dev)
            return map
        const list = dev.networks?.values ?? []
        for (const n of list) {
            if (n.known && n.name)
                map[n.name] = n.name
        }
        return map
    }

    // Scanning state — reactive; set scannerEnabled on the device to control.
    readonly property bool isScanning: wifiDev?.scannerEnabled ?? false

    // Derived from pendingSSID so the connect-flow state machine cannot desync.
    readonly property bool isConnecting: pendingSSID !== ""
    property string connectingSSID: ""
    property string connectionError: ""
    property string connectionStatus: ""
    readonly property bool hasTerminalStatus: {
        const s = connectionStatus
        return s === "connected" || s === "failed" || s === "timeout" || s === "invalid_password" || s === "invalid_credentials"
    }

    // Internal connect-flow state.
    // pendingNetwork is re-resolved from the live model so we always track the
    // current WifiNetwork instance. Object identity captured at connect time can
    // go stale when the ObjectModel replaces instances during scan churn.
    property string pendingSSID: ""
    readonly property var pendingNetwork: {
        if (!pendingSSID || !wifiDev)
            return null
        return wifiDev.networks?.values?.find(n => n.name === pendingSSID) ?? null
    }

    signal networksUpdated
    signal connectionChanged
    signal passwordRequired(string ssid)
    signal enterpriseCredentialsRequired(string ssid)
    signal connectionResult(string status)

    // Enterprise (WPA-EAP / 802.1X) uses nmcli; native WifiNetwork only handles PSK/SAE.
    function isEnterpriseSecurity(security) {
        return security === WifiSecurityType.Wpa2Eap || security === WifiSecurityType.WpaEap || security === WifiSecurityType.Leap || security === WifiSecurityType.DynamicWep
    }

    // Clears all in-flight connect-flow state. Called by the enterprise
    // credentials popup's cancel path so a stale timeout can never overwrite a
    // user-initiated cancel.
    function cancelPendingConnect() {
        connectingSSID = ""
        pendingSSID = ""
        connectionTimeoutTimer.stop()
        connectionStatus = ""
    }

    function syncWifiModel() {
        const dev = root.wifiDev
        if (!dev) {
            wifiListModel.clear()
            root.networksUpdated()
            return
        }
        const list = dev.networks?.values ?? []
        const target = []
        const seen = new Set()
        for (const net of list) {
            if (!net?.name || seen.has(net.name))
                continue
            seen.add(net.name)
            target.push({
                "ssid": net.name,
                "signal": Math.round(net.signalStrength * 100),
                "secured": net.security !== WifiSecurityType.Open,
                // Enterprise (WPA-EAP / 802.1X) networks need identity+password and
                // are connected via nmcli (see connectToEnterpriseWifi). DynamicWep
                // is also 802.1X-based and routed through the same EAP flow.
                "enterprise": isEnterpriseSecurity(net.security),
                "connected": net.connected,
                "saved": net.known,
                // Connected networks stay in the top section even if not known.
                "savedSection": net.known || net.connected
            })
        }
        target.sort((a, b) => {
            if (a.savedSection !== b.savedSection)
                return a.savedSection ? -1 : 1
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1
            return b.signal - a.signal
        })

        const updateProperties = (index, targetItem, currentItem) => {
            if (currentItem.signal !== targetItem.signal)
                wifiListModel.setProperty(index, "signal", targetItem.signal)
            if (currentItem.secured !== targetItem.secured)
                wifiListModel.setProperty(index, "secured", targetItem.secured)
            if (currentItem.enterprise !== targetItem.enterprise)
                wifiListModel.setProperty(index, "enterprise", targetItem.enterprise)
            if (currentItem.connected !== targetItem.connected)
                wifiListModel.setProperty(index, "connected", targetItem.connected)
            if (currentItem.saved !== targetItem.saved)
                wifiListModel.setProperty(index, "saved", targetItem.saved)
            if (currentItem.savedSection !== targetItem.savedSection)
                wifiListModel.setProperty(index, "savedSection", targetItem.savedSection)
        }

        // Sync target array to wifiListModel incrementally
        for (let i = 0; i < target.length; i++) {
            const item = target[i]
            if (i < wifiListModel.count) {
                const current = wifiListModel.get(i)
                if (current.ssid === item.ssid) {
                    updateProperties(i, item, current)
                } else {
                    let foundIdx = -1
                    for (let j = i + 1; j < wifiListModel.count; j++) {
                        if (wifiListModel.get(j).ssid === item.ssid) {
                            foundIdx = j
                            break
                        }
                    }
                    if (foundIdx !== -1) {
                        wifiListModel.move(foundIdx, i, 1)
                        updateProperties(i, item, wifiListModel.get(i))
                    } else {
                        wifiListModel.insert(i, item)
                    }
                }
            } else {
                wifiListModel.append(item)
            }
        }
        while (wifiListModel.count > target.length) {
            wifiListModel.remove(wifiListModel.count - 1)
        }
        root.networksUpdated()
    }

    function scanWifi() {
        if (!wifiDev || !wifiEnabled)
            return
        MatusLogger.log("Net", "Starting WiFi scan")
        wifiDev.scannerEnabled = true
    }

    function stopScan() {
        if (!wifiDev)
            return
        wifiDev.scannerEnabled = false
    }

    function toggleWifi() {
        MatusLogger.log("Net", "Toggling WiFi " + (wifiEnabled ? "off" : "on"))
        Networking.wifiEnabled = !Networking.wifiEnabled
    }

    function connectToWifi(ssid, password, bssid) {
        if (isConnecting) {
            MatusLogger.warn("Net", "Already connecting, ignoring request")
            return
        }

        // Find the native WifiNetwork object by SSID.
        const network = wifiDev?.networks?.values?.find(n => n.name === ssid) ?? null
        if (!network) {
            MatusLogger.warn("Net", "SSID not found in scan results: " + ssid)
            return
        }

        const secured = network.security !== WifiSecurityType.Open
        const known = network.known
        const isEnterprise = isEnterpriseSecurity(network.security)

        // Proactive enterprise prompt: EAP networks need identity + password,
        // not just a PSK. Hand off to the dedicated enterprise connect flow.
        if (isEnterprise && !known) {
            MatusLogger.log("Net", "Enterprise credentials required for " + ssid)
            connectionStatus = "enterprise_required"
            enterpriseCredentialsRequired(ssid)
            return
        }

        // Proactive password prompt: if secured + not saved + no password supplied → ask first.
        if (secured && !known && !password) {
            MatusLogger.log("Net", "Password required for " + ssid)
            connectionStatus = "password_required"
            passwordRequired(ssid)
            return
        }

        MatusLogger.log("Net", "Connecting to " + ssid + (password ? " (with password)" : ""))
        connectingSSID = ssid
        connectionError = ""
        connectionStatus = "connecting"
        pendingSSID = ssid
        connectionTimeoutTimer.restart()

        if (password) {
            network.connectWithPsk(password)
        } else {
            network.connect()
        }
    }

    // Enterprise (WPA-EAP / 802.1X) connection via nmcli. Quickshell's native
    // WifiNetwork API only exposes connect()/connectWithPsk() (both gated to
    // PSK/SAE); there is no QML path to configure 802.1X settings on a brand-
    // new connection profile. nmcli is a one-shot Process spawn (tier 3 of the
    // service priority ladder) — NetworkManager then reactively updates the
    // Quickshell Networking model, so the existing onConnectedChanged handler
    // completes the success path. Only PEAP/MSCHAPv2 (the standard eduroam
    // set) is offered; TLS (needs client-cert UX) and LEAP (Cisco legacy) are
    // not supported.
    function connectToEnterpriseWifi(ssid, identity, password) {
        if (isConnecting) {
            MatusLogger.warn("Net", "Already connecting, ignoring enterprise request")
            return
        }
        if (!identity || !password) {
            MatusLogger.warn("Net", "Enterprise connect needs identity + password")
            connectionStatus = "invalid_credentials"
            return
        }
        if (!wifiInterface) {
            MatusLogger.warn("Net", "Cannot connect to enterprise WiFi - no interface")
            connectionStatus = "failed"
            connectionError = "No Wi-Fi interface"
            return
        }

        MatusLogger.log("Net", "Connecting to enterprise WiFi (PEAP/MSCHAPv2): " + ssid)
        connectingSSID = ssid
        connectionError = ""
        connectionStatus = "connecting"
        pendingSSID = ssid
        connectionTimeoutTimer.restart()

        // Stash args for the Process; set running=true to launch. bash receives
        // positional args so identity/password need no shell escaping.
        eapConnectProcess.ssidArg = ssid
        eapConnectProcess.ifaceArg = wifiInterface
        eapConnectProcess.identityArg = identity
        eapConnectProcess.passwordArg = password
        eapConnectProcess.running = true
    }

    function disconnectWifi() {
        if (!wifiDev) {
            MatusLogger.warn("Net", "No WiFi device to disconnect")
            return
        }
        MatusLogger.log("Net", "Disconnecting WiFi")
        if (isConnecting) {
            connectingSSID = ""
            pendingSSID = ""
            connectionTimeoutTimer.stop()
        }
        wifiDev.disconnect()
        connectionStatus = ""
        connectionChanged()
    }

    function forgetWifiNetwork(ssid) {
        const network = wifiDev?.networks?.values?.find(n => n.name === ssid) ?? null
        if (!network) {
            MatusLogger.warn("Net", "Cannot forget — SSID not found: " + ssid)
            return
        }
        MatusLogger.log("Net", "Forgetting network: " + ssid)
        if (isConnecting && connectingSSID === ssid) {
            connectingSSID = ""
            pendingSSID = ""
            connectionStatus = ""
            connectionTimeoutTimer.stop()
        }
        network.forget()
    }

    onNetworksTriggerChanged: rebuildTimer.restart()
    onWifiDevChanged: syncWifiModel()
    onWifiEnabledChanged: syncWifiModel()

    Component.onCompleted: syncWifiModel()

    onEthernetConnectedChanged: {
        if (ethernetConnected) {
            MatusLogger.log("Net", "Ethernet connected on " + ethernetInterface)
            getEthernetIP.running = true
        } else {
            ethernetIP = ""
            MatusLogger.log("Net", "Ethernet disconnected")
        }
        connectionChanged()
    }

    onWifiConnectedChanged: {
        MatusLogger.log("Net", "WiFi connected: " + wifiConnected + " (" + currentWifiSSID + ")")
        connectionChanged()
    }

    onCurrentWifiSSIDChanged: connectionChanged()

    onConnectionStatusChanged: {
        if (root.hasTerminalStatus)
            statusClearTimer.restart()
    }

    Connections {
        function onConnectionFailed(reason) {
            MatusLogger.warn("Net", "Connection failed: " + ConnectionFailReason.toString(reason) + " for " + root.pendingSSID)
            // Capture target SSID + security before clearing pendingSSID below.
            // Enterprise networks need identity + password (Credentials popup),
            // PSK networks need just a password (Password popup).
            const pendingSsid = root.pendingSSID
            const pendingSec = root.pendingNetwork?.security
            const isEnterprise = isEnterpriseSecurity(pendingSec)
            switch (reason) {
            case ConnectionFailReason.NoSecrets:
                // Secrets still missing after our proactive check — prompt again.
                if (isEnterprise) {
                    root.connectionStatus = "invalid_credentials"
                    root.enterpriseCredentialsRequired(pendingSsid)
                } else {
                    root.connectionStatus = "password_required"
                    root.passwordRequired(pendingSsid)
                }
                break
            case ConnectionFailReason.WifiAuthTimeout:
                // Enterprise auth timeouts are treated as credential failures
                // ("Wrong credentials"); PSK timeouts map to "Wrong password".
                root.connectionStatus = isEnterprise ? "invalid_credentials" : "invalid_password"
                break
            default:
                root.connectionStatus = "failed"
            }
            root.connectionError = ConnectionFailReason.toString(reason)
            root.connectingSSID = ""
            root.pendingSSID = ""
        }

        function onConnectedChanged() {
            if (!root.pendingNetwork?.connected)
                return
            MatusLogger.log("Net", "Connected to " + root.pendingSSID)
            root.connectionStatus = "connected"
            root.connectionError = ""
            root.connectingSSID = ""
            root.connectionResult("connected")
            root.connectionChanged()
            root.pendingSSID = ""
        }

        enabled: root.pendingNetwork !== null
        target: root.pendingNetwork
    }

    ListModel {
        id: wifiListModel
    }

    Timer {
        id: rebuildTimer

        interval: 150
        repeat: false
        onTriggered: syncWifiModel()
    }

    Timer {
        id: statusClearTimer

        interval: 3000
        repeat: false
        onTriggered: {
            if (root.hasTerminalStatus)
                root.connectionStatus = ""
        }
    }

    // Safety timeout: NM usually fires connectionFailed, but this is a backstop.
    Timer {
        id: connectionTimeoutTimer

        interval: 30000
        repeat: false
        onTriggered: {
            if (!root.isConnecting)
                return
            MatusLogger.warn("Net", "Connection timeout for " + root.connectingSSID)
            root.connectionStatus = "timeout"
            root.connectingSSID = ""
            root.connectionResult("timeout")
            root.pendingSSID = ""
        }
    }

    Process {
        id: getEthernetIP

        command: root.ethernetInterface ? ["ip", "-4", "addr", "show", root.ethernetInterface] : []
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                const match = text.match(/inet (\d+\.\d+\.\d+\.\d+)/)
                root.ethernetIP = match ? match[1] : ""
                MatusLogger.log("Net", "Ethernet IP: " + root.ethernetIP)
            }
        }
    }

    // Enterprise Wi-Fi via nmcli (PEAP/MSCHAPv2 only); native API cannot create EAP profiles.
    Process {
        id: eapConnectProcess

        // Arg slots populated by connectToEnterpriseWifi before running=true.
        property string ssidArg: ""
        property string ifaceArg: ""
        property string identityArg: ""
        property string passwordArg: ""
        // Stash stderr text from the collector; classification happens in
        // onExited where the exit code is available. nmcli can emit GLib/DBus
        // warnings to stderr on successful connections, so non-empty stderr
        // alone is not a reliable failure signal.
        property string stderrText: ""

        running: false

        // bash -c "script" name arg1 arg2 ... — $0 = "matushell", $1 = ssid,
        // $2 = iface, $3 = identity, $4 = password. Positional args bypass
        // shell-escaping concerns entirely. `nmcli connection delete` is run
        // best-effort (|| true) so a first-time connect with no prior profile
        // does not abort the chain. The trailing `|| { ...; false; }` cleans up
        // the profile if `connection up` fails (e.g. wrong credentials) so the
        // next attempt can re-prompt instead of being gated by isSaved.
        // EAP method is fixed to PEAP/MSCHAPv2; system-ca-certs is disabled
        // (server cert not verified).
        // ponytail: $4 (password) rides in argv for ~1s, readable via /proc or
        // ps by same-user/root. Upgrade to a secret-agent/stdin feed if local
        // process credential exposure becomes a concern.
        command: ["bash", "-c", "nmcli connection delete \"$1\" >/dev/null 2>&1 || true; nmcli connection add type wifi ifname \"$2\" con-name \"$1\" ssid \"$1\" -- wifi-sec.key-mgmt wpa-eap 802-1x.eap peap 802-1x.phase2-auth mschapv2 802-1x.identity \"$3\" 802-1x.password \"$4\" 802-1x.system-ca-certs no && nmcli connection up \"$1\" || { nmcli connection delete \"$1\" >/dev/null 2>&1; false; }", "matushell", ssidArg, ifaceArg, identityArg, passwordArg]

        stdout: StdioCollector {
            onStreamFinished: {
                // nmcli prints success ("Connection '...' (...) successfully added."
                // and "Connection successfully activated") to stdout. We rely on
                // the reactive onConnectedChanged handler to flip connectionStatus
                // to "connected" once NetworkManager completes activation.
                MatusLogger.log("Net", "EAP connect stdout: " + (text || "").trim())
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                eapConnectProcess.stderrText = text || ""
            }
        }

        // Fired after stdout/stderr streams are drained. exitCode is the
        // authoritative failure signal — non-zero means the chain failed (and
        // the profile was already cleaned up by the shell `|| { ... }` branch).
        onExited: function (exitCode) {
            if (exitCode === 0)
                return

            // Race guard: the reactive onConnectionFailed handler may have
            // already resolved this attempt (e.g. NM fired WifiAuthTimeout
            // before the process exited). Both paths clean up the profile.
            if (root.pendingSSID === "")
                return
            const err = (eapConnectProcess.stderrText || "").trim()
            MatusLogger.warn("Net", "EAP connection failed (exit " + exitCode + "): " + err)

            // Classify failure. Secrets/auth/eap keywords → credentials;
            // everything else → generic failure.
            const lower = err.toLowerCase()
            if (lower.includes("secret") || lower.includes("auth") || lower.includes("password") || lower.includes("credential") || lower.includes("eap"))
                root.connectionStatus = "invalid_credentials"
            else
                root.connectionStatus = "failed"
            root.connectionError = err
            root.connectingSSID = ""
            root.pendingSSID = ""
            root.connectionTimeoutTimer.stop()
        }
    }
}

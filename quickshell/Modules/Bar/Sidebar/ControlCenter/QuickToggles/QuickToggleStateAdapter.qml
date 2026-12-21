pragma ComponentBehavior: Bound

import "QuickToggleCatalog.js" as QuickToggleCatalog
import QtQuick
import qs.Core
import qs.Services

// Maps raw system service state into a normalized TileState contract.
Item {
    id: root

    property string toggleType: ""
    property var connectedBluetoothDev: null

    readonly property var currentTile: {
        const type = root.toggleType
        switch (type) {
        case "network":
            {
                const eth = MatusNetworkService.ethernetConnected
                const wifiConn = MatusNetworkService.wifiConnected
                const strength = MatusNetworkService.wifiSignalStrength
                return {
                    name: QuickToggleCatalog.displayName(type),
                    statusText: eth ? "Ethernet" : (wifiConn ? (MatusNetworkService.currentWifiSSID || "Connected") : "Disconnected"),
                    icon: MatusNetworkService.signalIcon || "wifi",
                    toggled: Boolean(MatusNetworkService.wifiEnabled || eth),
                    heroValue: eth ? "LAN" : (wifiConn ? String(strength) : ""),
                    heroLevel: (eth || !wifiConn) ? -1 : (strength / 100)
                }
            }
        case "bluetooth":
            {
                const dev = root.connectedBluetoothDev
                const hasBat = dev && dev.batteryAvailable
                const batVal = hasBat ? (dev.battery <= 1 ? dev.battery * 100 : dev.battery) : 0
                return {
                    name: QuickToggleCatalog.displayName(type),
                    statusText: MatusBluetoothService.connected ? "Connected" : (MatusBluetoothService.btEnabled ? "On" : "Off"),
                    icon: MatusBluetoothService.statusIcon || "bluetooth",
                    toggled: Boolean(MatusBluetoothService.btEnabled),
                    heroValue: hasBat ? String(Math.round(batVal)) : "",
                    heroLevel: hasBat ? Math.min(1, dev.battery <= 1 ? dev.battery : dev.battery / 100) : -1
                }
            }
        case "audio":
            {
                const vol = MatusAudioService.outputVolume || 0
                const muted = MatusAudioService.outputMuted
                return {
                    name: muted ? "Output Off" : "Output On",
                    statusText: muted ? "Muted" : (vol + "%"),
                    icon: QuickToggleCatalog.volumeIcon(vol, muted),
                    toggled: Boolean(!muted && vol > 0),
                    heroValue: String(vol),
                    heroLevel: vol / 100
                }
            }
        case "mic":
            {
                const vol = MatusAudioService.inputVolume || 0
                const muted = MatusAudioService.inputMuted
                return {
                    name: muted ? "Mic Off" : "Mic On",
                    statusText: muted ? "Muted" : (vol + "%"),
                    icon: QuickToggleCatalog.micIcon(vol, muted),
                    toggled: Boolean(!muted && vol > 0),
                    heroValue: String(vol),
                    heroLevel: vol / 100
                }
            }
        case "nightLight":
            return {
                name: QuickToggleCatalog.displayName(type),
                statusText: MatusNightLightService.nightLightEnabled ? "On" : "Off",
                icon: QuickToggleCatalog.defaultIcon(type) || "nightlight",
                toggled: Boolean(MatusNightLightService.nightLightEnabled),
                heroValue: "",
                heroLevel: -1
            }
        case "idleInhibitor":
            return {
                name: QuickToggleCatalog.displayName(type),
                statusText: MatusIdleService.idleInhibited ? "Active" : "Off",
                icon: QuickToggleCatalog.defaultIcon(type) || "coffee",
                toggled: Boolean(MatusIdleService.idleInhibited),
                heroValue: "",
                heroLevel: -1
            }
        case "dnd":
            return {
                name: QuickToggleCatalog.displayName(type),
                statusText: MatusNotificationService.dndEnabled ? "On" : "Off",
                icon: QuickToggleCatalog.defaultIcon(type) || "notifications_off",
                toggled: Boolean(MatusNotificationService.dndEnabled),
                heroValue: "",
                heroLevel: -1
            }
        case "gameMode":
            return {
                name: QuickToggleCatalog.displayName(type),
                statusText: MatusGamemodeService.active ? "Active" : "Off",
                icon: QuickToggleCatalog.defaultIcon(type) || "sports_esports",
                toggled: Boolean(MatusGamemodeService.active),
                heroValue: "",
                heroLevel: -1
            }
        case "powerProfile":
            {
                const prof = MatusPowerProfileService.activeProfile || "balanced"
                const profIcon = prof === "performance" ? "rocket_launch" : (prof === "power-saver" ? "energy_savings_leaf" : "airwave")
                return {
                    name: QuickToggleCatalog.displayName(type),
                    statusText: prof.charAt(0).toUpperCase() + prof.slice(1).replace("-", " "),
                    icon: profIcon,
                    toggled: true,
                    heroValue: "",
                    heroLevel: -1
                }
            }
        case "screenRecord":
            return {
                name: QuickToggleCatalog.displayName(type),
                statusText: MatusRecorderService.isRecording ? (MatusRecorderService.formattedElapsed || "Recording") : "Ready",
                icon: QuickToggleCatalog.defaultIcon(type) || "screen_record",
                toggled: Boolean(MatusRecorderService.isRecording),
                heroValue: "",
                heroLevel: -1
            }
        default:
            return {
                name: QuickToggleCatalog.displayName(type),
                statusText: "",
                icon: QuickToggleCatalog.defaultIcon(type) || "tune",
                toggled: false,
                heroValue: "",
                heroLevel: -1
            }
        }
    }

    readonly property string name: currentTile.name
    readonly property string statusText: currentTile.statusText
    readonly property string icon: currentTile.icon
    readonly property bool toggled: currentTile.toggled
    readonly property bool available: true
    readonly property string heroValue: currentTile.heroValue
    readonly property real heroLevel: currentTile.heroLevel
    readonly property string heroUnit: (heroValue === "" || heroLevel < 0) ? "" : "%"

    readonly property string endpointType: QuickToggleCatalog.endpointType(root.toggleType)
    readonly property bool centerExpandedIcon: QuickToggleCatalog.centerExpandedIcon(root.toggleType)
    readonly property bool hasMenu: QuickToggleCatalog.hasMenu(root.toggleType)
    readonly property string menuDialog: QuickToggleCatalog.menuDialog(root.toggleType)

    // Telemetry fields for MetricFace
    readonly property bool connecting: {
        if (root.toggleType === "network")
            return MatusNetworkService.isConnecting
        if (root.toggleType === "bluetooth")
            return MatusBluetoothService.discovering
        return false
    }

    readonly property string caption: {
        if (root.toggleType === "network") {
            if (MatusNetworkService.ethernetConnected)
                return "Ethernet"
            if (root.connecting)
                return "Connecting"
            if (!MatusNetworkService.wifiEnabled)
                return "Wi-Fi off"
            if (!MatusNetworkService.wifiConnected)
                return "Disconnected"
            return "Wi-Fi"
        }
        if (root.toggleType === "bluetooth") {
            if (MatusBluetoothService.connected)
                return "Bluetooth · Connected"
            if (root.connecting)
                return "Bluetooth · Searching..."
            if (MatusBluetoothService.btEnabled)
                return "Bluetooth · No devices"
            return "Bluetooth off"
        }
        if (root.toggleType === "mic") {
            return MatusAudioService.inputMuted ? "Audio input · Muted" : "Audio input"
        }
        if (root.toggleType === "audio") {
            return MatusAudioService.outputMuted ? "Audio output · Muted" : "Audio output"
        }
        return root.name
    }

    readonly property string title: {
        if (root.toggleType === "network") {
            if (MatusNetworkService.ethernetConnected)
                return MatusNetworkService.ethernetName || "Ethernet"
            return MatusNetworkService.currentWifiSSID || "Wi-Fi"
        }
        if (root.toggleType === "bluetooth") {
            return root.connectedBluetoothDev !== null ? (root.connectedBluetoothDev.name || "Bluetooth") : (MatusBluetoothService.btEnabled ? "No devices" : "Bluetooth")
        }
        if (root.toggleType === "mic") {
            return MatusAudioService.defaultSourceDescription || "Input"
        }
        if (root.toggleType === "audio") {
            return MatusAudioService.defaultSinkDescription || "Output"
        }
        return root.statusText
    }

    readonly property bool isInput: root.toggleType === "mic"
    readonly property color accentColor: isInput ? Theming.tertiary : Theming.primary
    readonly property color accentContainerColor: isInput ? Theming.tertiaryContainer : Theming.primaryContainer
    readonly property color onAccentContainerColor: isInput ? Theming.tertiaryContainerOn : Theming.primaryContainerOn

    readonly property string shapeRest: {
        if (!root.toggled && root.toggleType !== "audio" && root.toggleType !== "mic")
            return "Circle"
        if (root.toggleType === "network" || root.toggleType === "bluetooth")
            return root.toggled ? "Cookie9Sided" : (root.connecting ? "SoftBurst" : "Circle")
        if (root.toggleType === "mic")
            return (!MatusAudioService.inputMuted && MatusAudioService.inputVolume > 0) ? "Clover4Leaf" : "Circle"
        if (root.toggleType === "audio")
            return (!MatusAudioService.outputMuted && MatusAudioService.outputVolume > 0) ? "Cookie9Sided" : "Circle"
        return root.toggled ? "Cookie9Sided" : "Circle"
    }

    readonly property string shapeHover: {
        if (!root.toggled && !root.connecting && root.toggleType !== "audio" && root.toggleType !== "mic")
            return "Circle"
        if (root.connecting)
            return "Sunny"
        if (root.toggleType === "mic")
            return "Sunny"
        return "Cookie12Sided"
    }

    // Consolidated TileState snapshot contract
    readonly property var state: ({
            "id": root.toggleType,
            "name": root.name,
            "statusText": root.statusText,
            "icon": root.icon,
            "toggled": root.toggled,
            "available": root.available,
            "hasMenu": root.hasMenu,
            "heroValue": root.heroValue,
            "heroUnit": root.heroUnit,
            "heroLevel": root.heroLevel,
            "endpointType": root.endpointType,
            "centerExpandedIcon": root.centerExpandedIcon,
            "connecting": root.connecting,
            "caption": root.caption,
            "title": root.title,
            "shapeRest": root.shapeRest,
            "shapeHover": root.shapeHover,
            "accentColor": root.accentColor,
            "accentContainerColor": root.accentContainerColor,
            "onAccentContainerColor": root.onAccentContainerColor
        })
}

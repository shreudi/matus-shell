pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

// Expressive hero status and control card for the Network & Wi-Fi subpage
HubHeroCard {
    id: root

    property bool scanning: MatusNetworkService.isScanning

    readonly property bool _wifiOn: MatusNetworkService.wifiEnabled
    readonly property bool _wifiConn: MatusNetworkService.wifiConnected
    readonly property bool _ethConn: MatusNetworkService.ethernetConnected
    readonly property bool _scanActive: root.visible && root.scanning
    readonly property string _securityLabel: {
        const net = MatusNetworkService.connectedNet
        if (!net)
            return ""
        switch (net.security) {
        case WifiSecurityType.Wpa3SuiteB192:
            return "WPA3 Suite-B"
        case WifiSecurityType.Sae:
            return "WPA3"
        case WifiSecurityType.Wpa2Eap:
            return "WPA2 Enterprise"
        case WifiSecurityType.Wpa2Psk:
            return "WPA2"
        case WifiSecurityType.WpaEap:
            return "WPA Enterprise"
        case WifiSecurityType.WpaPsk:
            return "WPA"
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep:
            return "WEP"
        case WifiSecurityType.Leap:
            return "LEAP"
        case WifiSecurityType.Owe:
            return "OWE"
        case WifiSecurityType.Open:
            return "Open"
        default:
            return ""
        }
    }
    readonly property string _statusText: {
        if (!MatusNetworkService.wifiAvailable)
            return "No Wi-Fi adapter"
        if (!root._wifiOn)
            return "Wi-Fi off"
        if (root.scanning)
            return "Scanning…"
        if (root._wifiConn) {
            const sig = MatusNetworkService.wifiSignalStrength
            return (Networking.connectivity === NetworkConnectivity.Full ? "Online" : "Connected") + " · " + sig + "%"
        }
        return "Disconnected"
    }
    readonly property string _heroTitle: {
        if (!MatusNetworkService.wifiAvailable)
            return "No wireless radio"
        if (!root._wifiOn)
            return "Wi-Fi is turned off"
        if (root._wifiConn)
            return MatusNetworkService.currentWifiSSID
        return "Ready to connect"
    }
    readonly property int _sealShape: {
        if (root.scanning)
            return MaterialShape.Shape.SoftBurst
        if (root._wifiConn)
            return MaterialShape.Shape.Cookie9Sided
        if (root._wifiOn)
            return MaterialShape.Shape.Cookie6Sided
        return MaterialShape.Shape.Circle
    }

    property real _pulsePhase: 0.0

    signal scanRequested
    signal stopScanRequested
    signal disconnectRequested

    implicitHeight: contentRow.implicitHeight + Math.round(44 * Theming.paddingMultiplier)
    interactive: MatusNetworkService.wifiAvailable
    watermarkShape: MaterialShape.Shape.SoftBurst
    watermarkActive: root._wifiOn
    watermarkRotation: root._pulsePhase * 45
    loading: root.scanning && root._wifiOn
    onClicked: {
        MatusSoundService.playUi(root._wifiOn ? "ui-toggle-off" : "ui-toggle-on")
        MatusNetworkService.toggleWifi()
    }

    // Gentle radar rotation while scanning (strictly gated on visible)
    NumberAnimation on _pulsePhase {
        running: root._scanActive && root._wifiOn
        from: 0.0
        to: 1.0
        duration: MatusMotion.scaledMs(4200)
        loops: Animation.Infinite
    }

    RowLayout {
        id: contentRow

        anchors.fill: parent
        anchors.leftMargin: Math.round(24 * Theming.paddingMultiplier)
        anchors.rightMargin: Math.round(24 * Theming.paddingMultiplier)
        anchors.topMargin: Math.round(22 * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round(22 * Theming.paddingMultiplier)
        spacing: Math.round(22 * Theming.spacingMultiplier)

        // Left expressive layered MaterialShape signal emblem
        Item {
            Layout.preferredWidth: Math.round(118 * Theming.paddingMultiplier)
            Layout.preferredHeight: Math.round(118 * Theming.paddingMultiplier)
            Layout.alignment: Qt.AlignVCenter

            // Outer breathing halo
            MaterialShape {
                anchors.centerIn: parent
                implicitSize: Math.round(118 * Theming.paddingMultiplier)
                shape: MaterialShape.Shape.VerySunny
                color: Theming.withAlpha(root.effTone.acc, root._wifiConn ? 0.16 : (root._wifiOn ? 0.10 : 0.04))
                scale: root._scanActive ? (0.96 + 0.08 * Math.sin(root._pulsePhase * Math.PI * 2)) : (root._wifiConn ? 1.0 : 0.90)
                rotation: root._pulsePhase * 360

                Behavior on scale {
                    enabled: !root._scanActive

                    MatusAnim {
                        type: MatusAnim.SlowSpatial
                    }
                }

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // Middle tonal seal
            MaterialShape {
                anchors.centerIn: parent
                implicitSize: Math.round(86 * Theming.paddingMultiplier)
                shape: root._sealShape
                color: root.effTone.bg
                rotation: root._scanActive ? (-root._pulsePhase * 120) : 0

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // Inner accent core badge
            MaterialShape {
                anchors.centerIn: parent
                implicitSize: Math.round(54 * Theming.paddingMultiplier)
                shape: root._wifiConn ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Circle
                color: root._wifiOn ? (root._wifiConn ? root.effTone.acc : Theming.withAlpha(root.effTone.acc, 0.22)) : root.effTone.well

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: root._wifiOn ? (root._wifiConn ? MatusNetworkService.signalIcon : "wifi_find") : "signal_wifi_off"
                fill: root._wifiConn ? 1.0 : 0.0
                color: root._wifiOn ? (root._wifiConn ? root.effTone.accOn : root.effTone.acc) : root.effTone.onVariant
                font.pixelSize: Math.round(28 * Theming.fontMultiplier)

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }

        // Right status editorial block + metadata pills + controls
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(10 * Theming.spacingMultiplier)

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(10 * Theming.spacingMultiplier)

                DeviceMetaPill {
                    tone: root.effTone
                    accentDot: true
                    dotColor: root._wifiConn ? root.effTone.acc : root.effTone.onVariant
                    text: root._statusText
                }

                Item {
                    Layout.fillWidth: true
                }

                MatusToggleSwitch {
                    tone: root.effTone
                    checked: root._wifiOn
                    enabled: MatusNetworkService.wifiAvailable
                    onToggled: MatusNetworkService.toggleWifi()
                }
            }

            MatusText {
                Layout.fillWidth: true
                text: root._heroTitle
                color: root.effTone.on
                size: Math.round(22 * Theming.fontMultiplier)
                weight: MatusText.Weight.DemiBold
                elide: Text.ElideRight
            }

            // Compact inline metadata pills (auto-hidden when empty)
            Flow {
                Layout.fillWidth: true
                spacing: Math.round(6 * Theming.spacingMultiplier)

                DeviceMetaPill {
                    tone: root.effTone
                    iconName: "router"
                    text: MatusNetworkService.wifiInterface
                    mono: true
                }

                DeviceMetaPill {
                    tone: root.effTone
                    iconName: "lock"
                    text: root._securityLabel
                }

                DeviceMetaPill {
                    tone: root.effTone
                    iconName: "memory"
                    text: MatusNetworkService.wifiDev?.address ?? ""
                    mono: true
                }

                DeviceMetaPill {
                    tone: root.effTone
                    visible: root._ethConn
                    iconName: "settings_ethernet"
                    text: MatusNetworkService.ethernetIP !== "" ? MatusNetworkService.ethernetIP : "Ethernet"
                    mono: MatusNetworkService.ethernetIP !== ""
                }
            }

            // Action buttons
            RowLayout {
                Layout.fillWidth: true
                visible: MatusNetworkService.wifiAvailable && root._wifiOn
                spacing: Math.round(8 * Theming.spacingMultiplier)

                MatusButton {
                    tone: root.effTone
                    size: MatusButton.Size.S
                    restRadius: Math.round(18 * Theming.radiusMultiplier)
                    active: root.scanning
                    iconName: root.scanning ? "stop" : "refresh"
                    text: root.scanning ? "Stop scan" : "Scan networks"
                    onClicked: {
                        if (root.scanning)
                            root.stopScanRequested()
                        else
                            root.scanRequested()
                    }
                }

                MatusButton {
                    visible: root._wifiConn
                    tone: root.effTone
                    size: MatusButton.Size.S
                    restRadius: Math.round(18 * Theming.radiusMultiplier)
                    iconName: "link_off"
                    text: "Disconnect"
                    onClicked: root.disconnectRequested()
                }
            }
        }
    }
}

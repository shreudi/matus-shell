pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Expressive hero status and control card for the Network & Wi-Fi subpage
Rectangle {
    id: root

    property var tone: null
    property bool scanning: MatusNetworkService.isScanning

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("devices")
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

    readonly property bool _cardInteractive: MatusNetworkService.wifiAvailable
    property real _pulsePhase: 0.0

    signal scanRequested
    signal stopScanRequested
    signal disconnectRequested

    implicitHeight: contentRow.implicitHeight + Math.round(44 * Theming.paddingMultiplier)
    radius: Math.round(28 * Theming.radiusMultiplier)
    color: root.effTone.row
    scale: root._cardInteractive ? (cardMouse.pressed ? 0.99 : (cardMouse.containsMouse ? 1.005 : 1.0)) : 1.0
    transformOrigin: Item.Center

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // Hover overlay
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        visible: root._cardInteractive && cardMouse.containsMouse
        color: Theming.withAlpha(root.effTone.on, Theming.opacityHover)
    }

    // Click ripple
    MatusRipple {
        id: cardRipple

        anchors.fill: parent
        cornerRadius: root.radius
        clip: true
        rippleColor: root.effTone.acc
        enabled: root._cardInteractive
    }

    // Whole-card click toggles Wi-Fi (sits behind interactive buttons & switch)
    MouseArea {
        id: cardMouse

        anchors.fill: parent
        hoverEnabled: root._cardInteractive
        enabled: root._cardInteractive
        cursorShape: root._cardInteractive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: mouse => cardRipple.triggerRipple(mouse.x, mouse.y)
        onClicked: {
            MatusSoundService.playUi(root._wifiOn ? "ui-toggle-off" : "ui-toggle-on")
            MatusNetworkService.toggleWifi()
        }
    }

    // Clipped corner watermark + integrated bottom scan progress rail
    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"

        MaterialShape {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: Math.round(-48 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(-54 * Theming.paddingMultiplier)
            implicitSize: Math.round(180 * Theming.paddingMultiplier)
            shape: MaterialShape.Shape.SoftBurst
            color: Theming.withAlpha(root.effTone.acc, root._wifiOn ? 0.055 : 0.025)
            rotation: root._pulsePhase * 45

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        MatusLoadingIndicator {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            barHeight: Math.round(4 * Theming.paddingMultiplier)
            running: root.scanning && root._wifiOn
            indicatorColor: root.effTone.acc
            trackColor: Theming.withAlpha(root.effTone.acc, 0.14)
        }
    }

    // Gentle radar rotation while scanning (strictly gated on visible)
    NumberAnimation on _pulsePhase {
        running: root._scanActive && root._wifiOn
        from: 0.0
        to: 1.0
        duration: 4200
        loops: Animation.Infinite
        easing.type: Easing.Linear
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
                    dotColor: root._wifiConn ? root.effTone.acc : (root._wifiOn ? root.effTone.onVariant : root.effTone.onVariant)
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

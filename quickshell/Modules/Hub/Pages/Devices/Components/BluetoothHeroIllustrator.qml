pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Expressive hero status and orbiting-device card for the Connected devices subpage
Rectangle {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("devices")
    readonly property bool _btOn: MatusBluetoothService.btEnabled
    readonly property bool _discovering: MatusBluetoothService.discovering
    readonly property bool _scanActive: root.visible && root._discovering
    readonly property var _connectedDevices: {
        const values = MatusBluetoothService.devices?.values ?? []
        const out = []
        for (let i = 0; i < values.length; i++) {
            if (values[i] && values[i].connected)
                out.push(values[i])
        }
        return out
    }
    readonly property var _primaryDevice: root._connectedDevices.length > 0 ? root._connectedDevices[0] : null
    readonly property int _primaryBattery: {
        const d = root._primaryDevice
        if (!d || !d.batteryAvailable)
            return -1
        return Math.round(d.battery <= 1 ? d.battery * 100 : d.battery)
    }
    readonly property string _statusText: {
        if (!MatusBluetoothService.available)
            return "No adapter"
        if (!root._btOn)
            return "Bluetooth off"
        if (root._discovering)
            return "Scanning nearby…"
        if (root._connectedDevices.length === 1)
            return "1 connected"
        if (root._connectedDevices.length > 1)
            return root._connectedDevices.length + " connected"
        return "Ready to pair"
    }
    readonly property string _heroTitle: {
        if (!MatusBluetoothService.available)
            return "No Bluetooth adapter"
        if (!root._btOn)
            return "Bluetooth is turned off"
        if (root._primaryDevice)
            return MatusBluetoothService.getDisplayName(root._primaryDevice)
        return "Connected devices"
    }

    readonly property bool _cardInteractive: MatusBluetoothService.available
    property real _orbitPhase: 0.0

    signal toggleScanRequested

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

    // Whole-card click toggles Bluetooth (sits behind interactive buttons & switch)
    MouseArea {
        id: cardMouse

        anchors.fill: parent
        hoverEnabled: root._cardInteractive
        enabled: root._cardInteractive
        cursorShape: root._cardInteractive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: mouse => cardRipple.triggerRipple(mouse.x, mouse.y)
        onClicked: {
            MatusSoundService.playUi(root._btOn ? "ui-toggle-off" : "ui-toggle-on")
            MatusBluetoothService.toggle()
        }
    }

    // Clipped corner watermark + integrated bottom discovery rail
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
            shape: MaterialShape.Shape.Cookie12Sided
            color: Theming.withAlpha(root.effTone.acc, root._btOn ? 0.055 : 0.025)
            rotation: root._orbitPhase * 40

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
            running: root._discovering && root._btOn
            indicatorColor: root.effTone.acc
            trackColor: Theming.withAlpha(root.effTone.acc, 0.14)
        }
    }

    // Gentle pulse/spin animation while discovering (strictly gated on visible)
    NumberAnimation on _orbitPhase {
        running: root._scanActive && root._btOn
        from: 0.0
        to: 1.0
        duration: 4600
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

        // Left expressive hub-and-orbit Bluetooth illustration
        Item {
            Layout.preferredWidth: Math.round(124 * Theming.paddingMultiplier)
            Layout.preferredHeight: Math.round(118 * Theming.paddingMultiplier)
            Layout.alignment: Qt.AlignVCenter

            // Outer ambient halo
            MaterialShape {
                anchors.centerIn: parent
                implicitSize: Math.round(116 * Theming.paddingMultiplier)
                shape: MaterialShape.Shape.Cookie12Sided
                color: Theming.withAlpha(root.effTone.acc, root._connectedDevices.length > 0 ? 0.16 : (root._btOn ? 0.10 : 0.04))
                scale: root._scanActive ? (0.95 + 0.08 * Math.sin(root._orbitPhase * Math.PI * 2)) : 1.0
                rotation: root._orbitPhase * 180

                Behavior on scale {
                    enabled: !root._scanActive

                    MatusAnim {
                        type: MatusAnim.SlowSpatial
                    }
                }
            }

            // Center core seal
            MaterialShape {
                anchors.centerIn: parent
                implicitSize: Math.round(68 * Theming.paddingMultiplier)
                shape: root._btOn ? (root._connectedDevices.length > 0 ? MaterialShape.Shape.Cookie7Sided : MaterialShape.Shape.Cookie6Sided) : MaterialShape.Shape.Circle
                color: root._btOn ? (root._connectedDevices.length > 0 ? root.effTone.acc : root.effTone.bg) : root.effTone.well

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: MatusBluetoothService.statusIcon
                color: root._btOn ? (root._connectedDevices.length > 0 ? root.effTone.accOn : root.effTone.acc) : root.effTone.onVariant
                font.pixelSize: Math.round(30 * Theming.fontMultiplier)
            }

            // Orbiting satellite badge 1 (primary connected device icon)
            Rectangle {
                visible: root._btOn && root._connectedDevices.length >= 1
                width: Math.round(36 * Theming.paddingMultiplier)
                height: width
                radius: width / 2
                color: "transparent"
                x: parent.width - width
                y: Math.round(4 * Theming.paddingMultiplier)

                MaterialShape {
                    anchors.fill: parent
                    shape: MaterialShape.Shape.Cookie4Sided
                    color: root.effTone.bg
                    strokeWidth: Math.round(2 * Theming.paddingMultiplier)
                    strokeColor: root.effTone.row
                }

                MatusIcon {
                    anchors.centerIn: parent
                    text: root._connectedDevices.length >= 1 ? MatusBluetoothService.getDeviceIcon(root._connectedDevices[0]) : "devices"
                    fill: 1.0
                    color: root.effTone.acc
                    font.pixelSize: Math.round(18 * Theming.fontMultiplier)
                }
            }

            // Orbiting satellite badge 2 (only shown when a second device is connected)
            Item {
                visible: root._btOn && root._connectedDevices.length >= 2
                width: Math.round(30 * Theming.paddingMultiplier)
                height: width
                x: Math.round(2 * Theming.paddingMultiplier)
                y: parent.height - height - Math.round(6 * Theming.paddingMultiplier)

                MaterialShape {
                    anchors.fill: parent
                    shape: MaterialShape.Shape.Clover4Leaf
                    color: root.effTone.bg
                    strokeWidth: Math.round(2 * Theming.paddingMultiplier)
                    strokeColor: root.effTone.row
                }

                MatusIcon {
                    anchors.centerIn: parent
                    text: root._connectedDevices.length >= 2 ? MatusBluetoothService.getDeviceIcon(root._connectedDevices[1]) : ""
                    fill: 1.0
                    color: root.effTone.acc
                    font.pixelSize: Math.round(15 * Theming.fontMultiplier)
                }
            }
        }

        // Middle editorial status block + adapter pills + controls
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(10 * Theming.spacingMultiplier)

            DeviceMetaPill {
                tone: root.effTone
                accentDot: true
                dotColor: root._connectedDevices.length > 0 ? root.effTone.acc : root.effTone.onVariant
                text: root._statusText
            }

            MatusText {
                Layout.fillWidth: true
                text: root._heroTitle
                color: root.effTone.on
                size: Math.round(22 * Theming.fontMultiplier)
                weight: MatusText.Weight.DemiBold
                elide: Text.ElideRight
            }

            // Adapter metadata pills
            Flow {
                Layout.fillWidth: true
                spacing: Math.round(6 * Theming.spacingMultiplier)

                DeviceMetaPill {
                    tone: root.effTone
                    iconName: "bluetooth"
                    text: MatusBluetoothService.adapter?.name ?? ""
                }

                DeviceMetaPill {
                    tone: root.effTone
                    iconName: "developer_board"
                    text: MatusBluetoothService.adapter?.adapterId ?? ""
                    mono: true
                }
            }

            // Primary scan control
            RowLayout {
                Layout.fillWidth: true
                visible: MatusBluetoothService.available && root._btOn
                spacing: Math.round(8 * Theming.spacingMultiplier)

                MatusButton {
                    tone: root.effTone
                    size: MatusButton.Size.S
                    restRadius: Math.round(18 * Theming.radiusMultiplier)
                    active: root._discovering
                    iconName: root._discovering ? "stop" : "bluetooth_searching"
                    text: root._discovering ? "Stop scanning" : "Pair new device"
                    onClicked: root.toggleScanRequested()
                }
            }
        }

        // Right column: master toggle pinned top-right
        ColumnLayout {
            Layout.alignment: Qt.AlignRight | Qt.AlignTop
            Layout.fillHeight: true
            spacing: Math.round(4 * Theming.spacingMultiplier)

            MatusToggleSwitch {
                Layout.alignment: Qt.AlignRight
                tone: root.effTone
                checked: root._btOn
                enabled: MatusBluetoothService.available
                onToggled: MatusBluetoothService.toggle()
            }

            Item {
                Layout.fillHeight: true
            }
        }
    }

    // Giant M3E display battery readout anchored bottom-right without inflating card height
    Row {
        visible: root._btOn && root._primaryBattery >= 0
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: Math.round(22 * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round(6 * Theming.paddingMultiplier)
        spacing: Math.round(4 * Theming.spacingMultiplier)

        // Plump rounded single-color vector bolt matching the numeral cap height
        Shape {
            id: boltShape

            readonly property color _boltColor: root._primaryBattery <= 20 ? Theming.error : root.effTone.acc

            anchors.verticalCenter: batValueText.verticalCenter
            width: Math.round(50 * Theming.fontMultiplier)
            height: Math.round(70 * Theming.fontMultiplier)
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: boltShape._boltColor
                strokeColor: boltShape._boltColor
                strokeWidth: Math.round(9 * Theming.paddingMultiplier)
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap

                PathSvg {
                    path: {
                        const w = boltShape.width
                        const h = boltShape.height
                        return "M " + (w * 0.60) + " " + (h * 0.14) + " L " + (w * 0.22) + " " + (h * 0.54) + " L " + (w * 0.48) + " " + (h * 0.54) + " L " + (w * 0.40) + " " + (h * 0.86) + " L " + (w * 0.78) + " " + (h * 0.45) + " L " + (w * 0.52) + " " + (h * 0.45) + " Z"
                    }
                }
            }
        }

        MatusText {
            id: batValueText

            text: String(root._primaryBattery)
            color: root._primaryBattery <= 20 ? Theming.error : root.effTone.acc
            size: Math.round(96 * Theming.fontMultiplier)
            weight: MatusText.Weight.Bold
            font.letterSpacing: -2.0 * Theming.fontMultiplier
            axes: ({
                    "wght": 850,
                    "wdth": 100,
                    "ROND": 100,
                    "opsz": Math.min(144, Math.max(6, batValueText.size))
                })
            font.features: ({
                    "tnum": 1
                })
        }

        MatusText {
            id: batPercentSuffix

            anchors.top: batValueText.top
            anchors.topMargin: Math.round(16 * Theming.paddingMultiplier)
            text: "%"
            color: root._primaryBattery <= 20 ? Theming.withAlpha(Theming.error, 0.85) : Theming.withAlpha(root.effTone.acc, 0.78)
            size: Math.round(36 * Theming.fontMultiplier)
            weight: MatusText.Weight.Bold
            axes: ({
                    "wght": 800,
                    "wdth": 100,
                    "ROND": 100,
                    "opsz": Math.min(144, Math.max(6, batPercentSuffix.size))
                })
        }
    }
}

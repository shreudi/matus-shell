pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Visual
import qs.Modules.Bar.Sidebar.Dialogs.Details as Details

Item {
    id: root

    property string activeDialog: ""
    property var bar: null
    property string effectiveMode: "float"
    property bool isLeft: false
    property real cardWidth: Math.round(width * 0.92)
    property real cardHeight: Math.round(height * 0.60)

    readonly property bool isFloat: effectiveMode === "float"
    readonly property bool isWaterdrop: effectiveMode === "waterdrop"

    readonly property real leftCornerRadius: (isFloat || (isWaterdrop && !isLeft)) ? Theming.radiusLg : 0
    readonly property real rightCornerRadius: (isFloat || (isWaterdrop && isLeft)) ? Theming.radiusLg : 0
    readonly property real cornerRadiusTL: leftCornerRadius
    readonly property real cornerRadiusBL: leftCornerRadius
    readonly property real cornerRadiusTR: rightCornerRadius
    readonly property real cornerRadiusBR: rightCornerRadius

    // Holds the active dialog type during exit animation so content stays rendered
    property string displayedDialog: ""
    readonly property bool isOpen: activeDialog !== ""
    property real openProgress: 0.0

    readonly property string dialogTitle: {
        switch (displayedDialog) {
        case "wifi":
            return "Network Connection"
        case "bluetooth":
            return "Bluetooth Connection"
        case "audioOutput":
            return "Output Devices"
        case "audioInput":
            return "Input Devices"
        default:
            return ""
        }
    }

    signal closeRequested

    onActiveDialogChanged: {
        if (activeDialog !== "") {
            displayedDialog = activeDialog
            openProgress = 1.0
            root.forceActiveFocus()
        } else {
            openProgress = 0.0
        }
    }

    anchors.fill: parent
    visible: openProgress > 0.001
    z: 50

    Keys.onEscapePressed: event => {
        root.closeRequested()
        event.accepted = true
    }

    Behavior on openProgress {
        NumberAnimation {
            duration: root.isOpen ? MatusMotion.durationFastSpatial : MatusMotion.durationMedium1
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.isOpen ? MatusMotion.curveFastSpatial : MatusMotion.curveFastEffects
            onRunningChanged: {
                if (!running && !root.isOpen)
                    root.displayedDialog = ""
            }
        }
    }

    // Background dimming scrim
    Rectangle {
        anchors.fill: parent
        color: Theming.withAlpha(Theming.scrim, 0.45)
        opacity: Math.min(1.0, root.openProgress)
        topLeftRadius: root.cornerRadiusTL
        topRightRadius: root.cornerRadiusTR
        bottomLeftRadius: root.cornerRadiusBL
        bottomRightRadius: root.cornerRadiusBR

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeRequested()
        }
    }

    // Centered dialog card overlay
    Rectangle {
        id: dialogCard

        anchors.centerIn: parent
        width: root.cardWidth
        height: root.cardHeight
        radius: Theming.radiusLg
        color: Theming.surfaceContainerLow
        border.width: 1
        border.color: Theming.withAlpha(Theming.outlineVariant, 0.3)
        clip: true

        opacity: Math.min(1.0, root.openProgress)
        scale: 0.92 + 0.08 * root.openProgress

        transform: Translate {
            y: Math.round(16 * Theming.spacingMultiplier * (1 - root.openProgress))
        }

        // Full-surface hover & click sink to consume clicks inside the dialog
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onClicked: function (event) {
                event.accepted = true
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theming.panelPadding
            spacing: Theming.spacingSm

            // Top Navigation Header
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Theming.rowHeightSlim
                spacing: Theming.spacingMd

                MatusIconButton {
                    iconName: "arrow_back"
                    buttonSize: Math.round(36 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    bgColor: Theming.surfaceContainerHigh
                    iconColor: Theming.surfaceOn
                    hoverColor: Theming.primaryContainer
                    hoverIconColor: Theming.primaryContainerOn
                    onClicked: root.closeRequested()
                }

                MatusText {
                    text: root.dialogTitle
                    size: Theming.fontSizeLarge
                    weight: MatusText.Weight.DemiBold
                    color: Theming.surfaceOn
                    Layout.fillWidth: true
                }

                MatusToggleSwitch {
                    id: dialogToggle

                    Layout.alignment: Qt.AlignVCenter
                    visible: (root.displayedDialog === "wifi" && MatusNetworkService.wifiAvailable && !MatusNetworkService.ethernetConnected) || (root.displayedDialog === "bluetooth" && MatusBluetoothService.adapter !== null)
                    checked: {
                        if (root.displayedDialog === "wifi")
                            return MatusNetworkService.wifiEnabled
                        if (root.displayedDialog === "bluetooth")
                            return MatusBluetoothService.btEnabled
                        return false
                    }
                    onToggled: {
                        if (root.displayedDialog === "wifi")
                            MatusNetworkService.toggleWifi()
                        else if (root.displayedDialog === "bluetooth")
                            MatusBluetoothService.toggle()
                    }
                }
            }

            // Header divider doubling as the scan progress rail
            Item {
                Layout.fillWidth: true
                Layout.topMargin: Theming.spacingSm
                implicitHeight: Math.max(scanRail.barHeight, 1)

                MatusDivider {
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: scanRail.running ? 0 : 1

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                MatusLoadingIndicator {
                    id: scanRail

                    anchors.fill: parent
                    running: contentLoader.item?.progressVisible === true
                }
            }

            // Dialog Content Viewport
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Loader {
                    id: contentLoader

                    anchors.fill: parent
                    active: root.displayedDialog !== ""

                    sourceComponent: {
                        switch (root.displayedDialog) {
                        case "wifi":
                            return wifiDialogComponent
                        case "bluetooth":
                            return bluetoothDialogComponent
                        case "audioOutput":
                            return audioOutputComponent
                        case "audioInput":
                            return audioInputComponent
                        default:
                            return null
                        }
                    }
                }
            }
        }
    }

    Component {
        id: wifiDialogComponent

        Details.NetworkDetail {
            bar: root.bar
        }
    }

    Component {
        id: bluetoothDialogComponent

        Details.BluetoothDetail {
            bar: root.bar
        }
    }

    Component {
        id: audioOutputComponent

        Details.AudioOutputDetail {}
    }

    Component {
        id: audioInputComponent

        Details.AudioInputDetail {}
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Pages.Devices.Components
import qs.Modules.Bar.Sidebar.Dialogs.Details as Details

// Hub Network & Wi-Fi page pairing an expressive hero illustrator with Sidebar's NetworkDetail
ColumnLayout {
    id: root

    property var tone: QsWindow.window?.currentTone ?? HubRegistry.cardTone("devices")

    spacing: Math.round(8 * Theming.spacingMultiplier)

    // Subpage title header matching HubPageBase
    MatusText {
        Layout.fillWidth: true
        Layout.leftMargin: Theming.spacingMd + Math.round(6 * Theming.paddingMultiplier)
        Layout.rightMargin: Theming.spacingMd + Math.round(6 * Theming.paddingMultiplier)
        text: "Network & Wi-Fi"
        color: root.tone.on
        size: Math.round(28 * Theming.fontMultiplier)
        weight: MatusText.Weight.DemiBold
    }

    // Reused Sidebar NetworkDetail with scrollable hero illustrator
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        Details.NetworkDetail {
            id: networkDetail

            tone: root.tone
            scrollableHeader: true
            hideEmptyAvailable: true
            showScanRail: false
            showWifiWhileEthernet: true

            headerComponent: Component {
                Column {
                    width: parent ? parent.width : 0
                    spacing: Math.round(12 * Theming.spacingMultiplier)

                    // Ethernet banner (only shown when wired link is active)
                    Rectangle {
                        visible: MatusNetworkService.ethernetConnected
                        width: parent.width
                        implicitHeight: ethRow.implicitHeight + Math.round(28 * Theming.paddingMultiplier)
                        radius: Math.round(24 * Theming.radiusMultiplier)
                        color: root.tone.row

                        RowLayout {
                            id: ethRow

                            anchors.fill: parent
                            anchors.leftMargin: Math.round(18 * Theming.paddingMultiplier)
                            anchors.rightMargin: Math.round(18 * Theming.paddingMultiplier)
                            anchors.topMargin: Math.round(14 * Theming.paddingMultiplier)
                            anchors.bottomMargin: Math.round(14 * Theming.paddingMultiplier)
                            spacing: Math.round(14 * Theming.spacingMultiplier)

                            MaterialShapeIcon {
                                restShape: MaterialShape.Shape.Cookie4Sided
                                iconName: "settings_ethernet"
                                iconSize: Theming.iconSize
                                padding: Math.round(12 * Theming.paddingMultiplier)
                                containerColor: root.tone.acc
                                iconColor: root.tone.accOn
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Math.round(4 * Theming.spacingMultiplier)

                                MatusText {
                                    Layout.fillWidth: true
                                    text: MatusNetworkService.ethernetName || "Ethernet connected"
                                    color: root.tone.on
                                    size: Math.round(15 * Theming.fontMultiplier)
                                    weight: MatusText.Weight.DemiBold
                                    elide: Text.ElideRight
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: Math.round(6 * Theming.spacingMultiplier)

                                    DeviceMetaPill {
                                        tone: root.tone
                                        iconName: "cable"
                                        text: MatusNetworkService.ethernetInterface
                                        mono: true
                                    }

                                    DeviceMetaPill {
                                        tone: root.tone
                                        iconName: "public"
                                        text: MatusNetworkService.ethernetIP
                                        mono: true
                                    }

                                    DeviceMetaPill {
                                        tone: root.tone
                                        iconName: "speed"
                                        text: (MatusNetworkService.wiredDev?.linkSpeed ?? 0) > 0 ? (MatusNetworkService.wiredDev.linkSpeed + " Mbps") : ""
                                    }
                                }
                            }
                        }
                    }

                    // Expressive Wi-Fi hero illustrator
                    NetworkHeroIllustrator {
                        width: parent.width
                        tone: root.tone
                        scanning: MatusNetworkService.isScanning
                        onScanRequested: {
                            networkDetail.manualScan = true
                            MatusNetworkService.scanWifi()
                        }
                        onStopScanRequested: MatusNetworkService.stopScan()
                        onDisconnectRequested: MatusNetworkService.disconnectWifi()
                    }
                }
            }
        }
    }
}

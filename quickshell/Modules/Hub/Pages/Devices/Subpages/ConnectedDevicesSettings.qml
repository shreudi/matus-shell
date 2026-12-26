pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Rows
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Pages.Devices.Components
import qs.Modules.Bar.Sidebar.Dialogs.Details as Details
import qs.Modules.Bar.Sidebar.Dialogs.Details.Components

// Hub Connected Devices (Bluetooth) page pairing an expressive hero illustrator with Sidebar's BluetoothDetail
ColumnLayout {
    id: root

    property var tone: QsWindow.window?.currentTone ?? HubRegistry.cardTone("devices")

    spacing: Math.round(8 * Theming.spacingMultiplier)

    // Subpage title header matching HubPageBase
    MatusText {
        Layout.fillWidth: true
        Layout.leftMargin: Theming.spacingMd + Math.round(6 * Theming.paddingMultiplier)
        Layout.rightMargin: Theming.spacingMd + Math.round(6 * Theming.paddingMultiplier)
        text: "Connected devices"
        color: root.tone.on
        size: Math.round(28 * Theming.fontMultiplier)
        weight: MatusText.Weight.DemiBold
    }

    // Reused Sidebar BluetoothDetail with scrollable hero illustrator & visibility toggles
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        Details.BluetoothDetail {
            id: btDetail

            tone: root.tone
            scrollableHeader: true
            showScanRail: false

            headerComponent: Component {
                BluetoothHeroIllustrator {
                    width: parent ? parent.width : 0
                    tone: root.tone
                    onToggleScanRequested: {
                        btDetail.manualScan = true
                        MatusBluetoothService.toggleDiscovery()
                    }
                }
            }

            footerComponent: Component {
                Column {
                    visible: MatusBluetoothService.btEnabled && MatusBluetoothService.adapter !== null
                    width: parent ? parent.width : 0
                    spacing: Math.round(2 * Theming.spacingMultiplier)

                    DeviceListSectionHeader {
                        tone: root.tone
                        label: "Visibility"
                    }

                    MatusToggleRow {
                        tone: root.tone
                        first: true
                        last: false
                        iconName: "visibility"
                        title: "Discoverable"
                        subtitle: "Allow nearby devices to find this one"
                        checked: MatusBluetoothService.adapter?.discoverable ?? false
                        onToggled: {
                            if (MatusBluetoothService.adapter)
                                MatusBluetoothService.adapter.discoverable = !MatusBluetoothService.adapter.discoverable
                        }
                    }

                    MatusToggleRow {
                        tone: root.tone
                        first: false
                        last: true
                        iconName: "link"
                        title: "Pairable"
                        subtitle: "Allow nearby devices to pair with this one"
                        checked: MatusBluetoothService.adapter?.pairable ?? false
                        onToggled: {
                            if (MatusBluetoothService.adapter)
                                MatusBluetoothService.adapter.pairable = !MatusBluetoothService.adapter.pairable
                        }
                    }
                }
            }
        }
    }
}

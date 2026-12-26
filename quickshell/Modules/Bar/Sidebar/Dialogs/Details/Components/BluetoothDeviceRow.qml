pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Visual

DeviceListRow {
    id: root

    required property var modelData
    required property int index

    property string deviceName: ""
    property string deviceIcon: "bluetooth"
    property bool isConnected: false
    property bool isBusy: false
    property bool isPaired: true
    property string busyStatus: ""

    readonly property int batteryPercent: {
        if (!root.modelData || !root.modelData.batteryAvailable)
            return -1
        const b = root.modelData.battery
        return Math.round(b <= 1 ? b * 100 : b)
    }

    readonly property string subtitleText: {
        if (root.isBusy) {
            if (root.busyStatus === "pairing")
                return "Pairing..."

            return "Connecting..."
        }
        if (root.isConnected)
            return root.batteryPercent >= 0 ? ("Connected \u2022 " + root.batteryPercent + "%") : "Connected"

        return root.isPaired ? "Saved" : "Available"
    }

    signal connectRequested
    signal disconnectRequested
    signal forgetRequested
    signal pairRequested

    active: root.isConnected
    busy: root.isBusy
    // Connected/busy rows lock; their disconnect affordance stays active
    interactive: !root.isConnected && !root.isBusy
    iconText: root.deviceIcon
    title: root.deviceName
    subtitle: root.subtitleText
    onClicked: {
        if (root.isPaired)
            root.connectRequested()
        else
            root.pairRequested()
    }

    trailingChildren: [
        DeviceListActionIcon {
            visible: root.isConnected && !root.isBusy
            tone: root.effTone
            text: "link_off"
            restColor: root._hubStyled ? root.mutedFgColor : root.activeFgColor
            onClicked: root.disconnectRequested()
        },
        DeviceListActionIcon {
            visible: root.isPaired && !root.isConnected && !root.isBusy
            tone: root.effTone
            text: "delete"
            restColor: root.mutedFgColor
            onClicked: root.forgetRequested()
        },
        MatusIcon {
            visible: !root.isPaired && !root.isBusy
            text: "add_circle_outline"
            color: root.accentColor
            font.pixelSize: Theming.iconSizeSm
            Layout.alignment: Qt.AlignVCenter
        }
    ]
}

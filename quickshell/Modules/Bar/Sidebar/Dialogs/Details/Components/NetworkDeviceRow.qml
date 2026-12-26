pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Visual

DeviceListRow {
    id: root

    required property int index
    required property string ssid
    required property int signal
    required property bool secured
    required property bool enterprise
    required property bool saved
    required property bool connected
    required property bool savedSection

    property bool isConnected: false
    property bool isConnectingNetwork: false

    signal connectRequested
    signal disconnectRequested
    signal forgetRequested

    active: root.isConnected
    busy: root.isConnectingNetwork
    // Connected/busy rows lock; their disconnect affordance stays active
    interactive: !root.isConnected && !root.isConnectingNetwork
    iconText: {
        const sig = root.signal
        if (sig >= 66)
            return "network_wifi"

        if (sig >= 33)
            return "network_wifi_2_bar"

        return "network_wifi_1_bar"
    }
    title: root.ssid || "Hidden Network"
    subtitle: {
        if (root.isConnectingNetwork)
            return "Connecting..."

        if (root.isConnected)
            return "Connected"

        if (root.enterprise)
            return "Enterprise"

        return root.secured ? "Secured" : "Open"
    }
    onClicked: root.connectRequested()

    // Metadata spans after the status subtitle
    subtitleSpans: [
        MatusText {
            visible: root.saved
            text: "\u2022"
            color: root.isConnected ? root.mutedFgColor : root.mutedFgColor
            size: root._hubStyled ? Theming.fontSizeSmallie : Theming.fontSizeSmall
        },
        MatusText {
            visible: root.saved
            text: "Saved"
            color: root.isConnected ? root.accentColor : root.accentColor
            size: root._hubStyled ? Theming.fontSizeSmallie : Theming.fontSizeSmall
            weight: root._hubStyled ? MatusText.Weight.Medium : MatusText.Weight.Regular
        },
        MatusText {
            text: "\u2022"
            color: root.mutedFgColor
            size: root._hubStyled ? Theming.fontSizeSmallie : Theming.fontSizeSmall
        },
        MatusText {
            text: root.signal + "%"
            color: root.mutedFgColor
            size: root._hubStyled ? Theming.fontSizeSmallie : Theming.fontSizeSmall
        }
    ]

    trailingChildren: [
        MatusIcon {
            visible: !root.isConnected && root.saved && !root.isConnectingNetwork
            text: "bookmark"
            fill: root._hubStyled ? 1.0 : 0.0
            color: root.accentColor
            font.pixelSize: Theming.iconSizeSm
            Layout.alignment: Qt.AlignVCenter
        },
        MatusIcon {
            visible: root.secured && !root.isConnected && !root.isConnectingNetwork
            text: "lock"
            color: root.mutedFgColor
            font.pixelSize: Theming.iconSizeSm
            Layout.alignment: Qt.AlignVCenter
        },
        DeviceListActionIcon {
            visible: root.isConnected && !root.isConnectingNetwork
            tone: root.effTone
            text: "link_off"
            restColor: root._hubStyled ? root.mutedFgColor : root.activeFgColor
            onClicked: root.disconnectRequested()
        },
        DeviceListActionIcon {
            visible: !root.isConnected && root.saved && !root.isConnectingNetwork
            tone: root.effTone
            text: "delete"
            restColor: root.mutedFgColor
            onClicked: root.forgetRequested()
        }
    ]
}

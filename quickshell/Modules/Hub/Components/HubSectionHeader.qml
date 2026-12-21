pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Visual
import qs.Modules.Hub

// Section title using Text padding so spacing works in both Column and Layout parents
MatusText {
    id: root

    property bool first: false
    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone

    objectName: "hubSectionHeader"
    // Width binding covers positioner parents; Layout parents override it
    // via fillWidth below.
    width: parent ? parent.width : implicitWidth
    topPadding: first ? 0 : Math.max(0, Math.round(12 * Theming.paddingMultiplier) - (parent && parent.spacing !== undefined ? parent.spacing : 0))
    bottomPadding: Math.round(6 * Theming.paddingMultiplier)
    leftPadding: Math.round(8 * Theming.paddingMultiplier)
    Layout.fillWidth: true
    color: root.effTone.acc
    size: Math.round(12 * Theming.fontMultiplier)
    weight: MatusText.Weight.DemiBold
    opacity: 0.9
    font.capitalization: Font.AllUppercase
}

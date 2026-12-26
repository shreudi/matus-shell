pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Visual

// Section heading for CC device lists, with an optional rescan action.
Item {
    id: root

    property string label: ""
    property bool interactive: false
    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null

    signal clicked

    // Covers positioner parents; Layout parents override via fillWidth below.
    width: parent ? parent.width : 0
    implicitHeight: 30 * Theming.paddingMultiplier
    Layout.fillWidth: true

    MatusText {
        anchors.top: parent.top
        anchors.topMargin: Theming.spacingSm
        anchors.left: parent.left
        anchors.leftMargin: Theming.spacingSm
        text: root.label
        color: root.effTone ? root.effTone.acc : Theming.primary
        size: Math.round(12 * Theming.fontMultiplier)
        weight: MatusText.Weight.DemiBold
        opacity: Theming.opacityNearFull
        font.capitalization: Font.AllUppercase
    }

    // Rescan affordance for interactive headers
    MatusIcon {
        visible: root.interactive
        anchors.right: parent.right
        anchors.rightMargin: Theming.spacingSm
        anchors.top: parent.top
        anchors.topMargin: Theming.spacingSm
        text: "refresh"
        color: root.effTone ? root.effTone.acc : Theming.primary
        font.pixelSize: Theming.iconSizeSm
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        enabled: root.interactive
        onClicked: root.clicked()
    }
}

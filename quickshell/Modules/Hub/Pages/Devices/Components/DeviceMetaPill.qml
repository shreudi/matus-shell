pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Visual
import qs.Modules.Hub

// Compact tonal pill displaying a single icon + metadata value
Rectangle {
    id: root

    property string iconName: ""
    property string text: ""
    property bool mono: false
    property bool accentDot: false
    property color dotColor: root.effTone.acc
    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("devices")

    visible: root.text !== ""
    implicitHeight: Math.round(28 * Theming.paddingMultiplier)
    implicitWidth: pillRow.implicitWidth + Math.round(20 * Theming.paddingMultiplier)
    radius: implicitHeight / 2
    color: root.effTone.well

    RowLayout {
        id: pillRow

        anchors.centerIn: parent
        spacing: Math.round(6 * Theming.spacingMultiplier)

        Rectangle {
            visible: root.accentDot
            Layout.preferredWidth: Math.round(7 * Theming.paddingMultiplier)
            Layout.preferredHeight: Math.round(7 * Theming.paddingMultiplier)
            radius: Layout.preferredWidth / 2
            color: root.dotColor
        }

        MatusIcon {
            visible: root.iconName !== "" && !root.accentDot
            text: root.iconName
            color: root.effTone.acc
            font.pixelSize: Math.round(14 * Theming.fontMultiplier)
        }

        MatusText {
            text: root.text
            color: root.effTone.on
            size: Math.round(12 * Theming.fontMultiplier)
            weight: MatusText.Weight.Medium
            font.family: root.mono ? Theming.fontFamilyMono : Theming.fontFamily
            elide: Text.ElideRight
            Layout.maximumWidth: Math.round(180 * Theming.paddingMultiplier)
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual

// Shared override-inactive warning and daemon error retry banners for Hyprland Hub pages.
ColumnLayout {
    id: root

    required property var tone
    property bool overrideActive: MatusWindowsService.overrideActive

    spacing: Math.round(10 * Theming.spacingMultiplier)
    visible: !root.overrideActive || MatusWindowsService.error !== ""

    // Override inactive warning banner
    MatusConnectedRect {
        visible: !root.overrideActive
        Layout.fillWidth: true
        first: true
        last: true
        tone: root.tone
        color: root.tone ? root.tone.row : Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)
        implicitHeight: warnRow.implicitHeight + Math.round(28 * Theming.paddingMultiplier)

        RowLayout {
            id: warnRow

            anchors.fill: parent
            anchors.leftMargin: Math.round(18 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(18 * Theming.paddingMultiplier)
            anchors.topMargin: Math.round(14 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(14 * Theming.paddingMultiplier)
            spacing: Math.round(14 * Theming.spacingMultiplier)

            MaterialShapeIcon {
                Layout.alignment: Qt.AlignVCenter
                restShape: MaterialShape.Shape.Cookie6Sided
                iconName: "lock"
                iconSize: Theming.iconSizeSm
                padding: Math.round(11 * Theming.paddingMultiplier)
                containerColor: root.tone ? root.tone.acc : Theming.primary
                iconColor: root.tone ? root.tone.accOn : Theming.primaryOn
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(2 * Theming.spacingMultiplier)

                MatusText {
                    Layout.fillWidth: true
                    text: "Window overrides requires Matus's Hyprland Lua config"
                    color: root.tone ? root.tone.on : Theming.surfaceOn
                    size: Math.round(14 * Theming.fontMultiplier)
                    weight: MatusText.Weight.DemiBold
                }

                MatusText {
                    Layout.fillWidth: true
                    text: "Changes are disabled until shell-override.lua is loaded."
                    color: root.tone ? root.tone.onVariant : Theming.surfaceVariantOn
                    size: Math.round(12 * Theming.fontMultiplier)
                    wrapMode: Text.WordWrap
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                radius: height / 2
                color: root.tone ? root.tone.well : Theming.surfaceContainerHigh
                implicitWidth: setupRow.implicitWidth + Math.round(16 * Theming.paddingMultiplier)
                implicitHeight: Math.round(28 * Theming.paddingMultiplier)

                RowLayout {
                    id: setupRow

                    anchors.centerIn: parent
                    spacing: Math.round(6 * Theming.spacingMultiplier)

                    MatusIcon {
                        text: "terminal"
                        color: root.tone ? root.tone.on : Theming.surfaceOn
                        font.pixelSize: Math.round(14 * Theming.fontMultiplier)
                    }

                    MatusText {
                        text: "matus setup"
                        color: root.tone ? root.tone.on : Theming.surfaceOn
                        size: Math.round(12 * Theming.fontMultiplier)
                        weight: MatusText.Weight.Medium
                        font.family: Theming.fontFamilyMono
                    }
                }
            }
        }
    }

    // Daemon error banner
    MatusConnectedRect {
        visible: MatusWindowsService.error !== ""
        Layout.fillWidth: true
        first: true
        last: true
        tone: root.tone
        color: Theming.errorContainer
        implicitHeight: errRow.implicitHeight + Math.round(24 * Theming.paddingMultiplier)

        RowLayout {
            id: errRow

            anchors.fill: parent
            anchors.leftMargin: Math.round(18 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(18 * Theming.paddingMultiplier)
            anchors.topMargin: Math.round(12 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(12 * Theming.paddingMultiplier)
            spacing: Math.round(12 * Theming.spacingMultiplier)

            MatusIcon {
                text: "error"
                color: Theming.errorContainerOn
                font.pixelSize: Theming.iconSize
            }

            MatusText {
                Layout.fillWidth: true
                text: MatusWindowsService.error
                color: Theming.errorContainerOn
                size: Math.round(13 * Theming.fontMultiplier)
                wrapMode: Text.WordWrap
            }

            MatusButton {
                text: "Retry"
                size: MatusButton.Size.XS
                tone: root.tone
                onClicked: MatusWindowsService.refresh()
            }
        }
    }
}

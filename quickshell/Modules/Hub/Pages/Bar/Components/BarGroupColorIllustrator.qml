pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Rows
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Components

MatusConnectedRect {
    id: root

    property var tone: null
    // Color roles offered for bar widget-group chrome ({ text, value }).
    property var roles: []

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    signal colorSelected(string role)

    Layout.fillWidth: true
    implicitHeight: Math.round(280 * Theming.paddingMultiplier)
    color: root.effTone.row

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "palette"
            title: "Group color"
            subtitle: root.roles.find(role => role.value === MatusConfig.bar.groupColor)?.text ?? "Surface"
            tone: root.effTone
        }

        // Swatch option grid — every role tile previews its real resolved color
        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: Math.round(10 * Theming.spacingMultiplier)
            rowSpacing: Math.round(10 * Theming.spacingMultiplier)

            Repeater {
                model: root.roles

                delegate: GridTile {
                    id: swatchTile

                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(84 * Theming.paddingMultiplier)
                    tone: root.effTone
                    active: MatusConfig.bar.groupColor === modelData.value
                    onClicked: root.colorSelected(modelData.value)

                    Column {
                        anchors.centerIn: parent
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusColorSwatch {
                            anchors.horizontalCenter: parent.horizontalCenter
                            colors: [Theming.resolveBarGroupColor(swatchTile.modelData.value)]
                        }

                        MatusText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: swatchTile.modelData.text
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.Medium
                            color: swatchTile.active ? root.effTone.accOn : root.effTone.on

                            Behavior on color {
                                MatusColorAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

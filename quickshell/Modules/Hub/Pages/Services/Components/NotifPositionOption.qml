pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Rows
import qs.Modules.Hub
import qs.Modules.Hub.Components

// Corner picker for notification popups: preview stage + 4-corner option grid.
MatusConnectedRect {
    id: root

    property var tone: null
    property string position: "bottom-right"

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    readonly property bool _isLeft: root.position.indexOf("left") !== -1
    readonly property bool _isTop: root.position.indexOf("top") !== -1

    signal positionSelected(string position)

    Layout.fillWidth: true
    implicitHeight: contentLayout.implicitHeight + Theming.spacingLg
    color: root.effTone.row

    ColumnLayout {
        id: contentLayout

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "open_with"
            title: "Popup position"
            subtitle: "Popups stack in the " + root.position.replace("-", " ") + " screen corner"
            tone: root.effTone
        }

        // Miniature screen preview — popups re-stack into the selected corner
        Rectangle {
            id: positionStage

            readonly property real _edge: Math.round(12 * Theming.paddingMultiplier)

            Layout.fillWidth: true
            implicitHeight: Math.round(124 * Theming.paddingMultiplier)
            radius: Math.round(12 * Theming.radiusMultiplier)
            color: root.effTone.bg
            clip: true

            // Mini notification stack (arithmetic x/y — never opposing anchor flips)
            Column {
                id: notifStack

                spacing: Math.round(6 * Theming.spacingMultiplier)
                x: root._isLeft ? positionStage._edge : positionStage.width - width - positionStage._edge
                y: root._isTop ? positionStage._edge : positionStage.height - height - positionStage._edge

                Behavior on x {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                Behavior on y {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                Repeater {
                    model: 2

                    Rectangle {
                        width: Math.round(150 * Theming.paddingMultiplier)
                        height: Math.round(34 * Theming.paddingMultiplier)
                        radius: Math.round(8 * Theming.radiusMultiplier)
                        color: root.effTone.pill

                        Row {
                            anchors.fill: parent
                            anchors.margins: Math.round(8 * Theming.paddingMultiplier)
                            spacing: Math.round(7 * Theming.spacingMultiplier)

                            Rectangle {
                                width: Math.round(18 * Theming.paddingMultiplier)
                                height: width
                                radius: width / 2
                                color: root.effTone.acc
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Math.round(4 * Theming.paddingMultiplier)

                                Rectangle {
                                    width: Math.round(64 * Theming.paddingMultiplier)
                                    height: Math.round(4 * Theming.paddingMultiplier)
                                    radius: height / 2
                                    color: Theming.withAlpha(root.effTone.on, 0.55)
                                }

                                Rectangle {
                                    width: Math.round(40 * Theming.paddingMultiplier)
                                    height: Math.round(4 * Theming.paddingMultiplier)
                                    radius: height / 2
                                    color: Theming.withAlpha(root.effTone.on, 0.28)
                                }
                            }
                        }
                    }
                }
            }
        }

        HubOptionGrid {
            Layout.fillWidth: true
            tone: root.effTone
            columns: 4
            tileHeight: Math.round(72 * Theming.paddingMultiplier)
            currentValue: root.position
            model: [
                {
                    "label": "Top Left",
                    "value": "top-left",
                    "icon": "north_west"
                },
                {
                    "label": "Top Right",
                    "value": "top-right",
                    "icon": "north_east"
                },
                {
                    "label": "Bottom Left",
                    "value": "bottom-left",
                    "icon": "south_west"
                },
                {
                    "label": "Bottom Right",
                    "value": "bottom-right",
                    "icon": "south_east"
                }
            ]
            onSelected: function (value) {
                root.positionSelected(value)
            }
        }
    }
}

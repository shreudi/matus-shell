pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

Item {
    id: root

    property bool anyHolding: false

    property bool _expanded: false
    readonly property real _buttonSize: Math.round(44 * Theming.paddingMultiplier)
    readonly property real _rowHeight: Math.round(52 * Theming.paddingMultiplier)

    signal focusRequested

    function _toggle(): void {
        root._expanded = !root._expanded
        root.focusRequested()
    }

    implicitHeight: root._rowHeight
    implicitWidth: root._expanded ? contentRow.implicitWidth + Math.round(8 * Theming.paddingMultiplier) : root._rowHeight
    height: implicitHeight
    width: implicitWidth

    Behavior on implicitWidth {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    MouseArea {
        id: hoverMA

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }

    // Clipped pill content
    Item {
        id: contentWrapper

        anchors.fill: parent
        clip: true

        RowLayout {
            id: contentRow

            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: Math.round(4 * Theming.paddingMultiplier)
            spacing: Math.round(6 * Theming.spacingMultiplier)

            // Expanded power actions
            RowLayout {
                spacing: Math.round(6 * Theming.spacingMultiplier)
                visible: opacity > 0
                opacity: root._expanded ? 1 : 0
                scale: root._expanded ? 1 : 0.8

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                Behavior on scale {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                // Poweroff button
                LockPowerButton {
                    implicitWidth: root._buttonSize
                    implicitHeight: root._buttonSize
                    iconText: "power_settings_new"
                    hoverColor: Theming.error
                    requireHold: true
                    onTriggered: {
                        MatusLogger.log("Lock", "Executing poweroff")
                        MatusDaemonService.send("session_action", {
                            "sessionAction": "poweroff"
                        })
                    }
                    onFocusRequested: root.focusRequested()
                    onHoldStarted: root.anyHolding = true
                    onHoldCancelled: root.anyHolding = false
                }

                // Reboot button
                LockPowerButton {
                    implicitWidth: root._buttonSize
                    implicitHeight: root._buttonSize
                    iconText: "restart_alt"
                    hoverColor: Theming.error
                    requireHold: true
                    onTriggered: {
                        MatusLogger.log("Lock", "Executing reboot")
                        MatusDaemonService.send("session_action", {
                            "sessionAction": "reboot"
                        })
                    }
                    onFocusRequested: root.focusRequested()
                    onHoldStarted: root.anyHolding = true
                    onHoldCancelled: root.anyHolding = false
                }

                // Suspend button
                LockPowerButton {
                    implicitWidth: root._buttonSize
                    implicitHeight: root._buttonSize
                    iconText: "bedtime"
                    hoverColor: Theming.primary
                    requireHold: false
                    onTriggered: {
                        MatusLogger.log("Lock", "Executing suspend")
                        MatusIdleService.sleepRequested()
                        MatusDaemonService.send("session_action", {
                            "sessionAction": "suspend"
                        })
                    }
                    onFocusRequested: root.focusRequested()
                }
            }

            // Expand/collapse trigger
            Rectangle {
                implicitWidth: root._buttonSize
                implicitHeight: root._buttonSize
                radius: width / 2
                color: triggerMA.containsMouse ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover) : "transparent"

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                MatusIcon {
                    anchors.centerIn: parent
                    font.pixelSize: Theming.iconSizeLg
                    text: root._expanded ? "close" : "power_settings_new"
                    color: root._expanded ? Theming.surfaceOn : Theming.primary
                    rotation: root._expanded ? 90 : 0
                    renderType: Text.QtRendering

                    Behavior on rotation {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                MouseArea {
                    id: triggerMA

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root._toggle()
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes

Item {
    id: root

    property bool anyHolding: false

    property bool _expanded: false
    readonly property bool _isMaterial: MatusConfig.lockscreen.buttonStyle !== "simple"
    readonly property int _buttonSize: Math.round(44 * Theming.paddingMultiplier)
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
                    buttonSize: root._buttonSize
                    iconName: "power_settings_new"
                    actionColor: Theming.error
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
                    buttonSize: root._buttonSize
                    iconName: "restart_alt"
                    actionColor: Theming.error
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
                    buttonSize: root._buttonSize
                    iconName: "bedtime"
                    actionColor: Theming.primary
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
            MatusIconButton {
                buttonSize: root._buttonSize
                iconSize: Theming.iconSizeLg
                iconName: root._expanded ? "close" : "power_settings_new"
                engage: root._isMaterial ? MatusIconButton.Engage.Leap : MatusIconButton.Engage.Morph
                restShape: MaterialShape.Shape.Circle
                morphShape: root._isMaterial ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Circle
                bgColor: root._isMaterial ? (root._expanded ? Theming.primary : Theming.primaryContainer) : "transparent"
                iconColor: root._isMaterial ? (root._expanded ? Theming.primaryOn : Theming.primaryContainerOn) : (root._expanded ? Theming.primary : Theming.surfaceOn)
                iconRotation: root._expanded ? 90 : 0
                onClicked: root._toggle()

                Behavior on iconRotation {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }
            }
        }
    }
}

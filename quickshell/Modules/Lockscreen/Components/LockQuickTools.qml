pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

Item {
    id: root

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

    MatusServiceRef {
        service: MatusNightLightService
    }

    // Shadowed glass pill background (MultiEffect avoids dark fill behind translucent glass)
    Rectangle {
        id: bgRect

        readonly property real _baseAlpha: (MatusConfig.configLoaded ? MatusConfig.lockscreen.elementTransparency : 88) / 100

        anchors.fill: parent
        radius: height / 2
        color: Theming.withAlpha(Theming.surfaceContainerHigh, hoverMA.containsMouse || root._expanded ? Math.min(1.0, bgRect._baseAlpha + 0.04) : bgRect._baseAlpha)

        layer.enabled: root.visible && MatusConfig.appearance.shadowsEnabled
        layer.smooth: true
        layer.effect: MultiEffect {
            shadowEnabled: MatusConfig.appearance.shadowsEnabled
            blurMax: Theming.shellShadowBlurMax
            shadowColor: Theming.shellShadowColor
            shadowOpacity: Theming.shellShadowOpacity
        }

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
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
            anchors.left: parent.left
            anchors.leftMargin: Math.round(4 * Theming.paddingMultiplier)
            spacing: Math.round(6 * Theming.spacingMultiplier)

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
                    text: root._expanded ? "close" : "tune"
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

            // Expanded quick toggles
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

                QuickToolButton {
                    iconText: MatusNotificationService.dndEnabled ? "notifications_off" : "notifications"
                    active: MatusNotificationService.dndEnabled
                    onClicked: {
                        MatusNotificationService.toggleDnd()
                        root.focusRequested()
                    }
                }

                QuickToolButton {
                    iconText: "nightlight"
                    active: MatusNightLightService.nightLightEnabled
                    onClicked: {
                        MatusNightLightService.toggle()
                        root.focusRequested()
                    }
                }

                QuickToolButton {
                    iconText: MatusAudioService.outputMuted ? "volume_off" : "volume_up"
                    active: MatusAudioService.outputMuted
                    onClicked: {
                        MatusAudioService.toggleOutputMute()
                        root.focusRequested()
                    }
                }
            }
        }
    }

    component QuickToolButton: Rectangle {
        id: btnRoot

        property string iconText: ""
        property bool active: false

        signal clicked

        implicitWidth: root._buttonSize
        implicitHeight: root._buttonSize
        radius: width / 2
        color: btnRoot.active ? Theming.primaryContainer : btnMA.containsMouse ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover) : "transparent"

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        MatusIcon {
            anchors.centerIn: parent
            font.pixelSize: Theming.iconSize
            text: btnRoot.iconText
            fill: btnRoot.active ? 1 : 0
            color: btnRoot.active ? Theming.primaryContainerOn : Theming.surfaceOn

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        MouseArea {
            id: btnMA

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btnRoot.clicked()
        }
    }
}

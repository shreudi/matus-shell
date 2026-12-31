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

    MatusServiceRef {
        service: MatusNightLightService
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
            MatusIconButton {
                buttonSize: root._buttonSize
                iconSize: Theming.iconSizeLg
                iconName: root._expanded ? "close" : "tune"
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

                // Do not disturb toggle
                MatusIconButton {
                    buttonSize: root._buttonSize
                    iconSize: Theming.iconSize
                    iconName: MatusNotificationService.dndEnabled ? "notifications_off" : "notifications"
                    iconFill: MatusNotificationService.dndEnabled ? 1 : 0
                    active: MatusNotificationService.dndEnabled
                    flat: !root._isMaterial
                    restShape: MaterialShape.Shape.Circle
                    morphShape: root._isMaterial ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Circle
                    bgColor: root._isMaterial ? (active ? Theming.primary : Theming.primaryContainer) : null
                    iconColor: root._isMaterial ? (active ? Theming.primaryOn : Theming.primaryContainerOn) : Theming.surfaceOn
                    onClicked: {
                        MatusNotificationService.toggleDnd()
                        root.focusRequested()
                    }
                }

                // Night light toggle
                MatusIconButton {
                    buttonSize: root._buttonSize
                    iconSize: Theming.iconSize
                    iconName: "nightlight"
                    iconFill: MatusNightLightService.nightLightEnabled ? 1 : 0
                    active: MatusNightLightService.nightLightEnabled
                    flat: !root._isMaterial
                    restShape: MaterialShape.Shape.Circle
                    morphShape: root._isMaterial ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Circle
                    bgColor: root._isMaterial ? (active ? Theming.primary : Theming.primaryContainer) : null
                    iconColor: root._isMaterial ? (active ? Theming.primaryOn : Theming.primaryContainerOn) : Theming.surfaceOn
                    onClicked: {
                        MatusNightLightService.toggle()
                        root.focusRequested()
                    }
                }

                // Audio mute toggle
                MatusIconButton {
                    buttonSize: root._buttonSize
                    iconSize: Theming.iconSize
                    iconName: MatusAudioService.outputMuted ? "volume_off" : "volume_up"
                    iconFill: MatusAudioService.outputMuted ? 1 : 0
                    active: MatusAudioService.outputMuted
                    flat: !root._isMaterial
                    restShape: MaterialShape.Shape.Circle
                    morphShape: root._isMaterial ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Circle
                    bgColor: root._isMaterial ? (active ? Theming.primary : Theming.primaryContainer) : null
                    iconColor: root._isMaterial ? (active ? Theming.primaryOn : Theming.primaryContainerOn) : Theming.surfaceOn
                    onClicked: {
                        MatusAudioService.toggleOutputMute()
                        root.focusRequested()
                    }
                }
            }
        }
    }
}

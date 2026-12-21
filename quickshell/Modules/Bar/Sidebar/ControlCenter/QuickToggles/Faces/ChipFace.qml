pragma ComponentBehavior: Bound

import "../QuickToggleResize.js" as Resize
import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Chip face (3+x1) with icon badge, status text, and On/Off pill toggle.
Item {
    id: root

    required property var tileState

    property real baseCellHeight: 56
    property bool editMode: false

    readonly property bool isOn: Boolean(tileState.toggled)
    readonly property real pad: root.scaled(8)
    readonly property real toggleChipWidth: Math.round(root.scaled(62) * Math.max(1.0, Theming.fontMultiplier))

    readonly property var axesWide: ({
            "wght": 640,
            "wdth": 122,
            "ROND": 100
        })

    signal mainToggled
    signal altActivated

    function scaled(value) {
        return Resize.scaleForCell(value, root.baseCellHeight)
    }

    Rectangle {
        id: chipBadge

        x: root.pad
        width: root.height - root.pad * 2
        height: width
        anchors.verticalCenter: parent.verticalCenter
        radius: Theming.radius
        color: root.isOn ? Theming.secondaryContainer : Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        PowerSpot {
            anchors.fill: parent
            size: parent.width
            ink: root.isOn ? Theming.secondaryContainerOn : Theming.surfaceVariantOn
            editMode: root.editMode
            available: root.tileState.available !== false
            onClicked: root.mainToggled()
        }

        MatusIcon {
            anchors.centerIn: parent
            text: root.tileState.icon
            font.pixelSize: Math.round(root.scaled(22) * Theming.fontMultiplier)
            fill: root.isOn ? 1 : 0
            color: root.isOn ? Theming.secondaryContainerOn : Theming.surfaceVariantOn

            Behavior on fill {
                NumberAnimation {
                    duration: MatusMotion.durationDefaultEffects
                }
            }

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    Column {
        x: chipBadge.x + chipBadge.width + root.scaled(12)
        width: toggleChip.x - x - root.scaled(10)
        anchors.verticalCenter: parent.verticalCenter

        MatusText {
            width: parent.width
            text: root.tileState.name
            elide: Text.ElideRight
            size: Math.round(root.scaled(14) * Theming.fontMultiplier)
            axes: root.axesWide
            color: Theming.surfaceOn
        }

        MatusText {
            width: parent.width
            visible: text !== ""
            text: root.tileState.statusText || ""
            elide: Text.ElideRight
            size: Math.round(root.scaled(12) * Theming.fontMultiplier)
            weight: MatusText.Weight.DemiBold
            color: Theming.surfaceVariantOn
        }
    }

    Rectangle {
        id: toggleChip

        readonly property bool isHovered: chipMouse.containsMouse
        readonly property bool isPressed: chipMouse.pressed
        readonly property color _inactiveColor: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

        width: root.toggleChipWidth
        height: root.scaled(30)
        x: root.width - width - root.scaled(12)
        anchors.verticalCenter: parent.verticalCenter
        radius: height / 2
        color: root.isOn ? (isPressed ? Theming.mix(Theming.primaryOn, Theming.primary, Theming.opacityPress) : (isHovered ? Theming.mix(Theming.primaryOn, Theming.primary, Theming.opacityHover) : Theming.primary)) : (isPressed ? Theming.mix(Theming.surfaceOn, _inactiveColor, Theming.opacityPress) : (isHovered ? Theming.mix(Theming.surfaceOn, _inactiveColor, Theming.opacityHover) : _inactiveColor))

        scale: isPressed ? 0.95 : (isHovered ? 1.02 : 1.0)

        Behavior on scale {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        Behavior on border.color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        MouseArea {
            id: chipMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            enabled: !root.editMode && (root.tileState.available !== false)
            onClicked: root.mainToggled()
        }

        Row {
            anchors.centerIn: parent
            spacing: root.scaled(4)

            MatusIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: "check"
                font.pixelSize: Math.round(root.scaled(14) * Theming.fontMultiplier)
                color: Theming.primaryOn
                visible: root.isOn
            }

            MatusText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.isOn ? "On" : "Off"
                size: Math.round(root.scaled(11) * Theming.fontMultiplier)
                weight: MatusText.Weight.DemiBold
                color: root.isOn ? Theming.primaryOn : Theming.surfaceVariantOn

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }
    }
}

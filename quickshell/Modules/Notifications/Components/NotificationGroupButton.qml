pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Compact pill button for notification group controls.
Rectangle {
    id: root

    property string iconName: ""
    property string text: ""
    property bool rotated: false
    property color baseColor: Theming.secondaryContainer
    property color contentColor: Theming.surfaceOn
    property real buttonHeight: Math.round(28 * Theming.paddingMultiplier)
    property real iconFill: 1.0
    property bool nudgeOnHover: true
    property real hoverScale: 1.05
    property real pressScale: 0.94
    property real nudgeY: Math.round(-1.2 * Theming.paddingMultiplier)

    readonly property alias hovered: ma.containsMouse
    readonly property real _pressedRadius: Math.round(4 * Theming.radiusMultiplier)

    signal clicked

    implicitHeight: root.buttonHeight
    implicitWidth: contentRow.implicitWidth + Theming.spacingLg
    radius: ma.containsPress ? root._pressedRadius : height / 2
    color: Theming.withAlpha(root.baseColor, ma.containsMouse ? Theming.opacityDisabled : Theming.opacityPress)
    scale: root.nudgeOnHover ? (ma.containsPress ? root.pressScale : (ma.containsMouse ? root.hoverScale : 1.0)) : 1.0
    transformOrigin: Item.Center

    transform: Translate {
        y: root.nudgeOnHover ? (ma.containsPress ? Math.round(0.8 * Theming.paddingMultiplier) : (ma.containsMouse ? root.nudgeY : 0)) : 0

        Behavior on y {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }
    }

    Behavior on radius {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on implicitWidth {
        MatusAnim {
            type: MatusAnim.StandardSmall
        }
    }

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Row {
        id: contentRow

        anchors.centerIn: parent
        spacing: Theming.spacingSm

        MatusIcon {
            visible: root.iconName !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.iconName
            font.pixelSize: Theming.iconSizeSm
            color: Theming.withAlpha(root.contentColor, Theming.opacitySecondary)
            fill: root.iconFill
            rotation: root.rotated ? 180 : 0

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

        MatusText {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: Theming.withAlpha(root.contentColor, Theming.opacitySecondary)
            size: Theming.fontSizeSmaller
            weight: MatusText.Weight.Medium

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    MatusRipple {
        id: ripple

        anchors.fill: parent
        cornerRadius: root.radius
        rippleColor: root.contentColor
    }

    MouseArea {
        id: ma

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: function (mouse) {
            ripple.triggerRipple(mouse.x, mouse.y)
        }
        onClicked: root.clicked()
    }
}

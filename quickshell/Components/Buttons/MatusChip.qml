pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// Compact pill-shaped chip for filters, toggles, and status badges.
Rectangle {
    id: root

    enum Size {
        XXS,
        XS,
        S,
        M,
        L
    }

    property string iconName: ""
    property string text: ""
    property bool active: false
    property bool clickable: true
    property bool showIcon: true
    property bool showText: true
    property int textAlignment: Text.AlignLeft
    property int size: MatusChip.Size.XS
    property var customColor: null
    property var customTextColor: null
    property var customIconColor: null
    property real iconFill: root.active ? 1 : 0
    property bool nudgeOnHover: true
    property real hoverScale: 1.02
    property real pressScale: 0.97
    property real nudgeY: Math.round(-1.5 * Theming.paddingMultiplier)
    property var tone: null
    property real chipHeight: root._sizeHeight
    property real iconSize: root._sizeIconSize
    property bool soundEnabled: true
    readonly property alias hovered: ma.containsMouse
    readonly property alias pressed: ma.containsPress

    readonly property var _sizeMetrics: ({
            [MatusChip.Size.XXS]: {
                height: Math.round(24 * Theming.paddingMultiplier),
                icon: Math.round(12 * Theming.fontMultiplier),
                font: Theming.fontSizeSmallest,
                pressedRadius: Math.round(4 * Theming.radiusMultiplier),
                padding: Theming.spacingSm
            },
            [MatusChip.Size.XS]: {
                height: Math.round(28 * Theming.paddingMultiplier),
                icon: Math.round(14 * Theming.fontMultiplier),
                font: Theming.fontSizeSmallest,
                pressedRadius: Math.round(4 * Theming.radiusMultiplier),
                padding: Math.round(10 * Theming.spacingMultiplier)
            },
            [MatusChip.Size.S]: {
                height: Math.round(32 * Theming.paddingMultiplier),
                icon: Theming.iconSizeSm,
                font: Theming.fontSizeSmallie,
                pressedRadius: Math.round(6 * Theming.radiusMultiplier),
                padding: Theming.spacingMd
            },
            [MatusChip.Size.M]: {
                height: Math.round(36 * Theming.paddingMultiplier),
                icon: Theming.iconSizeSm,
                font: Theming.fontSizeSmall,
                pressedRadius: Math.round(6 * Theming.radiusMultiplier),
                padding: Theming.spacingLg
            },
            [MatusChip.Size.L]: {
                height: Math.round(40 * Theming.paddingMultiplier),
                icon: Theming.iconSize,
                font: Theming.fontSizeNormal,
                pressedRadius: Math.round(8 * Theming.radiusMultiplier),
                padding: Theming.spacingLg
            }
        })
    readonly property var _currentMetrics: _sizeMetrics[root.size] ?? _sizeMetrics[MatusChip.Size.XS]
    readonly property real _sizeHeight: _currentMetrics.height
    readonly property real _sizeIconSize: _currentMetrics.icon
    readonly property real _sizeFontSize: _currentMetrics.font
    readonly property real _pressedRadius: _currentMetrics.pressedRadius
    readonly property real _contentPadding: _currentMetrics.padding
    readonly property real _contentWidth: contentRow.implicitWidth + (root._contentPadding * 2)
    readonly property real _stateOpacity: (root.clickable && root.enabled) ? (ma.containsPress ? Theming.opacityPress : ma.containsMouse ? Theming.opacityHover : 0) : 0
    readonly property real _targetRadius: (root.clickable && root.enabled && ma.containsPress) ? root._pressedRadius : (root.height / 2)
    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property color _effTextColor: {
        if (root.customTextColor !== null)
            return root.customTextColor
        if (root.active)
            return root.effTone ? root.effTone.accOn : Theming.primaryOn
        return root.effTone ? root.effTone.on : Theming.surfaceOn
    }
    readonly property color _effIconColor: {
        if (root.customIconColor !== null)
            return root.customIconColor
        if (root.customTextColor !== null)
            return root.customTextColor
        if (root.active)
            return root.effTone ? root.effTone.accOn : Theming.primaryOn
        return root.effTone ? root.effTone.acc : Theming.primary
    }
    property bool _ready: false

    signal clicked
    signal rightClicked

    implicitHeight: root.chipHeight
    implicitWidth: root._contentWidth
    radius: root._targetRadius
    color: {
        if (root.customColor !== null)
            return root.customColor
        if (root.active)
            return root.effTone ? root.effTone.acc : Theming.primary
        if (root.effTone)
            return Theming.withAlpha(root.effTone.pill, Theming.opacityNearFull)
        return Theming.withAlpha(Theming.surfaceContainerHighest, Theming.opacityNearFull)
    }
    opacity: root.enabled ? 1 : Theming.opacityDisabled
    scale: (root.clickable && root.nudgeOnHover && root.enabled) ? (ma.containsPress ? root.pressScale : (ma.containsMouse ? root.hoverScale : 1.0)) : 1.0
    transformOrigin: Item.Center

    Component.onCompleted: Qt.callLater(() => root._ready = true)

    transform: Translate {
        y: (root.clickable && root.nudgeOnHover && root.enabled) ? (ma.containsPress ? Math.round(1 * Theming.paddingMultiplier) : (ma.containsMouse ? root.nudgeY : 0)) : 0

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

    Behavior on implicitWidth {
        enabled: root._ready

        MatusAnim {
            type: MatusAnim.StandardSmall
        }
    }

    // Hover/press state scrim
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theming.withAlpha(root._effTextColor, root._stateOpacity)

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    MatusRipple {
        id: ripple

        anchors.fill: parent
        cornerRadius: root.radius
        rippleColor: root._effTextColor
    }

    RowLayout {
        id: contentRow

        anchors.fill: parent
        anchors.leftMargin: root._contentPadding
        anchors.rightMargin: root._contentPadding
        spacing: Math.round(5 * Theming.spacingMultiplier)
        z: 1

        Item {
            id: leftSpacer

            Layout.fillWidth: true
            visible: root.textAlignment === Text.AlignHCenter || root.textAlignment === Text.AlignRight || (!root.showText || root.text === "")
        }

        Item {
            id: iconContainer

            visible: root.showIcon && root.iconName !== ""
            implicitWidth: root.iconSize
            Layout.fillHeight: true

            MatusIcon {
                id: iconText

                anchors.centerIn: parent
                text: root.iconName
                fill: root.iconFill
                color: root._effIconColor
                font.pixelSize: root.iconSize

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                Behavior on fill {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }
            }
        }

        MatusText {
            id: labelText

            visible: root.showText && root.text !== ""
            text: root.text
            color: root._effTextColor
            size: root._sizeFontSize
            weight: MatusText.Weight.Medium
            verticalAlignment: Text.AlignVCenter
            Layout.fillHeight: true
            elide: Text.ElideRight

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        Item {
            id: rightSpacer

            Layout.fillWidth: true
            visible: root.textAlignment === Text.AlignHCenter || root.textAlignment === Text.AlignLeft || (!root.showText || root.text === "")
        }
    }

    MouseArea {
        id: ma

        anchors.fill: parent
        enabled: root.enabled && root.clickable
        hoverEnabled: root.clickable
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: (root.clickable && root.enabled) ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: function (mouse) {
            if (mouse.button === Qt.LeftButton)
                ripple.triggerRipple(mouse.x, mouse.y)
        }
        onClicked: function (mouse) {
            if (root.soundEnabled)
                MatusSoundService.playUi("ui-click")
            if (mouse.button === Qt.RightButton) {
                root.rightClicked()
            } else {
                root.clicked()
            }
        }
    }
}

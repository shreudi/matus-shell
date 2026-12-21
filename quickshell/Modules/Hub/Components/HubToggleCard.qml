pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Reusable Material 3 feature toggle card with morphing shape icon and switch
Rectangle {
    id: root

    property var tone: null
    property string title: ""
    property string subtitle: ""
    property string iconName: "widgets"
    property int restShape: MaterialShape.Shape.Cookie9Sided
    property int morphShape: MaterialShape.Shape.SoftBurst
    property bool checked: false
    property bool interactive: true
    property bool soundEnabled: true
    property bool nudgeOnHover: true
    property real hoverScale: 1.02
    property real pressScale: 0.97
    property real nudgeY: Math.round(-1.5 * Theming.paddingMultiplier)
    readonly property alias hovered: ma.containsMouse
    default property alias content: customSlot.data

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    readonly property color rowColor: effTone.row
    readonly property color accColor: effTone.acc
    readonly property color accOnColor: effTone.accOn
    readonly property color textColor: effTone.on
    readonly property color textVariantColor: effTone.onVariant ?? effTone.on
    readonly property real _normalRadius: Math.round(26 * Theming.radiusMultiplier)
    readonly property real _pressedRadius: Math.round(18 * Theming.radiusMultiplier)
    readonly property real _stateOpacity: !root.interactive ? 0 : ma.containsPress ? Theming.opacityPress : ma.containsMouse ? Theming.opacityHover : 0

    signal toggled(bool nextChecked)

    implicitHeight: col.implicitHeight + Math.round(32 * Theming.paddingMultiplier)
    radius: ma.containsPress ? root._pressedRadius : root._normalRadius
    color: root.checked ? Theming.withAlpha(root.accColor, 0.14) : root.rowColor
    scale: (root.nudgeOnHover && root.interactive) ? (ma.containsPress ? root.pressScale : (ma.containsMouse ? root.hoverScale : 1.0)) : 1.0
    transformOrigin: Item.Center
    z: root.interactive && ma.containsMouse ? 1 : 0

    transform: Translate {
        y: (root.nudgeOnHover && root.interactive) ? (ma.containsPress ? Math.round(1 * Theming.paddingMultiplier) : (ma.containsMouse ? root.nudgeY : 0)) : 0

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

    // Hover/press state scrim over the card color
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: {
            var baseColor = root.checked ? root.effTone.accOn : root.effTone.acc
            return Theming.withAlpha(baseColor, root._stateOpacity)
        }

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
        rippleColor: root.checked ? root.effTone.accOn : root.effTone.acc
    }

    ColumnLayout {
        id: col

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Math.round(16 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        // Top Header: Morphing Shape Icon + Toggle Switch
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(10 * Theming.spacingMultiplier)

            // Morphing Shape Icon
            MaterialShapeIcon {
                iconName: root.iconName
                iconSize: Math.round(18 * Theming.paddingMultiplier)
                padding: Math.round(10 * Theming.paddingMultiplier)
                active: root.checked
                leapOnActive: true
                restShape: root.restShape
                morphShape: root.morphShape
                activeContainerColor: root.accColor
                activeIconColor: root.accOnColor
                inactiveContainerColor: root.effTone.pill
                inactiveIconColor: root.textVariantColor
            }

            Item {
                Layout.fillWidth: true
            }

            // Toggle Switch
            MatusToggleSwitch {
                checked: root.checked
                tone: root.effTone
            }
        }

        // Title & Description
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Math.round(2 * Theming.spacingMultiplier)

            MatusText {
                text: root.title
                size: Theming.fontSizeNormal
                weight: MatusText.Weight.DemiBold
                color: root.textColor
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            MatusText {
                visible: root.subtitle !== ""
                text: root.subtitle
                size: Theming.fontSizeSmallie
                weight: MatusText.Weight.Regular
                color: root.textVariantColor
                opacity: 0.82
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
        }

        // Optional Custom Slot
        ColumnLayout {
            id: customSlot

            visible: children.length > 0
            Layout.fillWidth: true
            Layout.topMargin: Math.round(2 * Theming.spacingMultiplier)
            spacing: Math.round(6 * Theming.spacingMultiplier)
        }
    }

    MouseArea {
        id: ma

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        enabled: root.interactive
        onPressed: function (mouse) {
            ripple.triggerRipple(mouse.x, mouse.y)
        }
        onClicked: {
            if (root.soundEnabled)
                MatusSoundService.playUi(root.checked ? "ui-toggle-off" : "ui-toggle-on")
            root.toggled(!root.checked)
        }
    }
}

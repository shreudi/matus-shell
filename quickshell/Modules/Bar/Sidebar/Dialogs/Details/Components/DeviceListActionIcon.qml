pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Trailing device-row action icon; safe inside DeviceListRow (row MouseArea sits at z: -1).
Item {
    id: root

    property string text: ""
    // Rows on primaryContainer pass primaryContainerOn; others keep muted default.
    property color restColor: Theming.surfaceVariantOn
    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property bool _hubStyled: root.effTone !== null
    readonly property int _hubSize: Math.round(36 * Theming.paddingMultiplier)

    signal clicked

    implicitWidth: root._hubStyled ? root._hubSize : iconItem.implicitWidth
    implicitHeight: root._hubStyled ? root._hubSize : iconItem.implicitHeight
    Layout.alignment: Qt.AlignVCenter
    scale: root._hubStyled ? (actionArea.containsPress ? 0.90 : (actionArea.containsMouse ? 1.08 : 1.0)) : 1.0
    transformOrigin: Item.Center

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // Expressive morphing tonal backdrop in Hub mode
    MaterialShape {
        anchors.fill: parent
        visible: root._hubStyled
        shape: (actionArea.containsMouse || actionArea.containsPress) ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Clover4Leaf
        color: actionArea.containsMouse ? Theming.error : Theming.errorContainer

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Press ripple in Hub mode
    MatusRipple {
        id: actionRipple

        anchors.fill: parent
        visible: root._hubStyled
        cornerRadius: height / 2
        clip: true
        rippleColor: Theming.errorOn
        enabled: root._hubStyled
    }

    MatusIcon {
        id: iconItem

        anchors.centerIn: parent
        text: root.text
        fill: (root._hubStyled && actionArea.containsMouse) ? 1.0 : 0.0
        color: root._hubStyled ? (actionArea.containsMouse ? Theming.errorOn : Theming.errorContainerOn) : (actionArea.containsMouse ? Theming.error : root.restColor)
        font.pixelSize: root._hubStyled ? Math.round(18 * Theming.fontMultiplier) : Theming.iconSizeSm

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    MouseArea {
        id: actionArea

        anchors.fill: parent
        anchors.margins: root._hubStyled ? 0 : -Theming.spacingSm
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: function (mouse) {
            if (root._hubStyled)
                actionRipple.triggerRipple(mouse.x, mouse.y)
        }
        onClicked: function (mouse) {
            mouse.accepted = true
            root.clicked()
        }
    }
}

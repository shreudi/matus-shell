pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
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

    signal clicked

    implicitWidth: root._hubStyled ? Math.round(34 * Theming.paddingMultiplier) : iconItem.implicitWidth
    implicitHeight: root._hubStyled ? Math.round(34 * Theming.paddingMultiplier) : iconItem.implicitHeight
    Layout.alignment: Qt.AlignVCenter

    // Circular tonal pill backdrop in Hub mode
    Rectangle {
        anchors.fill: parent
        visible: root._hubStyled
        radius: height / 2
        color: actionArea.containsMouse ? Theming.withAlpha(Theming.error, 0.16) : (root.effTone ? root.effTone.well : "transparent")

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    MatusIcon {
        id: iconItem

        anchors.centerIn: parent
        text: root.text
        color: actionArea.containsMouse ? Theming.error : root.restColor
        font.pixelSize: root._hubStyled ? Math.round(17 * Theming.fontMultiplier) : Theming.iconSizeSm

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
        onClicked: function (mouse) {
            mouse.accepted = true
            root.clicked()
        }
    }
}

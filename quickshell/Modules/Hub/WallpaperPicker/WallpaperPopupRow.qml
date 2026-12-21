pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Hub

// Selectable ripple row shared across wallpaper picker popup menus.
Item {
    id: root

    property string iconName: ""
    property real iconFill: 0.0
    property string text: ""
    property int elideMode: Text.ElideRight
    property bool active: false
    property int rowHeight: Math.round(36 * Theming.paddingMultiplier)
    property var tone: null
    readonly property var effTone: tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    signal clicked

    Layout.fillWidth: true
    implicitWidth: rowContent.implicitWidth + (Theming.spacingSm * 2)
    implicitHeight: root.rowHeight
    opacity: root.enabled ? 1.0 : Theming.opacityDisabled

    Rectangle {
        anchors.fill: parent
        radius: Theming.radius
        color: root.active ? Theming.withAlpha(root.effTone.acc, Theming.opacityPress) : (rowMa.containsMouse ? Theming.withAlpha(root.effTone.on, Theming.opacityHover) : "transparent")

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        MatusRipple {
            id: rowRipple

            anchors.fill: parent
            cornerRadius: parent.radius
            rippleColor: root.active ? root.effTone.acc : root.effTone.on
        }

        RowLayout {
            id: rowContent

            anchors.fill: parent
            anchors.leftMargin: Theming.spacingSm
            anchors.rightMargin: Theming.spacingSm
            spacing: Theming.spacingSm

            MatusIcon {
                text: root.iconName
                fill: root.iconFill
                font.pixelSize: Theming.iconSize
                color: root.active ? root.effTone.acc : root.effTone.onVariant
            }

            MatusText {
                Layout.fillWidth: true
                text: root.text
                size: Theming.fontSizeSmall
                weight: root.active ? MatusText.Weight.DemiBold : MatusText.Weight.Regular
                color: root.active ? root.effTone.acc : root.effTone.on
                elide: root.elideMode
            }

            MatusIcon {
                text: "check"
                font.pixelSize: Theming.iconSize
                color: root.effTone.acc
                visible: root.active
            }
        }

        MouseArea {
            id: rowMa

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPressed: function (mouse) {
                rowRipple.triggerRipple(mouse.x, mouse.y)
            }
            onClicked: {
                MatusSoundService.playUi("ui-click")
                root.clicked()
            }
        }
    }
}

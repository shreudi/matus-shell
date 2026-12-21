pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Rows
import qs.Modules.Hub
import qs.Modules.Hub.Components

MatusConnectedRect {
    id: root

    property var tone: null
    property string position: "top"

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    signal positionSelected(string position)

    Layout.fillWidth: true
    implicitHeight: contentLayout.implicitHeight + Theming.spacingLg
    color: root.effTone.row

    ColumnLayout {
        id: contentLayout

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "vertical_align_center"
            title: "Bar position"
            subtitle: "Choose bar position on the screen"
            tone: root.effTone
        }

        HubOptionGrid {
            Layout.fillWidth: true
            tone: root.effTone
            columns: 4
            tileHeight: Math.round(76 * Theming.paddingMultiplier)
            currentValue: root.position
            model: [
                {
                    "label": "Top",
                    "value": "top",
                    "icon": "north"
                },
                {
                    "label": "Left",
                    "value": "left",
                    "icon": "west"
                },
                {
                    "label": "Bottom",
                    "value": "bottom",
                    "icon": "south"
                },
                {
                    "label": "Right",
                    "value": "right",
                    "icon": "east"
                }
            ]
            onSelected: function (value) {
                root.positionSelected(value)
            }
        }
    }
}

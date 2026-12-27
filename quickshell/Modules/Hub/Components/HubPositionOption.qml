pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Modules.Hub.Components

// Four-way screen edge position picker built on HubIllustratorCard and HubOptionGrid.
HubIllustratorCard {
    id: root

    property string currentValue: "top"

    signal selected(string value)

    icon: "vertical_align_center"
    title: "Position"
    Layout.fillWidth: true
    color: root.effTone.row

    HubOptionGrid {
        Layout.fillWidth: true
        tone: root.effTone
        columns: 4
        tileHeight: Math.round(76 * Theming.paddingMultiplier)
        currentValue: root.currentValue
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
            root.selected(value)
        }
    }
}

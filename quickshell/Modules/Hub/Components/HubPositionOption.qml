pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Modules.Hub.Components

// Four-way screen edge position picker built on HubIllustratorCard and HubOptionGrid.
HubIllustratorCard {
    id: root

    property string currentValue: "top"
    property var allowedValues: null
    property var model: [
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

    readonly property var _options: root.allowedValues ? root.model.filter(o => root.allowedValues.indexOf(o.value) !== -1) : root.model

    signal selected(string value)

    icon: "vertical_align_center"
    title: "Position"
    Layout.fillWidth: true

    HubOptionGrid {
        Layout.fillWidth: true
        tone: root.effTone
        columns: Math.max(1, root._options.length)
        tileHeight: Math.round(76 * Theming.paddingMultiplier)
        currentValue: root.currentValue
        model: root._options
        onSelected: function (value) {
            root.selected(value)
        }
    }
}

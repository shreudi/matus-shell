pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// User card settings — shared preset for every size variant.
HubPageBase {
    id: root

    readonly property var _styleModel: [
        {
            "text": "Wallpaper",
            "value": "wallpaper"
        },
        {
            "text": "Material",
            "value": "material"
        },
        {
            "text": "Blur",
            "value": "blur"
        }
    ]

    function _styleIndex() {
        var s = MatusConfig.backgroundWidgets.usercard.style || "material"
        for (let i = 0; i < _styleModel.length; i++) {
            if (_styleModel[i].value === s)
                return i
        }
        return 1
    }

    title: "User Card Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "User Card"
    }

    MatusConnectedRow {
        interactive: false
        iconName: "category"
        title: "Preset"
        subtitle: "Wallpaper, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._styleModel
                currentIndex: root._styleIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.usercard.style = root._styleModel[index].value
                    MatusLogger.log("Set", "Usercard preset: " + root._styleModel[index].value)
                }
            }
        ]
    }
}

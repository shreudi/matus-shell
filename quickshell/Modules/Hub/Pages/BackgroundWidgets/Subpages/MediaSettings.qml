pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// Media player settings — shared preset/background for every size variant.
HubPageBase {
    id: root

    readonly property var _backgroundModel: [
        {
            "text": "Album Art",
            "icon": "image",
            "value": "art"
        },
        {
            "text": "Wallpaper",
            "icon": "wallpaper",
            "value": "wallpaper"
        }
    ]

    readonly property var _styleModel: [
        {
            "text": "Glass",
            "value": "glass"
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

    readonly property bool _isGlass: (MatusConfig.backgroundWidgets.media.style || "material") === "glass"

    function _styleIndex() {
        var s = MatusConfig.backgroundWidgets.media.style || "material"
        for (let i = 0; i < _styleModel.length; i++) {
            if (_styleModel[i].value === s)
                return i
        }
        return 1
    }

    function _backgroundIndex() {
        var mode = MatusConfig.backgroundWidgets.media.backgroundMode || "art"
        for (let i = 0; i < _backgroundModel.length; i++) {
            if (_backgroundModel[i].value === mode)
                return i
        }
        return 0
    }

    title: "Media Player Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Media Player"
    }

    MatusConnectedRow {
        interactive: false
        iconName: "category"
        title: "Preset"
        subtitle: "Glass, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._styleModel
                currentIndex: root._styleIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.media.style = root._styleModel[index].value
                    MatusLogger.log("Set", "Media preset: " + root._styleModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: root._isGlass
        interactive: false
        iconName: "wallpaper"
        title: "Background"
        subtitle: "Blur album art thumbnail or desktop wallpaper"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._backgroundModel
                currentIndex: root._backgroundIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.media.backgroundMode = root._backgroundModel[index].value
                    MatusLogger.log("Set", "Media background: " + root._backgroundModel[index].value)
                }
            }
        ]
    }
}

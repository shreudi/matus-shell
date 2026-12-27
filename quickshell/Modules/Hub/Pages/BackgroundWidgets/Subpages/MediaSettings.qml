pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.BackgroundWidgets.Components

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

    readonly property bool _isWallpaper: MatusWidgetRegistry.normalizeWidgetStyle(MatusConfig.backgroundWidgets.media.style) === "wallpaper"
    readonly property string _currentShape: MatusConfig.backgroundWidgets.media.shape.shape || "Cookie9Sided"
    readonly property var _shapeModel: MatusWidgetRegistry.imageShapes.filter(s => s.value !== "Rounded")

    function _shapeModelFor(shape) {
        var s = shape || "Cookie9Sided"
        for (var i = 0; i < root._shapeModel.length; i++) {
            if (root._shapeModel[i].value === s)
                return root._shapeModel
        }
        return root._shapeModel.concat([
            {
                "value": s,
                "text": s + " (legacy)"
            }
        ])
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

    WidgetStyleRow {
        configNode: MatusConfig.backgroundWidgets.media
        logLabel: "Media preset"
    }

    MatusConnectedRow {
        visible: root._isWallpaper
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

    HubSectionHeader {
        text: "Shape Widget"
    }

    // Shape picker grid (matches ImagesSettings)
    HubShapePicker {
        first: true
        last: true
        shapes: root._shapeModelFor(root._currentShape)
        currentValue: root._currentShape
        onSelected: function (value) {
            MatusConfig.backgroundWidgets.media.shape.shape = value
            MatusLogger.log("Set", "Media shape: " + value)
        }
    }
}

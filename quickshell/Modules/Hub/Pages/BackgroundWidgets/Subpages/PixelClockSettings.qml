pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    readonly property var _orientationModel: [
        {
            "text": "Vertical",
            "value": "vertical"
        },
        {
            "text": "Horizontal",
            "value": "horizontal"
        }
    ]

    readonly property var _pixelFontModel: [
        {
            "text": "Google Sans Flex",
            "value": "gsans"
        },
        {
            "text": "Titan One",
            "value": "titan"
        }
    ]

    function _orientationIndex() {
        var s = MatusConfig.backgroundWidgets.clock.pixel.orientation
        for (let i = 0; i < _orientationModel.length; i++) {
            if (_orientationModel[i].value === s)
                return i
        }
        return 0
    }

    function _pixelFontIndex() {
        var s = MatusConfig.backgroundWidgets.clock.pixel.font
        for (let i = 0; i < _pixelFontModel.length; i++) {
            if (_pixelFontModel[i].value === s)
                return i
        }
        return 0
    }

    title: "Pixel Clock Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Pixel Clock"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.clock.pixel.enabled"
        iconName: "pin"
        title: "Pixel clock"
        subtitle: "Google Pixel-style large digit typography"
        active: MatusConfig.backgroundWidgets.clock.pixel.enabled
        checked: MatusConfig.backgroundWidgets.clock.pixel.enabled
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.pixel.enabled
        interactive: false
        iconName: "swap_vert"
        title: "Digit layout"
        subtitle: "Stacked 2x2 grid or single horizontal row"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._orientationModel
                currentIndex: root._orientationIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.pixel.orientation = root._orientationModel[index].value
                    MatusLogger.log("Set", "Pixel clock orientation: " + root._orientationModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.pixel.enabled
        interactive: false
        iconName: "text_fields"
        title: "Typography"
        subtitle: "Display typeface for digit rendering"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._pixelFontModel
                currentIndex: root._pixelFontIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.pixel.font = root._pixelFontModel[index].value
                    MatusLogger.log("Set", "Pixel clock font: " + root._pixelFontModel[index].value)
                }
            }
        ]
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.pixel.enabled
        iconName: "palette"
        title: "Soft color"
        subtitle: "Tonal role for dimmed digits and secondary elements"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.pixel.softColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.pixel.softColor = value
            MatusLogger.log("Set", "Pixel clock soft color: " + value)
        }
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.pixel.enabled
        iconName: "palette"
        title: "Bold color"
        subtitle: "Tonal role for active digits and high-emphasis elements"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.pixel.boldColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.pixel.boldColor = value
            MatusLogger.log("Set", "Pixel clock bold color: " + value)
        }
    }
}

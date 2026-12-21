pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    readonly property var _alignModel: [
        {
            "text": "Left",
            "value": "left"
        },
        {
            "text": "Center",
            "value": "center"
        },
        {
            "text": "Right",
            "value": "right"
        }
    ]

    readonly property var _stackedWeightModel: [
        {
            "text": "Light",
            "value": "light"
        },
        {
            "text": "Regular",
            "value": "regular"
        },
        {
            "text": "Medium",
            "value": "medium"
        },
        {
            "text": "Bold",
            "value": "bold"
        }
    ]

    function _keyIndex(model, key) {
        for (let i = 0; i < model.length; i++) {
            if (model[i].value === key)
                return i
        }
        return 0
    }

    title: "Stacked Clock Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Stacked Clock"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.clock.stacked.enabled"
        iconName: "schedule"
        title: "Stacked clock"
        subtitle: "Stacked day and time text layout"
        active: MatusConfig.backgroundWidgets.clock.stacked.enabled
        checked: MatusConfig.backgroundWidgets.clock.stacked.enabled
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.clock.stacked.enabled
        configKey: "backgroundWidgets.clock.stacked.showDate"
        iconName: "calendar_today"
        title: "Date stack"
        subtitle: "Weekday and ordinal day above the time"
        active: MatusConfig.backgroundWidgets.clock.stacked.showDate
        checked: MatusConfig.backgroundWidgets.clock.stacked.showDate
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.stacked.enabled
        interactive: false
        iconName: "format_align_left"
        title: "Alignment"
        subtitle: "Text alignment of the stacked elements"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._alignModel
                currentIndex: root._keyIndex(root._alignModel, MatusConfig.backgroundWidgets.clock.stacked.alignment)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.stacked.alignment = root._alignModel[index].value
                    MatusLogger.log("Set", "Stacked clock align: " + root._alignModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.stacked.enabled
        interactive: false
        iconName: "format_bold"
        title: "Time font weight"
        subtitle: "Weight applied to the time digits"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._stackedWeightModel
                currentIndex: root._keyIndex(root._stackedWeightModel, MatusConfig.backgroundWidgets.clock.stacked.fontWeight)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.stacked.fontWeight = root._stackedWeightModel[index].value
                    MatusLogger.log("Set", "Stacked clock font weight: " + root._stackedWeightModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.stacked.enabled
        interactive: false
        iconName: "format_bold"
        title: "Label font weight"
        subtitle: "Weight applied to date and secondary text"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._stackedWeightModel
                currentIndex: root._keyIndex(root._stackedWeightModel, MatusConfig.backgroundWidgets.clock.stacked.labelFontWeight)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.stacked.labelFontWeight = root._stackedWeightModel[index].value
                    MatusLogger.log("Set", "Stacked clock label weight: " + root._stackedWeightModel[index].value)
                }
            }
        ]
    }

    MatusSliderRow {
        id: timeSizeSlider

        visible: MatusConfig.backgroundWidgets.clock.stacked.enabled
        title: "Time size"
        subtitle: "Pixel size of the time and day number"
        iconName: "format_size"
        configKey: "backgroundWidgets.clock.stacked.fontSize"
        value: MatusConfig.backgroundWidgets.clock.stacked.fontSize
        minValue: 40
        maxValue: 200
        unit: " px"
        defaultValue: 84
    }

    MatusSliderRow {
        id: labelSizeSlider

        visible: MatusConfig.backgroundWidgets.clock.stacked.enabled
        title: "Label size"
        subtitle: "Pixel size of the weekday and meridian text"
        iconName: "format_size"
        configKey: "backgroundWidgets.clock.stacked.labelFontSize"
        value: MatusConfig.backgroundWidgets.clock.stacked.labelFontSize
        minValue: 20
        maxValue: 100
        unit: " px"
        defaultValue: 42
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.stacked.enabled
        iconName: "palette"
        title: "Time color"
        subtitle: "Matugen role for digits"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.stacked.timeColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.stacked.timeColor = value
            MatusLogger.log("Set", "Stacked clock time color: " + value)
        }
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.stacked.enabled
        iconName: "palette"
        title: "Label color"
        subtitle: "Matugen role for date and day labels"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.stacked.labelColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.stacked.labelColor = value
            MatusLogger.log("Set", "Stacked clock label color: " + value)
        }
    }
}

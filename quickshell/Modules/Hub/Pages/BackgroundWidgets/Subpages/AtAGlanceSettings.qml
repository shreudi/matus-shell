pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// At a Glance settings — enable toggle, line and color rows.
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

    function _keyIndex(model, key) {
        for (let i = 0; i < model.length; i++) {
            if (model[i].value === key)
                return i
        }
        return 0
    }

    title: "At a Glance Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Content"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.atAGlance.enabled"
        iconName: "widgets"
        title: "At a glance"
        subtitle: "Greeting, date and rotating quote on the desktop"
        active: MatusConfig.backgroundWidgets.atAGlance.enabled
        checked: MatusConfig.backgroundWidgets.atAGlance.enabled
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        configKey: "backgroundWidgets.atAGlance.showGreeting"
        iconName: "waving_hand"
        title: "Greeting line"
        subtitle: "Time-of-day greeting above the date"
        active: MatusConfig.backgroundWidgets.atAGlance.showGreeting
        checked: MatusConfig.backgroundWidgets.atAGlance.showGreeting
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        configKey: "backgroundWidgets.atAGlance.showDate"
        iconName: "calendar_today"
        title: "Date line"
        subtitle: "Full weekday and month-day date"
        active: MatusConfig.backgroundWidgets.atAGlance.showDate
        checked: MatusConfig.backgroundWidgets.atAGlance.showDate
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        configKey: "backgroundWidgets.atAGlance.showQuote"
        iconName: "format_quote"
        title: "Rotating content"
        subtitle: "Bluetooth battery or a time-of-day quote, shown when weather isn't"
        active: MatusConfig.backgroundWidgets.atAGlance.showQuote
        checked: MatusConfig.backgroundWidgets.atAGlance.showQuote
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        configKey: "backgroundWidgets.atAGlance.showWeather"
        iconName: "partly_cloudy_day"
        title: "Weather line"
        subtitle: "Temperature and conditions, Pixel-style ambient line"
        active: MatusConfig.backgroundWidgets.atAGlance.showWeather
        checked: MatusConfig.backgroundWidgets.atAGlance.showWeather
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        configKey: "backgroundWidgets.atAGlance.showMedia"
        iconName: "music_note"
        title: "Now Playing"
        subtitle: "Swap to song title and artist while media plays"
        active: MatusConfig.backgroundWidgets.atAGlance.showMedia
        checked: MatusConfig.backgroundWidgets.atAGlance.showMedia
    }

    HubSectionHeader {
        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        text: "Layout"
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        interactive: false
        iconName: "format_align_left"
        title: "Alignment"
        subtitle: "Horizontal alignment of the text stack"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._alignModel
                currentIndex: root._keyIndex(root._alignModel, MatusConfig.backgroundWidgets.atAGlance.alignment)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.atAGlance.alignment = root._alignModel[index].value
                    MatusLogger.log("Set", "At a glance alignment: " + root._alignModel[index].value)
                }
            }
        ]
    }

    MatusSliderRow {
        id: atAGlanceSizeSlider

        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        title: "Base size"
        subtitle: "Pixel size of the date line; greeting and content scale off it"
        iconName: "format_size"
        configKey: "backgroundWidgets.atAGlance.fontSize"
        value: MatusConfig.backgroundWidgets.atAGlance.fontSize
        minValue: 12
        maxValue: 60
        unit: " px"
        defaultValue: 24
    }

    MatusSliderRow {
        id: atAGlanceMaxWidthSlider

        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        title: "Max line width"
        subtitle: "Fixed width of the text stack; longer lines elide cleanly"
        iconName: "width"
        configKey: "backgroundWidgets.atAGlance.maxWidth"
        value: MatusConfig.backgroundWidgets.atAGlance.maxWidth
        minValue: 200
        maxValue: 900
        unit: " px"
        defaultValue: 440
    }

    HubSectionHeader {
        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        text: "Colors"
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        iconName: "palette"
        title: "Greeting color"
        subtitle: "Matugen role for the greeting line"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.atAGlance.greetingColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.atAGlance.greetingColor = value
            MatusLogger.log("Set", "At a glance greeting color: " + value)
        }
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        iconName: "palette"
        title: "Date color"
        subtitle: "Matugen role for the date line"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.atAGlance.dateColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.atAGlance.dateColor = value
            MatusLogger.log("Set", "At a glance date color: " + value)
        }
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.atAGlance.enabled
        iconName: "palette"
        title: "Content color"
        subtitle: "Matugen role for the quote and battery line"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.atAGlance.contentColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.atAGlance.contentColor = value
            MatusLogger.log("Set", "At a glance content color: " + value)
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// Custom free-text settings — enable toggle, content row, size and alignment.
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

    readonly property var _fontTypeModel: [
        {
            "text": "Regular",
            "value": "regular"
        },
        {
            "text": "Bold",
            "value": "bold"
        },
        {
            "text": "Thin",
            "value": "thin"
        },
        {
            "text": "Slanted",
            "value": "slanted"
        },
        {
            "text": "Smooth",
            "value": "smooth"
        }
    ]

    // One input row per line; content is stored "\n"-joined
    readonly property var _contentLines: {
        const c = MatusConfig.backgroundWidgets.customText.content
        return c.length > 0 ? c.split("\n") : [""]
    }

    function _keyIndex(model, key) {
        for (let i = 0; i < model.length; i++) {
            if (model[i].value === key)
                return i
        }
        return 0
    }

    function _commitLines(lines) {
        MatusConfig.commitPathValue("backgroundWidgets.customText.content", lines.join("\n"))
        MatusLogger.log("Set", "Custom text content updated")
    }

    title: "Custom Text Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Custom Text"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.customText.enabled"
        iconName: "text_fields"
        title: "Custom text"
        subtitle: "Free text on the desktop, edited here"
        active: MatusConfig.backgroundWidgets.customText.enabled
        checked: MatusConfig.backgroundWidgets.customText.enabled
    }

    // One input row per content line
    Repeater {
        model: root._contentLines.length

        MatusTextInputRow {
            id: lineRow

            required property int index

            visible: MatusConfig.backgroundWidgets.customText.enabled
            title: lineRow.index === 0 ? "Content" : "Line " + (lineRow.index + 1)
            iconName: "edit"
            active: (root._contentLines[lineRow.index] ?? "") !== ""
            inputText: root._contentLines[lineRow.index] ?? ""
            placeholderText: "Your text"
            showReset: false

            onTextSubmitted: function (text) {
                const lines = root._contentLines.slice()
                lines[lineRow.index] = text
                root._commitLines(lines)
            }

            rightChildren: [
                MatusIconButton {
                    visible: root._contentLines.length > 1
                    iconName: "close"

                    onClicked: {
                        const lines = root._contentLines.slice()
                        lines.splice(lineRow.index, 1)
                        root._commitLines(lines)
                    }
                }
            ]
        }
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.customText.enabled
        interactive: false
        iconName: "playlist_add"
        title: "Lines"
        subtitle: "Each line renders as its own row on the desktop"
        active: true

        rightChildren: [
            MatusButton {
                size: MatusButton.Size.S
                text: "Add line"
                iconName: "add"
                onClicked: root._commitLines(root._contentLines.concat([""]))
            }
        ]
    }

    MatusStepperRow {
        visible: MatusConfig.backgroundWidgets.customText.enabled
        title: "Font size"
        subtitle: "Pixel size of the free text"
        iconName: "format_size"
        configKey: "backgroundWidgets.customText.fontSize"
        defaultValue: 32
        suffix: "px"
        value: MatusConfig.backgroundWidgets.customText.fontSize
        from: 12
        to: 160
        stepSize: 2
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.customText.enabled
        interactive: false
        iconName: "font_download"
        title: "Font style"
        subtitle: "Regular, bold, thin, slanted, or smooth typography"
        active: true

        rightChildren: [
            MatusSplitButton {
                model: root._fontTypeModel
                currentIndex: root._keyIndex(root._fontTypeModel, MatusConfig.backgroundWidgets.customText.fontStyle || "regular")
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.customText.fontStyle = root._fontTypeModel[index].value
                    MatusLogger.log("Set", "Custom text font style: " + root._fontTypeModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.customText.enabled
        interactive: false
        iconName: "format_align_left"
        title: "Alignment"
        subtitle: "Text alignment inside the widget"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._alignModel
                currentIndex: root._keyIndex(root._alignModel, MatusConfig.backgroundWidgets.customText.alignment)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.customText.alignment = root._alignModel[index].value
                    MatusLogger.log("Set", "Custom text alignment: " + root._alignModel[index].value)
                }
            }
        ]
    }
}

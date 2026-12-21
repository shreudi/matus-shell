pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    readonly property var _presetModel: [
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

    readonly property var _shapeModel: [
        {
            "text": "3 Sides",
            "value": "Gem"
        },
        {
            "text": "4 Sides",
            "value": "Cookie4Sided"
        },
        {
            "text": "5 Sides",
            "value": "Pentagon"
        },
        {
            "text": "7 Sides",
            "value": "Cookie7Sided"
        },
        {
            "text": "9 Sides",
            "value": "Cookie9Sided"
        },
        {
            "text": "12 Sides",
            "value": "Cookie12Sided"
        },
        {
            "text": "Circle",
            "value": "Circle"
        },
        {
            "text": "Square",
            "value": "Square"
        },
        {
            "text": "Flower",
            "value": "Sunny"
        },
        {
            "text": "Clover",
            "value": "Clover4Leaf"
        },
        {
            "text": "Heart",
            "value": "Heart"
        },
        {
            "text": "Pill",
            "value": "Pill"
        }
    ]

    readonly property var _dialModel: [
        {
            "text": "Full",
            "value": "full"
        },
        {
            "text": "Cardinal",
            "value": "cardinal"
        },
        {
            "text": "Minimal",
            "value": "minimal"
        },
        {
            "text": "None",
            "value": "none"
        }
    ]

    readonly property var _hourHandModel: [
        {
            "text": "Fill",
            "value": "fill"
        },
        {
            "text": "Hollow",
            "value": "hollow"
        },
        {
            "text": "Classic",
            "value": "classic"
        },
        {
            "text": "Hide",
            "value": "hide"
        }
    ]

    readonly property var _minuteHandModel: [
        {
            "text": "Medium",
            "value": "medium"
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
            "text": "Classic",
            "value": "classic"
        },
        {
            "text": "Hide",
            "value": "hide"
        }
    ]

    readonly property var _secondHandModel: [
        {
            "text": "Dot",
            "value": "dot"
        },
        {
            "text": "Line",
            "value": "line"
        },
        {
            "text": "Classic",
            "value": "classic"
        },
        {
            "text": "Hide",
            "value": "hide"
        }
    ]

    readonly property var _dateStyleModel: [
        {
            "text": "Bubble",
            "value": "bubble"
        },
        {
            "text": "Rect",
            "value": "rect"
        },
        {
            "text": "Border",
            "value": "border"
        },
        {
            "text": "Hide",
            "value": "hide"
        }
    ]

    function _keyIndex(model, val, defaultIdx = 0) {
        for (let i = 0; i < model.length; i++) {
            if (model[i].value === val)
                return i
        }
        return defaultIdx
    }

    title: "Cookie Clock Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Face"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.clock.cookie.enabled"
        iconName: "cookie"
        title: "Cookie clock"
        subtitle: "M3 Expressive morphing cookie dial"
        active: MatusConfig.backgroundWidgets.clock.cookie.enabled
        checked: MatusConfig.backgroundWidgets.clock.cookie.enabled
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.cookie.enabled
        interactive: false
        iconName: "category"
        title: "Preset"
        subtitle: "Ambient glass reflection, frosted blur or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._presetModel
                currentIndex: root._keyIndex(root._presetModel, MatusConfig.backgroundWidgets.clock.cookie.style || "material", 1)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.cookie.style = root._presetModel[index].value
                    MatusLogger.log("Set", "Cookie clock preset: " + root._presetModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.cookie.enabled
        interactive: false
        iconName: "dialpad"
        title: "Dial style"
        subtitle: "Numeral markers or clean dial silhouette"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._dialModel
                currentIndex: root._keyIndex(root._dialModel, MatusConfig.backgroundWidgets.clock.cookie.dialNumberStyle)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.cookie.dialNumberStyle = root._dialModel[index].value
                    MatusLogger.log("Set", "Cookie clock dial style: " + root._dialModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.cookie.enabled
        interactive: false
        iconName: "calendar_today"
        title: "Date style"
        subtitle: "Date chip format and container shape"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._dateStyleModel
                currentIndex: root._keyIndex(root._dateStyleModel, MatusConfig.backgroundWidgets.clock.cookie.dateStyle)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.cookie.dateStyle = root._dateStyleModel[index].value
                    MatusLogger.log("Set", "Cookie clock date style: " + root._dateStyleModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.cookie.enabled
        interactive: false
        iconName: "shapes"
        title: "Cookie shape"
        subtitle: "M3 Expressive morphing cookie lobe count"
        active: true

        rightChildren: [
            MatusSplitButton {
                mode: MatusSplitButton.Mode.TextOnly
                model: root._shapeModel
                currentIndex: root._keyIndex(root._shapeModel, MatusConfig.backgroundWidgets.clock.cookie.shape)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.cookie.shape = root._shapeModel[index].value
                    MatusLogger.log("Set", "Cookie clock shape: " + root._shapeModel[index].value)
                }
            }
        ]
    }

    HubSectionHeader {
        visible: MatusConfig.backgroundWidgets.clock.cookie.enabled
        text: "Hands"
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.cookie.enabled
        interactive: false
        iconName: "schedule"
        title: "Hour hand"
        subtitle: "Width and visual weight of the hour hand"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._hourHandModel
                currentIndex: root._keyIndex(root._hourHandModel, MatusConfig.backgroundWidgets.clock.cookie.hourHandStyle)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.cookie.hourHandStyle = root._hourHandModel[index].value
                    MatusLogger.log("Set", "Cookie clock hour hand: " + root._hourHandModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.cookie.enabled
        interactive: false
        iconName: "timer"
        title: "Minute hand"
        subtitle: "Width and visual weight of the minute hand"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._minuteHandModel
                currentIndex: root._keyIndex(root._minuteHandModel, MatusConfig.backgroundWidgets.clock.cookie.minuteHandStyle)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.cookie.minuteHandStyle = root._minuteHandModel[index].value
                    MatusLogger.log("Set", "Cookie clock minute hand: " + root._minuteHandModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.cookie.enabled
        interactive: false
        iconName: "av_timer"
        title: "Second hand"
        subtitle: "Continuous sweep, stepping or hidden second hand"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._secondHandModel
                currentIndex: root._keyIndex(root._secondHandModel, MatusConfig.backgroundWidgets.clock.cookie.secondHandStyle)
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.cookie.secondHandStyle = root._secondHandModel[index].value
                    MatusLogger.log("Set", "Cookie clock second hand: " + root._secondHandModel[index].value)
                }
            }
        ]
    }

    HubSectionHeader {
        visible: MatusConfig.backgroundWidgets.clock.cookie.enabled
        text: "Display"
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.clock.cookie.enabled
        configKey: "backgroundWidgets.clock.cookie.timeIndicators"
        iconName: "more_horiz"
        title: "Time indicators"
        subtitle: "Digital time readout inside the clock dial"
        active: MatusConfig.backgroundWidgets.clock.cookie.timeIndicators
        checked: MatusConfig.backgroundWidgets.clock.cookie.timeIndicators
    }

    MatusToggleRow {
        visible: MatusConfig.backgroundWidgets.clock.cookie.enabled
        configKey: "backgroundWidgets.clock.cookie.constantlyRotate"
        iconName: "rotate_right"
        title: "Rotate shape"
        subtitle: "Slow continuous rotation of the outer cookie lobe shape"
        active: MatusConfig.backgroundWidgets.clock.cookie.constantlyRotate
        checked: MatusConfig.backgroundWidgets.clock.cookie.constantlyRotate
    }
}

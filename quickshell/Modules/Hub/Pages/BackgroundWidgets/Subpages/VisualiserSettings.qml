pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub
import qs.Modules.Hub.Components

// Audio visualiser settings — enable toggle, style and capture rows.
HubPageBase {
    id: root

    readonly property var _effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    // Build device model from PipeWire sinks. "auto" follows the default sink
    readonly property var _deviceModel: {
        var auto = [
            {
                text: "Auto (default)",
                value: "auto"
            }
        ]
        var nodes = Pipewire.nodes.values.filter(function (n) {
            return n.audio !== null && n.isSink === true && !n.isStream
        })
        for (let i = 0; i < nodes.length; i++) {
            auto.push({
                text: nodes[i].description || nodes[i].name,
                value: nodes[i].name
            })
        }
        return auto
    }

    readonly property var _styleModel: [
        {
            "text": "Pure Wave",
            "value": "wave"
        },
        {
            "text": "Wave Outlined",
            "value": "wave_outlined"
        },
        {
            "text": "Bars",
            "value": "bars"
        },
        {
            "text": "Ambient Glow",
            "value": "glow"
        }
    ]

    readonly property var _fpsModel: [
        {
            "text": "15 fps",
            "value": 15
        },
        {
            "text": "30 fps",
            "value": 30
        },
        {
            "text": "60 fps",
            "value": 60
        },
        {
            "text": "90 fps",
            "value": 90
        },
        {
            "text": "120 fps",
            "value": 120
        }
    ]

    function _sourceIndex() {
        var src = MatusConfig.visualiser.source
        for (let i = 0; i < _deviceModel.length; i++) {
            if (_deviceModel[i].value === src)
                return i
        }
        return 0
    }

    function _styleIndex() {
        for (let i = 0; i < _styleModel.length; i++) {
            if (_styleModel[i].value === MatusConfig.visualiser.style)
                return i
        }
        return 0
    }

    function _fpsIndex() {
        for (let i = 0; i < _fpsModel.length; i++) {
            if (_fpsModel[i].value === MatusConfig.visualiser.fps)
                return i
        }
        return 2
    }

    title: "Audio Visualiser Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Audio Visualiser"
    }

    MatusToggleRow {
        configKey: "visualiser.enabled"
        iconName: "graphic_eq"
        title: "Audio visualiser"
        subtitle: !enabled ? "Unavailable while Game Mode disables CAVA" : "Mountain-wave behind the desktop"
        enabled: !MatusGamemodeService.isLocked("cava")
        active: MatusConfig.visualiser.enabled
        checked: MatusConfig.visualiser.enabled
    }

    MatusToggleRow {
        visible: MatusConfig.visualiser.enabled
        configKey: "visualiser.autoHideDock"
        iconName: "layers_clear"
        title: "Auto-hide dock"
        subtitle: "Hide the dock while the visualiser is active"
        active: MatusConfig.visualiser.autoHideDock
        checked: MatusConfig.visualiser.autoHideDock
    }

    // Screen edge selector (bottom, top, left, right)
    MatusConnectedRect {
        visible: MatusConfig.visualiser.enabled
        Layout.fillWidth: true
        implicitHeight: positionLayout.implicitHeight + Theming.spacingLg
        color: root._effTone.row

        ColumnLayout {
            id: positionLayout

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Math.round(14 * Theming.paddingMultiplier)
            spacing: Math.round(10 * Theming.spacingMultiplier)

            HubIllustratorHeader {
                icon: "vertical_align_center"
                title: "Position"
                subtitle: "Screen edge the visualiser grows from"
                tone: root._effTone
            }

            HubOptionGrid {
                Layout.fillWidth: true
                tone: root._effTone
                columns: 4
                tileHeight: Math.round(76 * Theming.paddingMultiplier)
                currentValue: MatusConfig.visualiser.position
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
                    MatusConfig.visualiser.position = value
                    MatusLogger.log("Set", "Visualiser position: " + value)
                }
            }
        }
    }

    MatusConnectedRow {
        visible: MatusConfig.visualiser.enabled
        interactive: false
        iconName: "cadence"
        title: "Style"
        subtitle: "Wave, bars or ambient edge glow"
        active: true

        rightChildren: [
            MatusSplitButton {
                mode: MatusSplitButton.Mode.TextOnly
                model: root._styleModel
                currentIndex: root._styleIndex()
                onSelected: function (index) {
                    MatusConfig.visualiser.style = root._styleModel[index].value
                    MatusLogger.log("Set", "Visualiser style: " + root._styleModel[index].value)
                }
            }
        ]
    }

    MatusStepperRow {
        visible: MatusConfig.visualiser.enabled && MatusConfig.visualiser.style === "bars"
        title: "Corner rounding"
        subtitle: "Rounding of bar inner corners"
        iconName: "rounded_corner"
        configKey: "visualiser.rounding"
        defaultValue: 6
        suffix: "px"
        value: MatusConfig.visualiser.rounding
        from: 0
        to: 24
        stepSize: 1
    }

    MatusStepperRow {
        visible: MatusConfig.visualiser.enabled && MatusConfig.visualiser.style === "bars"
        title: "Bar spacing"
        subtitle: "Gap between individual frequency bars"
        iconName: "space_bar"
        configKey: "visualiser.spacing"
        defaultValue: 4
        suffix: "px"
        value: MatusConfig.visualiser.spacing
        from: 0
        to: 20
        stepSize: 1
    }

    ColorPaletteGrid {
        visible: MatusConfig.visualiser.enabled
        iconName: "palette"
        title: "Color palette"
        subtitle: "Theme color palette for the visualiser"
        model: Theming.pairRoles
        currentKey: MatusConfig.visualiser.color
        onPicked: function (value) {
            MatusConfig.visualiser.color = value
            MatusLogger.log("Set", "Visualiser color: " + value)
        }
    }

    HubSectionHeader {
        visible: MatusConfig.visualiser.enabled
        text: "Tuning"
    }

    MatusConnectedRow {
        visible: MatusConfig.visualiser.enabled
        interactive: false
        iconName: "speed"
        title: "Frame rate"
        subtitle: "Higher is smoother and costs more CPU"
        active: true

        rightChildren: [
            MatusSplitButton {
                mode: MatusSplitButton.Mode.TextOnly
                model: root._fpsModel
                currentIndex: root._fpsIndex()
                onSelected: function (index) {
                    MatusConfig.visualiser.fps = root._fpsModel[index].value
                    MatusLogger.log("Set", "Visualiser fps: " + root._fpsModel[index].value)
                }
            }
        ]
    }

    MatusStepperRow {
        visible: MatusConfig.visualiser.enabled
        title: "Frequency bars"
        subtitle: "Number of FFT bars sent by cava"
        iconName: "bar_chart"
        configKey: "visualiser.bars"
        defaultValue: 60
        value: MatusConfig.visualiser.bars
        from: 20
        to: 120
        stepSize: 10
    }

    MatusStepperRow {
        visible: MatusConfig.visualiser.enabled
        title: "Gain"
        subtitle: "Amplitude gain of the visualiser"
        iconName: "tune"
        configKey: "visualiser.gain"
        defaultValue: 0.5
        value: MatusConfig.visualiser.gain
        from: 0.0
        to: 2.0
        stepSize: 0.10
    }

    MatusStepperRow {
        visible: MatusConfig.visualiser.enabled && MatusConfig.visualiser.style === "glow"
        title: "Glow brightness"
        subtitle: "Output brightness of the ambient glow"
        iconName: "brightness_6"
        configKey: "visualiser.brightness"
        defaultValue: 1.0
        value: MatusConfig.visualiser.brightness
        from: 0.0
        to: 2.0
        stepSize: 0.10
    }

    MatusConnectedRow {
        visible: MatusConfig.visualiser.enabled
        interactive: false
        iconName: "speaker"
        title: "Input device"
        subtitle: "Audio source for the visualiser"
        active: true

        rightChildren: [
            MatusSplitButton {
                mode: MatusSplitButton.Mode.TextOnly
                model: root._deviceModel
                currentIndex: root._sourceIndex()
                onSelected: function (index) {
                    MatusConfig.visualiser.source = root._deviceModel[index].value
                    MatusLogger.log("Set", "Visualiser source: " + root._deviceModel[index].value)
                }
            }
        ]
    }
}

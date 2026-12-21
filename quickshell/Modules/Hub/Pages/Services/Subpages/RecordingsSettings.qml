import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    // Maps gpu-screen-recorder quality levels to segmented-button indices.
    readonly property var qualityLevels: ["medium", "high", "very_high", "ultra"]

    title: "Recording Settings"
    isSubPage: true

    // Capture
    HubSectionHeader {
        first: true
        text: "Capture"
    }

    // Framerate option grid
    MatusConnectedRect {
        tone: root.tone

        Layout.fillWidth: true
        implicitHeight: fpsContent.implicitHeight + Theming.spacingLg

        ColumnLayout {
            id: fpsContent

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Math.round(14 * Theming.paddingMultiplier)
            spacing: Math.round(10 * Theming.spacingMultiplier)

            HubIllustratorHeader {
                icon: "animation"
                title: "Framerate"
                subtitle: "Frames per second of new recordings"
                tone: root.tone
            }

            HubOptionGrid {
                Layout.fillWidth: true
                tone: root.tone
                columns: 5
                tileHeight: Math.round(76 * Theming.paddingMultiplier)
                currentValue: MatusConfig.services.recording.fps > 0 ? String(MatusConfig.services.recording.fps) : "0"
                model: [
                    {
                        "label": "30 fps",
                        "value": "30",
                        "icon": "speed"
                    },
                    {
                        "label": "60 fps",
                        "value": "60",
                        "icon": "speed"
                    },
                    {
                        "label": "90 fps",
                        "value": "90",
                        "icon": "speed"
                    },
                    {
                        "label": "120 fps",
                        "value": "120",
                        "icon": "speed"
                    },
                    {
                        "label": "Match Display",
                        "value": "0",
                        "icon": "monitor"
                    }
                ]
                onSelected: function (value) {
                    MatusConfig.services.recording.fps = parseInt(value)
                    MatusLogger.log("Set", "Recording fps: " + (MatusConfig.services.recording.fps > 0 ? MatusConfig.services.recording.fps : "match display"))
                }
            }
        }
    }

    MatusConnectedRow {
        interactive: false
        active: true
        iconName: "high_quality"
        title: "Quality"
        subtitle: "Constant-quality preset, ignored when a bitrate is set"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Medium", "High", "Very High", "Ultra"]
                currentIndex: root.qualityLevels.indexOf(MatusConfig.services.recording.quality)
                onSelected: function (index) {
                    MatusConfig.services.recording.quality = root.qualityLevels[index]
                    MatusLogger.log("Set", "Recording quality: " + root.qualityLevels[index])
                }
            }
        ]
    }

    // Encoding
    HubSectionHeader {
        text: "Encoding"
    }

    MatusStepperRow {
        iconName: "speed"
        title: "Bitrate"
        subtitle: MatusConfig.services.recording.bitrate > 0 ? "Custom constant bitrate (overrides quality)" : "Auto (follows gsr quality preset)"
        configKey: "services.recording.bitrate"
        defaultValue: 0
        value: MatusConfig.services.recording.bitrate
        from: 0
        to: 200
        stepSize: 10
        suffix: " Mbps"
    }

    MatusConnectedRow {
        interactive: false
        active: true
        iconName: "tune"
        title: "Encoder preset"
        subtitle: "Performance encodes faster, Quality compresses better"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Performance", "Quality"]
                currentIndex: MatusConfig.services.recording.tune === "performance" ? 0 : 1
                onSelected: function (index) {
                    MatusConfig.services.recording.tune = index === 0 ? "performance" : "quality"
                    MatusLogger.log("Set", "Recording preset: " + MatusConfig.services.recording.tune)
                }
            }
        ]
    }
}

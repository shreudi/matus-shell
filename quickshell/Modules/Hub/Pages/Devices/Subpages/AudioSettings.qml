pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Devices.Components
import qs.Modules.Bar.Sidebar.Dialogs.Details as Details

// Hub Audio & sound page combining expressive volume illustrators with Sidebar's audio device lists
HubPageBase {
    id: root

    title: "Audio & sound"
    isSubPage: true

    // Hero Output volume card
    AudioHeroIllustrator {
        Layout.fillWidth: true
        tone: root.tone
        isHero: true
        title: "Output"
        subtitle: MatusAudioService.defaultSinkDescription || "No output device"
        activeIcon: MatusAudioService.outputVolume < 40 ? "volume_down" : "volume_up"
        mutedIcon: "volume_off"
        volume: MatusAudioService.outputVolume
        muted: MatusAudioService.outputMuted
        enabled: MatusAudioService.hasOutput
        onMuteToggled: MatusAudioService.toggleOutputMute()
        onVolumeModified: val => {
            MatusAudioService.suppressOsd()
            MatusAudioService.setOutputVolume(val)
        }
    }

    // Output devices list (reused from Sidebar)
    HubSectionHeader {
        text: "Output devices"
    }

    Details.AudioOutputDetail {
        Layout.fillWidth: true
        tone: root.tone
        embedded: true
        showMixer: false
        title: ""
    }

    // Input section
    HubSectionHeader {
        text: "Input"
    }

    AudioHeroIllustrator {
        Layout.fillWidth: true
        tone: root.tone
        isHero: true
        watermarkShape: MaterialShape.Shape.Flower
        barWeights: [0.38, 0.72, 1.0, 0.80, 0.45]
        title: "Microphone"
        subtitle: MatusAudioService.defaultSourceDescription || "No input device"
        activeIcon: "mic"
        mutedIcon: "mic_off"
        volume: MatusAudioService.inputVolume
        muted: MatusAudioService.inputMuted
        enabled: MatusAudioService.hasInput
        onMuteToggled: MatusAudioService.toggleInputMute()
        onVolumeModified: val => {
            MatusAudioService.suppressOsd()
            MatusAudioService.setInputVolume(val)
        }
    }

    // Input devices list (reused from Sidebar)
    HubSectionHeader {
        text: "Input devices"
    }

    Details.AudioInputDetail {
        Layout.fillWidth: true
        tone: root.tone
        embedded: true
        showMixer: false
        title: ""
    }

    // Volume mixer coming-soon card
    HubSectionHeader {
        text: "Volume mixer"
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Theming.rowHeightTall
        radius: Theming.radiusLg
        color: root.tone.row

        RowLayout {
            id: mixerRow

            anchors.fill: parent
            anchors.leftMargin: Theming.spacingLg
            anchors.rightMargin: Theming.spacingLg
            spacing: Theming.spacingMd

            MaterialShapeIcon {
                Layout.preferredWidth: Theming.iconCircleSize
                Layout.preferredHeight: Theming.iconCircleSize
                restShape: MaterialShape.Shape.Cookie9Sided
                iconName: "tune"
                iconSize: Theming.iconSizeSm
                containerColor: root.tone.well
                iconColor: root.tone.acc
                rotation: -8
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(2 * Theming.spacingMultiplier)

                MatusText {
                    Layout.fillWidth: true
                    text: "Per-app volume mixer"
                    color: root.tone.on
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                }

                MatusText {
                    Layout.fillWidth: true
                    text: "Individual application audio controls are coming soon."
                    color: root.tone.onVariant
                    size: Theming.fontSizeSmallie
                    elide: Text.ElideRight
                }
            }
        }
    }

    // Link to system sound effects settings
    HubSectionHeader {
        text: "More"
    }

    HubNavRow {
        iconName: "music_note"
        title: "System sound effects"
        subtitle: "Configure UI feedback, alerts, and notification chimes"
        onClicked: root.hubState.openRoute("services/sound-effects")
    }
}

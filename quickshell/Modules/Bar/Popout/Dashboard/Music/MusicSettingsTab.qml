pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Sliders
import qs.Components.Visual

Item {
    id: root

    property bool isOpen: false
    property var player: null
    readonly property var availablePlayers: MatusMprisService.availablePlayers
    readonly property bool hasArt: root.player ? (root.player.trackArtUrl || "") !== "" : false
    readonly property color cardColor: Theming.withAlpha(root.hasArt ? Theming.surfaceContainerLow : Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
    readonly property var sinkNodes: {
        if (!Pipewire.ready)
            return []
        return Pipewire.nodes.values.filter(n => n.audio !== null && n.isSink && !n.isStream)
    }
    readonly property var appStreamNode: {
        if (!Pipewire.ready || !root.player || !root.player.identity)
            return null
        const targetId = root.player.identity.toLowerCase()
        return Pipewire.nodes.values.find(n => n.audio !== null && n.isStream && n.isSink && (n.properties?.["application.name"]?.toLowerCase() === targetId || n.name?.toLowerCase().includes(targetId))) ?? null
    }

    // App volume: reads from MPRIS player if supported, otherwise from the app's PipeWire stream
    readonly property real appVolume: {
        if (root.player && root.player.volumeSupported)
            return Math.max(0, Math.min(1, root.player.volume))
        if (root.appStreamNode && root.appStreamNode.audio)
            return Math.max(0, Math.min(1, root.appStreamNode.audio.volume))
        return 1.0
    }

    function setAppVolume(val) {
        const clamped = Math.max(0, Math.min(1, val))
        if (root.player && root.player.volumeSupported)
            root.player.volume = clamped
        if (root.appStreamNode && root.appStreamNode.audio)
            root.appStreamNode.audio.volume = clamped
    }

    function sinkIconName(sink) {
        if (!sink)
            return "volume_up"
        const desc = (sink.description || sink.name || "").toLowerCase()
        if (desc.includes("headphone") || desc.includes("headset") || desc.includes("wh-") || desc.includes("airpod") || desc.includes("buds"))
            return "headphones"
        if (desc.includes("speaker") || desc.includes("hdmi") || desc.includes("displayport"))
            return "speaker"
        return "volume_up"
    }

    // Tracker tracks sink and stream audio nodes rather than all OS nodes to
    // avoid signal flooding and binding loops.
    PwObjectTracker {
        objects: Pipewire.ready ? Pipewire.nodes.values.filter(n => n.isSink || n.isStream) : []
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: Theming.spacingSm
        spacing: Theming.spacingSm

        // Left Column: Source Apps & Output Devices Cards
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Theming.spacingMd

            // Top Card: Audio Sources / Media Players (compact height)
            Rectangle {
                id: sourcesCard

                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(124 * Theming.paddingMultiplier)
                radius: Theming.radiusLg
                color: root.cardColor

                transform: Translate {
                    id: sourcesSlide
                }

                RevealAnim {
                    target: sourcesCard
                    trigger: root.isOpen
                    slide: sourcesSlide
                    offset: -Math.round(14 * Theming.paddingMultiplier)
                    delayBase: 40
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theming.spacingMd
                    spacing: Theming.spacingXs

                    MatusText {
                        text: "Audio Sources"
                        size: Theming.fontSizeSmall
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                        axes: ({
                                "wght": 700
                            })
                    }

                    MatusFadeFlickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: Math.round(8 * Theming.paddingMultiplier)
                        contentWidth: width
                        contentHeight: playerListCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        fadeTop: false

                        ColumnLayout {
                            id: playerListCol

                            width: parent.width
                            spacing: Math.round(3 * Theming.spacingMultiplier)

                            Repeater {
                                model: root.availablePlayers

                                Item {
                                    id: playerRow

                                    required property var modelData
                                    required property int index

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round(32 * Theming.paddingMultiplier)

                                    readonly property bool isSelected: root.player === modelData

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theming.radiusMd
                                        color: playerRow.isSelected ? Theming.primaryContainer : (playerMa.containsMouse ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover) : "transparent")

                                        Behavior on color {
                                            MatusColorAnim {
                                                type: MatusAnim.FastEffects
                                            }
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: Theming.spacingSm
                                        spacing: Theming.spacingSm

                                        MatusIcon {
                                            text: "music_note"
                                            color: playerRow.isSelected ? Theming.primaryContainerOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                                            font.pixelSize: Theming.iconSizeSm
                                        }

                                        MatusText {
                                            text: playerRow.modelData.identity || ("Player " + playerRow.index)
                                            color: playerRow.isSelected ? Theming.primaryContainerOn : Theming.surfaceOn
                                            size: Theming.fontSizeSmall
                                            weight: MatusText.Weight.Medium
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        MatusIcon {
                                            text: "check"
                                            color: Theming.primaryContainerOn
                                            font.pixelSize: Theming.iconSizeSm
                                            visible: playerRow.isSelected
                                        }
                                    }

                                    MouseArea {
                                        id: playerMa

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: MatusMprisService.setActivePlayer(playerRow.modelData)
                                    }
                                }
                            }

                            MatusText {
                                text: "No players available"
                                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                                size: Theming.fontSizeSmall
                                visible: root.availablePlayers.length === 0
                            }
                        }
                    }
                }
            }

            // Bottom Card: Audio Output Devices (expanded height)
            Rectangle {
                id: outputCard

                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theming.radiusLg
                color: root.cardColor

                transform: Translate {
                    id: outputSlide
                }

                RevealAnim {
                    target: outputCard
                    trigger: root.isOpen
                    slide: outputSlide
                    offset: -Math.round(14 * Theming.paddingMultiplier)
                    delayBase: 90
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theming.spacingMd
                    spacing: Theming.spacingXs

                    MatusText {
                        text: "Audio Output"
                        size: Theming.fontSizeSmall
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                        axes: ({
                                "wght": 700
                            })
                    }

                    MatusFadeFlickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: Math.round(8 * Theming.paddingMultiplier)
                        contentWidth: width
                        contentHeight: sinkListCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: sinkListCol

                            width: parent.width
                            spacing: Math.round(3 * Theming.spacingMultiplier)

                            Repeater {
                                model: root.sinkNodes

                                Item {
                                    id: sinkRow

                                    required property var modelData
                                    required property int index

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round(32 * Theming.paddingMultiplier)

                                    readonly property bool isSelected: Pipewire.defaultAudioSink === modelData

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theming.radiusMd
                                        color: sinkRow.isSelected ? Theming.primaryContainer : (sinkMa.containsMouse ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover) : "transparent")

                                        Behavior on color {
                                            MatusColorAnim {
                                                type: MatusAnim.FastEffects
                                            }
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: Theming.spacingSm
                                        spacing: Theming.spacingSm

                                        MatusIcon {
                                            text: root.sinkIconName(sinkRow.modelData)
                                            color: sinkRow.isSelected ? Theming.primaryContainerOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                                            font.pixelSize: Theming.iconSizeSm
                                        }

                                        MatusText {
                                            text: sinkRow.modelData.description || sinkRow.modelData.name || "Output Device"
                                            color: sinkRow.isSelected ? Theming.primaryContainerOn : Theming.surfaceOn
                                            size: Theming.fontSizeSmall
                                            weight: MatusText.Weight.Medium
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        MatusIcon {
                                            text: "check"
                                            color: Theming.primaryContainerOn
                                            font.pixelSize: Theming.iconSizeSm
                                            visible: sinkRow.isSelected
                                        }
                                    }

                                    MouseArea {
                                        id: sinkMa

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: MatusAudioService.setDefaultSink(sinkRow.modelData)
                                    }
                                }
                            }

                            MatusText {
                                text: "No output devices found"
                                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                                size: Theming.fontSizeSmall
                                visible: root.sinkNodes.length === 0
                            }
                        }
                    }
                }
            }
        }

        // Right Column: Vertical MatusSlider for App Volume
        Item {
            id: sliderContainer

            Layout.preferredWidth: Math.round(52 * Theming.paddingMultiplier)
            Layout.fillHeight: true

            transform: Translate {
                id: sliderSlide
            }

            RevealAnim {
                target: sliderContainer
                trigger: root.isOpen
                slide: sliderSlide
                offset: Math.round(16 * Theming.paddingMultiplier)
                delayBase: 110
            }

            MatusSlider {
                id: volumeSlider

                isVertical: true
                width: parent.height
                height: parent.width
                x: Math.round((parent.width - width) / 2)
                y: Math.round((parent.height - height) / 2)
                variant: MatusSlider.Variant.M
                iconMode: MatusSlider.IconMode.Inset
                icon: root.appVolume > 0.5 ? "volume_up" : (root.appVolume > 0 ? "volume_down" : "volume_mute")
                iconClickable: true
                from: 0
                to: 100
                revealActive: root.isOpen
                onMoved: root.setAppVolume(value / 100)
                onIconClicked: root.setAppVolume(root.appVolume > 0 ? 0 : 0.8)

                // Re-assert the external volume while not dragging; a plain
                // value binding would be destroyed by the first drag and the
                // slider would never resync (same guarded pattern as CC SliderRow)
                Binding {
                    target: volumeSlider
                    property: "value"
                    value: Math.round(root.appVolume * 100)
                    when: !volumeSlider.pressed
                    delayed: true
                }
            }
        }
    }
}

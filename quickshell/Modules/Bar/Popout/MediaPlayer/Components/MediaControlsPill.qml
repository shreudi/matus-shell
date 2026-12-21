pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes

// Shared MPRIS playback control pill with shape-morphing buttons
Rectangle {
    id: root

    property var player: null
    property bool revealActive: false
    property real buttonSize: 60 * Theming.paddingMultiplier
    property real buttonSpacing: Math.round(-10 * Theming.spacingMultiplier)
    property real pausedBaseSize: 65
    property real playingBaseSize: 100
    property real playPauseIconSize: Theming.iconSizeLg
    property bool nudgeOnHover: true
    property real hoverScale: 1.012
    property real nudgeY: Math.round(-1 * Theming.paddingMultiplier)

    property var optimisticIsPlaying: null
    property bool optimisticActive: false

    radius: height / 2
    implicitWidth: controlsRow.implicitWidth
    implicitHeight: root.buttonSize
    color: Theming.withAlpha(pillHover.hovered ? Theming.surfaceContainer : Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
    scale: (root.nudgeOnHover && pillHover.hovered) ? root.hoverScale : 1.0
    transformOrigin: Item.Center

    transform: Translate {
        y: (root.nudgeOnHover && pillHover.hovered) ? root.nudgeY : 0

        Behavior on y {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }
    }

    onPlayerChanged: {
        optimisticTimer.stop()
        optimisticActive = false
        optimisticIsPlaying = null
    }

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    HoverHandler {
        id: pillHover
    }

    RowLayout {
        id: controlsRow

        anchors.centerIn: parent
        spacing: root.buttonSpacing

        // Shuffle button
        MediaShapeButton {
            shape: MaterialShape.Shape.Square
            pressedShape: MaterialShape.Shape.Circle
            iconName: "shuffle"
            buttonSize: root.buttonSize
            iconSize: Theming.iconSizeMd
            active: root.player ? root.player.shuffle : false
            visible: root.player ? root.player.shuffleSupported : false
            pressedRevertInterval: MatusMotion.durationShort4
            morphDuration: MatusMotion.durationShort4
            Layout.alignment: Qt.AlignVCenter
            onClicked: {
                MatusSoundService.playUi("ui-click")
                if (root.player)
                    root.player.shuffle = !root.player.shuffle
            }
        }

        // Skip previous button
        MediaShapeButton {
            shape: MaterialShape.Shape.Circle
            pressedShape: MaterialShape.Shape.Square
            iconName: "skip_previous"
            buttonSize: root.buttonSize
            iconSize: Theming.iconSizeMd
            Layout.alignment: Qt.AlignVCenter
            onClicked: {
                MatusSoundService.playUi("ui-click")
                MatusMprisService.previousOrRewind()
                playPauseBtn.playReveal()
            }
        }

        // Play / Pause morph button
        PlayPauseButton {
            id: playPauseBtn

            isPlaying: root.player ? (root.optimisticActive ? root.optimisticIsPlaying : root.player.isPlaying) : false
            revealActive: root.revealActive
            pausedBaseSize: root.pausedBaseSize
            playingBaseSize: root.playingBaseSize
            iconSize: root.playPauseIconSize
            Layout.alignment: Qt.AlignVCenter
            onClicked: {
                MatusSoundService.playUi("ui-click")
                if (root.player) {
                    const next = !(root.optimisticActive ? root.optimisticIsPlaying : root.player.isPlaying)
                    root.player.togglePlaying()
                    root.optimisticIsPlaying = next
                    root.optimisticActive = true
                    optimisticTimer.restart()
                }
            }
        }

        // Skip next button
        MediaShapeButton {
            shape: MaterialShape.Shape.Circle
            pressedShape: MaterialShape.Shape.Square
            iconName: "skip_next"
            buttonSize: root.buttonSize
            iconSize: Theming.iconSizeMd
            Layout.alignment: Qt.AlignVCenter
            onClicked: {
                MatusSoundService.playUi("ui-click")
                if (root.player)
                    root.player.next()
                playPauseBtn.playReveal()
            }
        }

        // Repeat / Loop button
        MediaShapeButton {
            shape: MaterialShape.Shape.Square
            pressedShape: MaterialShape.Shape.Circle
            iconName: root.player && root.player.loopState === MprisLoopState.Track ? "repeat_one" : "repeat"
            buttonSize: root.buttonSize
            iconSize: Theming.iconSizeMd
            active: root.player ? root.player.loopState !== MprisLoopState.None : false
            visible: root.player ? root.player.loopSupported : false
            pressedRevertInterval: MatusMotion.durationShort4
            morphDuration: MatusMotion.durationShort4
            Layout.alignment: Qt.AlignVCenter
            onClicked: {
                MatusSoundService.playUi("ui-click")
                if (root.player) {
                    if (root.player.loopState === MprisLoopState.None)
                        root.player.loopState = MprisLoopState.Playlist
                    else if (root.player.loopState === MprisLoopState.Playlist)
                        root.player.loopState = MprisLoopState.Track
                    else
                        root.player.loopState = MprisLoopState.None
                }
            }
        }
    }

    // Drop optimistic play state if DBus PlaybackStatus hasn't updated in 1s
    Timer {
        id: optimisticTimer

        interval: 1000
        repeat: false
        onTriggered: {
            root.optimisticActive = false
            root.optimisticIsPlaying = null
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Visual

// Media bubble: circular album art + progress ring, hover-expands with transport controls.
IslandBubble {
    id: root

    readonly property var player: MatusMprisService.activePlayer
    readonly property bool hasPlayer: root.player !== null
    readonly property bool hasTrack: root.hasPlayer && (root.player.trackTitle || root.player.trackArtist)
    readonly property bool isPlaying: root.hasPlayer && root.player.isPlaying
    readonly property bool hasArt: root.hasPlayer && root.player.trackArtUrl && root.player.trackArtUrl.length > 0
    readonly property real progress: {
        if (!root.hasPlayer || (!root.isPlaying && !root.hasTrack))
            return 0
        const len = (root.player.lengthSupported && root.player.length > 0) ? root.player.length : MatusMprisService.activePlayerStableLength
        if (len > 0 && root.player.positionSupported)
            return Math.max(0, Math.min(1, root.player.position / len))
        return 0
    }
    readonly property real ringInset: Math.round(3 * Theming.paddingMultiplier)
    readonly property real artSize: Math.max(12, root.diameter - root.ringInset * 2 - Math.round(6 * Theming.paddingMultiplier))
    readonly property real btnSize: Math.max(18, Math.round(root.diameter * 0.62))
    readonly property real controlsWidth: controlsRow.implicitWidth + Math.round(8 * Theming.paddingMultiplier)

    bubbleId: "bubble-media"
    expanded: root.isHovered && root.hasPlayer
    expandedWidth: root.diameter + root.controlsWidth
    onClicked: {
        if (root.island)
            root.island.toggleWithView("music")
    }
    onMiddleClicked: {
        if (root.hasPlayer)
            root.player.togglePlaying()
    }
    onScrolled: deltaY => {
        if (deltaY === 0)
            return
        const step = deltaY > 0 ? 5 : -5
        MatusAudioService.setOutputVolume(MatusAudioService.outputVolume + step)
    }

    Item {
        anchors.fill: parent
        clip: true
        z: 1

        transform: Matrix4x4 {
            matrix: root.deformMatrix
        }

        // Album art circle + progress ring pinned to the edge facing the island
        Item {
            id: discHost

            width: root.diameter
            height: root.diameter
            x: root.isLeft ? (parent.width - width) : 0

            BubbleProgressRing {
                anchors.fill: parent
                anchors.margins: root.ringInset
                visible: root.hasTrack || root.isPlaying
                progress: root.progress
                ringColor: Theming.primary
                trackColor: Theming.withAlpha(Theming.primary, 0.22)
            }

            Rectangle {
                anchors.centerIn: parent
                width: root.artSize
                height: width
                radius: width / 2
                color: root.hasTrack ? Theming.secondaryContainer : Theming.withAlpha(Theming.surfaceOn, 0.08)

                ClippingRectangle {
                    anchors.fill: parent
                    radius: width / 2
                    visible: root.hasArt
                    color: "transparent"

                    Image {
                        anchors.fill: parent
                        source: root.hasArt ? root.player.trackArtUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        smooth: true
                        sourceSize: Qt.size(Math.round(root.artSize * 2), Math.round(root.artSize * 2))
                    }
                }

                MatusIcon {
                    anchors.centerIn: parent
                    visible: !root.hasArt
                    text: root.hasTrack ? "music_note" : "music_off"
                    font.pixelSize: Theming.iconSizeSm
                    color: root.hasTrack ? Theming.secondaryContainerOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                }
            }
        }

        // Transport controls revealed on hover
        Row {
            id: controlsRow

            x: root.isLeft ? Math.round(6 * Theming.paddingMultiplier) : (root.diameter + Math.round(2 * Theming.paddingMultiplier))
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(2 * Theming.spacingMultiplier)
            opacity: root.isExpanded ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusIconButton {
                iconName: "skip_previous"
                buttonSize: root.btnSize
                iconSize: Theming.iconSizeSm
                flat: true
                bgColor: "transparent"
                hoverColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover)
                rippleColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress)
                iconColor: Theming.surfaceOn
                hoverIconColor: Theming.surfaceOn
                clickable: root.hasPlayer
                onClicked: root.player.previous()
            }

            MatusIconButton {
                iconName: root.isPlaying ? "pause" : "play_arrow"
                buttonSize: root.btnSize
                iconSize: Theming.iconSize
                flat: true
                bgColor: "transparent"
                hoverColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover)
                rippleColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress)
                iconColor: Theming.primary
                hoverIconColor: Theming.primary
                clickable: root.hasPlayer
                onClicked: root.player.togglePlaying()
            }

            MatusIconButton {
                iconName: "skip_next"
                buttonSize: root.btnSize
                iconSize: Theming.iconSizeSm
                flat: true
                bgColor: "transparent"
                hoverColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover)
                rippleColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress)
                iconColor: Theming.surfaceOn
                hoverIconColor: Theming.surfaceOn
                clickable: root.hasPlayer
                onClicked: root.player.next()
            }
        }
    }
}

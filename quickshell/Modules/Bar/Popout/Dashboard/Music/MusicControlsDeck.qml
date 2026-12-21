pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Sliders
import qs.Components.Visual
import qs.Modules.Bar.Popout.MediaPlayer.Components

Rectangle {
    id: root

    property bool isOpen: false
    property var player: null

    radius: Theming.radiusLg
    // Backdrop (MusicBackdrop) supplies the card surface + album art
    color: "transparent"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theming.spacingLg
        spacing: Theming.spacingMd

        // Sinusoidal Wave Seek Slider Row
        RowLayout {
            id: seekbarRow

            Layout.fillWidth: true
            spacing: Theming.spacingMd

            transform: Translate {
                id: seekbarSlide
            }

            RevealAnim {
                target: seekbarRow
                trigger: root.isOpen
                slide: seekbarSlide
                vertical: true
                offset: -Math.round(14 * Theming.paddingMultiplier)
                delayBase: 60
            }

            MatusText {
                text: MatusMprisService.lengthStr(root.player ? root.player.position : 0)
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                size: Theming.fontSizeSmall
                Layout.alignment: Qt.AlignVCenter
            }

            MatusWaveSlider {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                revealActive: root.isOpen
                value: root.player ? root.player.position : 0
                from: 0
                to: root.player && root.player.lengthSupported ? Math.max(0.1, root.player.length) : 0.1
                isPlaying: root.player ? root.player.isPlaying : false
                seekEnabled: root.player ? root.player.canSeek && root.player.positionSupported : false
                onSeekRequested: pos => {
                    if (root.player && root.player.canSeek && root.player.positionSupported)
                        root.player.position = pos
                }
            }

            MatusText {
                text: MatusMprisService.lengthStr(root.player && root.player.lengthSupported ? root.player.length : 0)
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                size: Theming.fontSizeSmall
                Layout.alignment: Qt.AlignVCenter
            }
        }

        // M3 Expressive Control Pill Deck
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: mediaPill.height
            Layout.alignment: Qt.AlignHCenter

            MediaControlsPill {
                id: mediaPill

                anchors.centerIn: parent
                player: root.player
                revealActive: root.isOpen
                buttonSize: Math.round(66 * Theming.paddingMultiplier)
                buttonSpacing: Math.round(-8 * Theming.spacingMultiplier)
                pausedBaseSize: Math.round(mediaPill.buttonSize / Theming.paddingMultiplier * 1.05)
                playingBaseSize: Math.round(mediaPill.buttonSize / Theming.paddingMultiplier * 1.55)
                playPauseIconSize: Theming.iconSizeXl
                color: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

                RevealAnim {
                    target: mediaPill
                    trigger: root.isOpen
                    fromScale: 0.85
                    delayBase: 120
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Sliders
import qs.Components.Visual
import qs.Modules.Bar.Popout.MediaPlayer.Components

Item {
    id: root

    readonly property var player: MatusMprisService.activePlayer
    readonly property string artUrl: player ? player.trackArtUrl : ""
    property bool revealActive: true
    // Open state used to replay the metadata entrance on every popout open.
    property bool isOpen: false

    signal focusRequested

    // Reset animations so the warm loader replays entrance on every open
    function resetEntrance() {
        titleAnim.reset()
        artistAnim.reset()
        albumAnim.reset()
    }

    function startEntrance() {
        titleAnim.start()
        artistAnim.start()
        albumAnim.start()
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        resetEntrance()
        Qt.callLater(startEntrance)
    }

    // Safety net in case construction happens while already open
    Component.onCompleted: {
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    implicitHeight: contentColumn.implicitHeight

    // Outer padding is handled by contentInner in MediaPlayer.qml
    Column {
        id: contentColumn

        width: parent.width
        spacing: Theming.spacingLg

        RowLayout {
            width: parent.width
            spacing: Theming.spacingLg

            Item {
                Layout.preferredWidth: 120 * Theming.paddingMultiplier
                Layout.preferredHeight: 120 * Theming.paddingMultiplier
                Layout.alignment: Qt.AlignTop

                ClippingRectangle {
                    anchors.fill: parent
                    radius: Theming.radiusMd
                    color: Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)

                    // Decode capped at 2x display size (120px square shown)
                    Image {
                        id: artImg

                        anchors.fill: parent
                        source: root.artUrl
                        sourceSize: Qt.size(240, 240)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        visible: status === Image.Ready
                    }

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "music_off"
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        font.pixelSize: Theming.iconSizeXXl
                        visible: artImg.status !== Image.Ready
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignCenter
                spacing: Theming.spacingSm

                MatusText {
                    id: titleText

                    text: root.player ? (root.player.trackTitle || "Unknown Track") : "No Player"
                    size: Theming.fontSizeHuge
                    // wght 800 — same maximum-bold axes as the dashboard clock digits
                    axes: ({
                            "wght": 800,
                            "wdth": 100
                        })
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap

                    PopAnim {
                        id: titleAnim

                        target: titleText
                        delayBase: 160
                    }
                }

                MatusText {
                    id: artistText

                    text: root.player ? (root.player.trackArtist || "Unknown Artist") : ""
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    size: Theming.fontSizeLarge
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    visible: text.length > 0

                    transform: Translate {
                        id: artistTranslate

                        x: Math.round(20 * Theming.fontMultiplier)
                    }

                    SlideAnim {
                        id: artistAnim

                        target: artistText
                        slide: artistTranslate
                        offset: Math.round(20 * Theming.fontMultiplier)
                        delayBase: 220
                    }
                }

                MatusText {
                    id: albumText

                    text: root.player ? (root.player.trackAlbum || "") : ""
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    size: Theming.fontSizeNormal
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    visible: text.length > 0

                    transform: Translate {
                        id: albumTranslate

                        x: Math.round(20 * Theming.fontMultiplier)
                    }

                    SlideAnim {
                        id: albumAnim

                        target: albumText
                        slide: albumTranslate
                        offset: Math.round(20 * Theming.fontMultiplier)
                        delayBase: 260
                    }
                }
            }
        }

        RowLayout {
            width: parent.width
            spacing: Theming.spacingMd

            MatusText {
                text: MatusMprisService.lengthStr(root.player ? root.player.position : 0)
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                size: Theming.fontSizeSmall
                Layout.topMargin: 1 // move slightly down
                Layout.alignment: Qt.AlignVCenter
            }

            MatusWaveSlider {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                revealActive: root.revealActive
                value: root.player ? root.player.position : 0
                from: 0
                to: root.player && root.player.lengthSupported ? Math.max(0.1, root.player.length) : 0.1
                isPlaying: root.player ? root.player.isPlaying : false
                seekEnabled: root.player ? root.player.canSeek && root.player.positionSupported : false
                onSeekRequested: function (pos) {
                    if (root.player && root.player.canSeek && root.player.positionSupported)
                        root.player.position = pos
                }
            }

            MatusText {
                text: MatusMprisService.lengthStr(root.player && root.player.lengthSupported ? root.player.length : 0)
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                size: Theming.fontSizeSmall
                Layout.alignment: Qt.AlignVCenter
                Layout.topMargin: 1 // move slightly down
            }
        }

        // Combined controls, player selector, and lyrics toggle row
        Item {
            width: parent.width
            height: mediaControlsPill.height

            MatusSplitButton {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                customWidth: 160 * Theming.paddingMultiplier
                menuWidth: 180 * Theming.paddingMultiplier
                mode: MatusSplitButton.Mode.TextOnly
                menuOnTop: true
                leftOpensMenu: false
                buttonHeight: Theming.rowHeightSlim

                model: {
                    if (MatusMprisService.availablePlayers.length === 0)
                        return ["No Player"]

                    var players = []
                    for (var i = 0; i < MatusMprisService.availablePlayers.length; i++)
                        players.push(MatusMprisService.availablePlayers[i].identity || "Player " + i)

                    return players
                }
                currentIndex: {
                    if (!root.player)
                        return 0

                    var idx = MatusMprisService.availablePlayers.indexOf(root.player)
                    return idx >= 0 ? idx : 0
                }
                onSelected: function (index) {
                    if (index >= 0 && index < MatusMprisService.availablePlayers.length) {
                        var clickedPlayer = MatusMprisService.availablePlayers[index]
                        if (clickedPlayer !== root.player) {
                            MatusMprisService.setActivePlayer(clickedPlayer)
                        }
                    }
                }
                onActionClicked: {
                    if (root.player) {
                        root.player.raise()
                        root.focusRequested()
                    }
                }
            }

            // Media control pill
            MediaControlsPill {
                id: mediaControlsPill

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                player: root.player
                revealActive: root.revealActive
            }
        }
    }
}

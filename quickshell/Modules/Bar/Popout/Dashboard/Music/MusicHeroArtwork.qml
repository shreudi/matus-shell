pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

Rectangle {
    id: root

    property bool isOpen: false
    property var player: null
    readonly property string artUrl: root.player ? (root.player.trackArtUrl || "") : ""
    readonly property bool isPlaying: root.player ? root.player.isPlaying : false
    readonly property string title: root.player ? (root.player.trackTitle || "No Media Playing") : "No Player"
    readonly property string artist: root.player ? (root.player.trackArtist || "Unknown Artist") : ""
    readonly property string album: root.player ? (root.player.trackAlbum || "") : ""
    readonly property string identity: root.player ? (root.player.identity || "Media Player") : "None"
    readonly property int sleeveWidth: Math.round(150 * Theming.paddingMultiplier)
    readonly property int artSize: Math.round(104 * Theming.paddingMultiplier)
    readonly property int vinylSize: Math.round(100 * Theming.paddingMultiplier)

    // Fired with player.raise() so the host can close the popout
    signal focusRequested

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

    onTitleChanged: {
        if (isOpen) {
            resetEntrance()
            Qt.callLater(startEntrance)
        }
    }

    radius: Theming.radiusLg
    color: Theming.primaryContainer

    RowLayout {
        anchors.fill: parent
        anchors.margins: Theming.spacingMd
        spacing: Theming.spacingLg

        // Left inner card: Vinyl record sleeve
        Rectangle {
            id: sleeveContainer

            Layout.preferredWidth: root.sleeveWidth
            Layout.fillHeight: true
            radius: Theming.radiusLg
            color: Theming.withAlpha(Theming.primary, MatusConfig.appearance.layerTransparency)

            transform: Translate {
                id: sleeveSlide
            }

            RevealAnim {
                target: sleeveContainer
                trigger: root.isOpen
                slide: sleeveSlide
                offset: -Math.round(20 * Theming.paddingMultiplier)
                delayBase: 40
            }

            Item {
                anchors.centerIn: parent
                width: root.artSize + Math.round(20 * Theming.paddingMultiplier)
                height: root.artSize

                // Peeking vinyl disc that spins during playback
                Item {
                    id: vinylDisc

                    x: root.isPlaying ? Math.round(22 * Theming.paddingMultiplier) : Math.round(8 * Theming.paddingMultiplier)
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.vinylSize
                    height: root.vinylSize
                    z: 1

                    Behavior on x {
                        MatusAnim {
                            type: MatusAnim.DefaultSpatial
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Theming.shadow
                        border.color: Theming.withAlpha(Theming.surfaceOn, 0.15)
                        border.width: 1

                        // Grooves
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * 0.82
                            height: width
                            radius: width / 2
                            color: "transparent"
                            border.color: Theming.withAlpha(Theming.surfaceOn, 0.05)
                            border.width: 1
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * 0.64
                            height: width
                            radius: width / 2
                            color: "transparent"
                            border.color: Theming.withAlpha(Theming.surfaceOn, 0.06)
                            border.width: 1
                        }

                        // Center label
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.round(38 * Theming.paddingMultiplier)
                            height: width
                            radius: width / 2
                            color: Theming.primary

                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.round(8 * Theming.paddingMultiplier)
                                height: width
                                radius: width / 2
                                color: Theming.surface
                            }
                        }
                    }

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        // Ambient spin, not in the preset ladder; scaled for user speed
                        duration: MatusMotion.scaledMs(6000)
                        loops: Animation.Infinite
                        running: root.isPlaying && root.isOpen
                    }
                }

                // Cover art jacket
                MatusMaskedImage {
                    id: jacket

                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.artSize
                    height: root.artSize
                    radius: Theming.radiusMd
                    color: Theming.surfaceContainerHigh
                    z: 2
                    source: root.isOpen ? root.artUrl : ""
                    sourceSize: Qt.size(240, 240)
                    cache: false
                    fallbackIcon: "album"
                    fallbackIconColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    fallbackIconSize: Theming.iconSizeXXl

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.player)
                                root.player.togglePlaying()
                        }
                    }
                }
            }
        }

        // Right side: Track metadata
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Theming.spacingXs

            // Track title
            MatusText {
                id: titleText

                text: root.title
                size: Theming.fontSizeHugeass
                color: Theming.primaryContainerOn
                axes: ({
                        "wght": 850,
                        "wdth": 100,
                        "slnt": -10
                    })
                elide: Text.ElideRight
                Layout.fillWidth: true
                Layout.topMargin: Math.round(12 * Theming.paddingMultiplier)
                maximumLineCount: 2
                wrapMode: Text.WordWrap

                PopAnim {
                    id: titleAnim

                    target: titleText
                    delayBase: 120
                }
            }

            // Artist subtitle
            MatusText {
                id: artistText

                text: root.artist
                color: Theming.withAlpha(Theming.primaryContainerOn, Theming.opacitySecondary)
                size: Theming.fontSizeLarge
                elide: Text.ElideRight
                Layout.fillWidth: true
                visible: text.length > 0

                transform: Translate {
                    id: artistTranslate

                    x: Math.round(16 * Theming.fontMultiplier)
                }

                SlideAnim {
                    id: artistAnim

                    target: artistText
                    slide: artistTranslate
                    offset: Math.round(16 * Theming.fontMultiplier)
                    delayBase: 180
                }
            }

            // Album caption
            MatusText {
                id: albumText

                text: root.album
                color: Theming.withAlpha(Theming.primaryContainerOn, Theming.opacityHint)
                size: Theming.fontSizeNormal
                elide: Text.ElideRight
                Layout.fillWidth: true
                visible: text.length > 0

                transform: Translate {
                    id: albumTranslate

                    x: Math.round(16 * Theming.fontMultiplier)
                }

                SlideAnim {
                    id: albumAnim

                    target: albumText
                    slide: albumTranslate
                    offset: Math.round(16 * Theming.fontMultiplier)
                    delayBase: 240
                }
            }

            Item {
                Layout.fillHeight: true
            }

            // Listening from <AppName>
            RowLayout {
                id: listeningRow

                Layout.fillWidth: true
                spacing: Math.round(4 * Theming.spacingMultiplier)
                Layout.bottomMargin: Math.round(10 * Theming.paddingMultiplier)

                transform: Translate {
                    id: listeningSlide
                }

                RevealAnim {
                    target: listeningRow
                    trigger: root.isOpen
                    slide: listeningSlide
                    offset: Math.round(16 * Theming.paddingMultiplier)
                    delayBase: 260
                }

                MatusText {
                    text: "Listening from"
                    color: Theming.withAlpha(Theming.primaryContainerOn, Theming.opacitySecondary)
                    size: Theming.fontSizeSmall
                }

                MatusText {
                    text: root.identity
                    color: Theming.primaryContainerOn
                    size: Theming.fontSizeSmall
                    axes: ({
                            "wght": 700
                        })

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.player) {
                                root.player.raise()
                                root.focusRequested()
                            }
                        }
                    }
                }
            }
        }
    }
}

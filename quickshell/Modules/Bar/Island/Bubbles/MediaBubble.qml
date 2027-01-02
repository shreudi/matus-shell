pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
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
    readonly property real pillInset: root.isMaterial ? Math.round(3 * Theming.paddingMultiplier) : 0
    readonly property real pillEdgePad: root.isMaterial ? root.pillInset : Math.round(4 * Theming.paddingMultiplier)
    readonly property real discGap: Math.round(2 * Theming.paddingMultiplier)
    readonly property real pillHeight: root.diameter - root.pillInset * 2
    readonly property real artSize: Math.max(Math.round(12 * Theming.paddingMultiplier), root.diameter - root.ringInset * 2 - Math.round((root.isMaterial ? 5 : 6) * Theming.paddingMultiplier))
    readonly property real btnSize: root.isMaterial ? Math.max(Math.round(18 * Theming.paddingMultiplier), root.pillHeight - Math.round(4 * Theming.paddingMultiplier)) : Math.max(Math.round(20 * Theming.paddingMultiplier), Math.round(root.diameter * 0.68))
    readonly property real playBtnSize: root.isMaterial ? (root.isPlaying ? Math.max(Math.round(22 * Theming.paddingMultiplier), root.pillHeight - Math.round(2 * Theming.paddingMultiplier)) : root.btnSize) : root.btnSize
    readonly property real controlsWidth: controlsPill.implicitWidth + root.pillEdgePad + root.discGap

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
                strokeWidth: Math.max(1, Math.round((root.isMaterial ? 2.8 : 2.2) * Theming.paddingMultiplier))
                ringColor: Theming.primary
                trackColor: root.isMaterial ? Theming.withAlpha(Theming.secondaryContainer, 0.85) : Theming.withAlpha(Theming.primary, 0.22)
            }

            Rectangle {
                anchors.centerIn: parent
                width: root.artSize
                height: width
                radius: width / 2
                color: root.isMaterial ? "transparent" : (root.hasTrack ? Theming.secondaryContainer : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover))

                // Material expressive tonal badge plate
                MaterialShape {
                    anchors.fill: parent
                    visible: root.isMaterial && !root.hasArt
                    shape: root.isPlaying ? MaterialShape.Shape.Cookie9Sided : (root.hasTrack ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Circle)
                    color: root.hasTrack ? Theming.primaryContainer : Theming.secondaryContainer

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                // Analytic SDF circle crop via discart.frag keeps the edge crisp under hoverScale/deformMatrix.
                Image {
                    id: artImage

                    anchors.fill: parent
                    visible: false
                    source: root.hasArt ? root.player.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    retainWhileLoading: true
                    smooth: true
                    mipmap: true
                    sourceSize: Qt.size(Math.round(root.artSize * Screen.devicePixelRatio * 1.25), Math.round(root.artSize * Screen.devicePixelRatio * 1.25))
                }

                ShaderEffectSource {
                    id: artTexSource

                    sourceItem: artImage
                    smooth: true
                    live: false
                }

                Connections {
                    function onStatusChanged() {
                        if (artImage.status === Image.Ready)
                            artTexSource.scheduleUpdate()
                    }

                    target: artImage
                }

                ShaderEffect {
                    property variant artTex: artTexSource
                    property real itemWidth: width
                    property real itemHeight: height

                    anchors.fill: parent
                    visible: root.hasArt
                    blending: true
                    fragmentShader: Qt.resolvedUrl("../../../../Shaders/qsb/discart.frag.qsb")

                    onStatusChanged: {
                        if (status === ShaderEffect.Error)
                            MatusLogger.error("MediaBubble", "Disc art shader error: " + log)
                    }
                }

                MatusIcon {
                    anchors.centerIn: parent
                    visible: !root.hasArt
                    text: root.hasTrack ? "music_note" : "music_off"
                    fill: root.isMaterial ? 1 : 0
                    font.pixelSize: Theming.iconSizeSm
                    color: root.isMaterial ? (root.hasTrack ? Theming.primaryContainerOn : Theming.secondaryContainerOn) : (root.hasTrack ? Theming.secondaryContainerOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint))
                    renderType: Text.CurveRendering
                }
            }
        }

        // Transport controls pill revealed on hover (MediaControlsPill-style in Material mode)
        Rectangle {
            id: controlsPill

            readonly property real padH: root.isMaterial ? Math.round(2 * Theming.paddingMultiplier) : 0

            x: root.isLeft ? root.pillEdgePad : (root.diameter + root.discGap)
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: controlsRow.implicitWidth + padH * 2
            implicitHeight: root.isMaterial ? root.pillHeight : controlsRow.implicitHeight
            radius: height / 2
            color: root.isMaterial ? Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency) : "transparent"
            opacity: root.isExpanded ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Row {
                id: controlsRow

                anchors.centerIn: parent
                spacing: Math.round((root.isMaterial ? 5 : 2) * Theming.spacingMultiplier)

                // Prev button (plain Circle at rest, Square on hover/press in Material mode)
                MatusIconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: "skip_previous"
                    iconFill: root.isMaterial ? 1 : 0
                    buttonSize: root.btnSize
                    iconSize: Theming.iconSizeSm
                    flat: !root.isMaterial
                    restShape: MaterialShape.Shape.Circle
                    morphShape: MaterialShape.Shape.Square
                    bgColor: root.isMaterial ? Theming.primaryContainer : "transparent"
                    hoverColor: root.isMaterial ? Theming.primary : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover)
                    rippleColor: root.isMaterial ? Theming.primaryOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress)
                    iconColor: root.isMaterial ? Theming.primaryContainerOn : Theming.surfaceOn
                    hoverIconColor: root.isMaterial ? Theming.primaryOn : Theming.surfaceOn
                    clickable: root.hasPlayer
                    onClicked: {
                        MatusSoundService.playUi("ui-click")
                        MatusMprisService.previousOrRewind()
                        playPauseHost.triggerSpin(180)
                    }
                }

                // Hero Play/Pause button: slow-spinning SoftBurst on primary while playing, upright Cookie6Sided on primaryContainer when paused
                Item {
                    id: playPauseHost

                    property real shapeRotation: 0
                    property real _spinBase: 0
                    readonly property bool _shouldSpin: root.visible && root.isExpanded && root.isMaterial && root.isPlaying

                    function triggerSpin(extra: real): void {
                        if (!root.isMaterial)
                            return
                        leapAnim.stop()
                        const current = playPauseHost.shapeRotation
                        const target = (Math.floor(current / 180) * 180) + extra
                        playPauseHost._spinBase = target
                        leapAnim.from = current
                        leapAnim.to = target
                        leapAnim.start()
                    }

                    anchors.verticalCenter: parent.verticalCenter
                    width: root.playBtnSize
                    height: root.playBtnSize
                    scale: playPauseMouse.pressed ? 0.92 : (playPauseMouse.containsMouse ? 1.1 : 1.0)

                    Behavior on width {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on height {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on scale {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Connections {
                        function onIsPlayingChanged() {
                            if (root.visible && root.isExpanded)
                                playPauseHost.triggerSpin(180)
                        }

                        function onIsExpandedChanged() {
                            if (root.visible && root.isExpanded && root.isPlaying)
                                playPauseHost.triggerSpin(360)
                        }

                        target: root
                    }

                    MatusAnim {
                        id: leapAnim

                        type: MatusAnim.DefaultSpatial
                        duration: MatusMotion.durationLong2
                        target: playPauseHost
                        property: "shapeRotation"
                    }

                    RotationAnimation {
                        id: spinAnim

                        target: playPauseHost
                        property: "shapeRotation"
                        from: playPauseHost._spinBase
                        to: playPauseHost._spinBase + 360
                        running: playPauseHost._shouldSpin && !leapAnim.running
                        direction: RotationAnimation.Clockwise
                        duration: MatusMotion.durationExtraLong4 * 10
                        loops: Animation.Infinite
                    }

                    MaterialShape {
                        anchors.fill: parent
                        visible: root.isMaterial
                        rotation: playPauseHost.shapeRotation
                        shape: root.isPlaying ? MaterialShape.Shape.SoftBurst : MaterialShape.Shape.Cookie6Sided
                        color: root.isPlaying ? Theming.primary : Theming.primaryContainer

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    MatusIcon {
                        anchors.centerIn: parent
                        text: root.isPlaying ? "pause" : "play_arrow"
                        fill: root.isMaterial ? 1 : 0
                        font.pixelSize: root.isMaterial ? Theming.iconSizeMd : Theming.iconSize
                        color: root.isMaterial ? (root.isPlaying ? Theming.primaryOn : Theming.primaryContainerOn) : Theming.primary
                        renderType: Text.CurveRendering

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    MouseArea {
                        id: playPauseMouse

                        anchors.fill: parent
                        enabled: root.hasPlayer
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            MatusSoundService.playUi("ui-click")
                            root.player.togglePlaying()
                        }
                    }
                }

                // Next button (plain Circle at rest, Square on hover/press in Material mode)
                MatusIconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: "skip_next"
                    iconFill: root.isMaterial ? 1 : 0
                    buttonSize: root.btnSize
                    iconSize: Theming.iconSizeSm
                    flat: !root.isMaterial
                    restShape: MaterialShape.Shape.Circle
                    morphShape: MaterialShape.Shape.Square
                    bgColor: root.isMaterial ? Theming.primaryContainer : "transparent"
                    hoverColor: root.isMaterial ? Theming.primary : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover)
                    rippleColor: root.isMaterial ? Theming.primaryOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress)
                    iconColor: root.isMaterial ? Theming.primaryContainerOn : Theming.surfaceOn
                    hoverIconColor: root.isMaterial ? Theming.primaryOn : Theming.surfaceOn
                    clickable: root.hasPlayer
                    onClicked: {
                        MatusSoundService.playUi("ui-click")
                        root.player.next()
                        playPauseHost.triggerSpin(180)
                    }
                }
            }
        }
    }
}

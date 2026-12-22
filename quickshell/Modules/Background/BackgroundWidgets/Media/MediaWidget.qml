pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// M3 Expressive media player widget (1x1, 1x2, 2x2, 1x3, shape, capsule, card)
BackgroundWidgetRoot {
    id: root

    property string sizeMode: "1x3"
    property string style: "material"
    property string backgroundMode: "art"
    property string coverShape: "Cookie9Sided"
    // Catalog previews: hide real album art behind the music-note fallback
    property bool preview: false
    // Preview placeholder palette: secondary-container chip, containerless full-bleed (1x1)
    readonly property color artPlaceholderBg: root.preview ? Theming.secondaryContainer : Theming.surfaceContainerHigh
    readonly property color artPlaceholderBgFull: root.preview ? "transparent" : Theming.surfaceContainerHigh
    readonly property color artPlaceholderIcon: root.preview ? Theming.secondaryContainerOn : Theming.withAlpha(root.onSurface, 0.45)

    readonly property bool isMaterial: root.style === "material"
    readonly property bool isBlur: root.style === "blur"
    readonly property bool isGlass: root.style === "glass"
    readonly property bool isBare: root.sizeMode === "shape"

    readonly property var player: MatusMprisService.activePlayer
    readonly property string artUrl: root.preview ? "" : (root.player && root.player.trackArtUrl ? root.player.trackArtUrl.toString() : "")
    readonly property string effectiveBgSource: {
        if (root.backgroundMode === "wallpaper")
            return MatusWallpaperService.stillImageUrl
        return root.artUrl
    }
    readonly property bool hasPlayer: !!root.player
    // Catalog previews: simulated playing state with placeholder metadata
    readonly property bool isPlaying: root.preview || (root.player ? root.player.isPlaying : false)
    readonly property string trackTitle: root.preview ? "Track Title" : (root.player ? (root.player.trackTitle || "Not Playing") : "No Media Player")
    readonly property string trackArtist: root.preview ? "Artist Name" : (root.player ? (root.player.trackArtist || "Play music to see metadata") : "Inactive")
    readonly property string playerIdentity: root.preview ? "Spotify" : (root.player && root.player.identity ? root.player.identity : "")
    readonly property real trackPos: root.preview ? 64 : (root.player && root.player.position ? root.player.position : 0)
    readonly property real trackLen: root.preview ? 195 : (root.player && root.player.length ? root.player.length : 0)

    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width

    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height

    // 1x3 is a thin strip, not a full grid cell tall
    readonly property real oneByThreeHeight: 72

    readonly property real cornerRadius: 26
    readonly property real cardRadius: {
        switch (root.sizeMode) {
        case "1x3":
        case "capsule":
            return Math.min(root._widgetWidth, root._widgetHeight) / 2
        case "2x2":
            return 48
        case "card":
            return 28
        default:
            return root.cornerRadius
        }
    }

    readonly property color onSurface: root.isMaterial ? Theming.primaryContainerOn : Theming.surfaceOn

    readonly property real dimOpacity: 0.65

    // Hairline card chrome — glass only (material and blur have zero borders)
    readonly property real cardBorderWidth: root.isGlass ? 1 : 0

    readonly property bool _seekPrimaryContainer: root.isBlur || root.isGlass
    property real _widgetWidth: cellWidth3
    property real _widgetHeight: oneByThreeHeight

    function _formatTime(seconds) {
        if (!seconds || isNaN(seconds) || seconds <= 0)
            return "0:00"
        var mins = Math.floor(seconds / 60)
        var secs = Math.floor(seconds % 60)
        return mins + ":" + (secs < 10 ? "0" : "") + secs
    }

    function _seekTo(seconds) {
        if (!root.preview && root.player && root.player.canSeek && root.player.positionSupported && isFinite(seconds) && seconds >= 0)
            root.player.position = seconds
    }

    implicitWidth: _widgetWidth
    implicitHeight: _widgetHeight
    width: implicitWidth
    height: implicitHeight
    state: root.sizeMode

    states: [
        State {
            name: "1x1"

            PropertyChanges {
                target: root
                _widgetWidth: root.cellWidth
                _widgetHeight: root.cellHeight
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: oneByOneContent
            }
        },
        State {
            name: "1x2"

            PropertyChanges {
                target: root
                _widgetWidth: root.cellWidth2
                _widgetHeight: root.cellHeight
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: oneByTwoContent
            }
        },
        State {
            name: "2x2"

            PropertyChanges {
                target: root
                _widgetWidth: root.cellWidth2
                _widgetHeight: root.cellHeight2
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: twoByTwoContent
            }
        },
        State {
            name: "1x3"

            PropertyChanges {
                target: root
                _widgetWidth: root.cellWidth3
                _widgetHeight: root.oneByThreeHeight
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: oneByThreeContent
            }
        },
        State {
            name: "shape"

            PropertyChanges {
                target: root
                _widgetWidth: 248
                _widgetHeight: 300
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: shapeContent
            }
        },
        State {
            name: "capsule"

            PropertyChanges {
                target: root
                _widgetWidth: 92
                _widgetHeight: 316
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: capsuleContent
            }
        },
        State {
            name: "card"

            PropertyChanges {
                target: root
                _widgetWidth: 276
                _widgetHeight: 416
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: cardContent
            }
        }
    ]

    Behavior on _widgetWidth {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    Behavior on _widgetHeight {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    // Style backdrop: ambient wallpaper/art (glass), flat M3 surface (material) or live dither blur (blur)
    Loader {
        anchors.fill: parent
        active: !root.isBare
        sourceComponent: root.isMaterial ? materialBackdrop : (root.isBlur ? blurBackdrop : glassBackdrop)
    }

    // Shared size-mode content loader, driven by root.state
    Loader {
        id: contentLoader

        anchors.fill: parent
        sourceComponent: oneByThreeContent
    }

    // Glass: ambient blurred album art or wallpaper (configurable via backgroundMode) + specular glare
    Component {
        id: glassBackdrop

        ClippingRectangle {
            anchors.fill: parent
            radius: root.cardRadius
            color: Theming.surfaceContainer

            Image {
                id: bgArtSource

                anchors.fill: parent
                source: root.effectiveBgSource
                sourceSize: Qt.size(480, 480)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: root.backgroundMode === "wallpaper"
                visible: false
            }

            MultiEffect {
                anchors.fill: parent
                source: bgArtSource
                blurEnabled: true
                blur: 1.0
                saturation: root.backgroundMode === "wallpaper" ? 0.20 : 0.35
                brightness: root.backgroundMode === "wallpaper" ? -0.20 : -0.25
                visible: root.effectiveBgSource !== ""
                opacity: 0.70
            }

            Rectangle {
                anchors.fill: parent
                color: Theming.withAlpha(Theming.surfaceContainer, root.effectiveBgSource !== "" ? 0.65 : 0.95)
                radius: root.cardRadius
            }

            Rectangle {
                anchors.fill: parent
                radius: root.cardRadius
                border.width: root.cardBorderWidth
                border.color: Theming.withAlpha(Theming.primary, 0.18)
                gradient: Gradient {
                    orientation: Gradient.Vertical

                    GradientStop {
                        position: 0.0
                        color: Theming.withAlpha("#ffffff", 0.14)
                    }

                    GradientStop {
                        position: 0.4
                        color: Theming.withAlpha("#ffffff", 0.02)
                    }

                    GradientStop {
                        position: 1.0
                        color: Theming.withAlpha("#000000", 0.35)
                    }
                }
            }
        }
    }

    // Material: flat M3 surface, zero borders/glare
    Component {
        id: materialBackdrop

        Rectangle {
            anchors.fill: parent
            radius: root.cardRadius
            color: Theming.primaryContainer
        }
    }

    // Blur: real-time bokeh dither blur aligned to the wallpaper under the widget
    Component {
        id: blurBackdrop

        Item {
            anchors.fill: parent

            MatusDitherBlur {
                anchors.fill: parent
                cornerRadius: root.cardRadius
                canvasX: root.visualCanvasX
                canvasY: root.visualCanvasY
                screenWidth: root.screenWidth
                screenHeight: root.screenHeight
                visualScale: root.effectiveScale
            }

            Rectangle {
                anchors.fill: parent
                radius: root.cardRadius
                color: Theming.withAlpha("#ffffff", 0.12)
            }
        }
    }

    // 1x1 compact art tile
    Component {
        id: oneByOneContent

        // Supersampled ClippingRectangle (Images pattern): the clip FBO renders at
        // holder-expanded size, so art and controls stay crisp under wrapper scale.
        // Inner absolutes are in holder coordinates, hence xrenderScale throughout.
        MatusSupersampled {
            anchors.fill: parent
            renderScale: root.renderScale

            // Single clip: plain Image + fallback inside the ClippingRectangle (no nested MatusMaskedImage FBO)
            ClippingRectangle {
                anchors.fill: parent
                radius: root.cornerRadius * root.renderScale
                color: root.artPlaceholderBgFull

                // Full-bleed album art thumbnail
                Image {
                    id: oneByOneArt

                    anchors.fill: parent
                    source: root.artUrl
                    sourceSize: Qt.size(Math.ceil(Math.max(1, width)), Math.ceil(Math.max(1, height)))
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    smooth: true
                    mipmap: true
                    visible: status === Image.Ready
                }

                MatusIcon {
                    anchors.centerIn: parent
                    text: root.hasPlayer ? "music_note" : "music_off"
                    font.pixelSize: Math.round(root.cellHeight * 0.35 * root.renderScale)
                    fill: 1
                    color: Theming.withAlpha(root.onSurface, 0.40)
                    visible: oneByOneArt.status !== Image.Ready && !root.preview && root.hasPlayer
                }

                // Bottom gradient scrim for control contrast
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 54 * root.renderScale
                    visible: oneByOneArt.status === Image.Ready
                    gradient: Gradient {
                        orientation: Gradient.Vertical

                        GradientStop {
                            position: 0.0
                            color: "transparent"
                        }

                        GradientStop {
                            position: 1.0
                            color: Theming.withAlpha("#000000", 0.85)
                        }
                    }
                }

                // Overlay transport pill (matches 1x3: bare skips inside pill, cookie play button centered on top)
                MediaTransportPill {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: 11 * root.renderScale
                    visible: root.preview || root.hasPlayer
                    player: root.player
                    preview: root.preview
                    previewPlaying: root.isPlaying
                    usePrimaryContainer: root._seekPrimaryContainer
                    scaleFactor: root.renderScale
                    pillWidth: 112
                    pillHeight: 32
                    sideMargin: 6
                    seekSize: 28
                    seekIconSize: 16
                    cookieSize: 40
                    cookieIconSize: 19
                }

                // Empty state (no player)
                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 4 * root.renderScale
                    visible: !root.preview && !root.hasPlayer

                    MatusIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "music_off"
                        font.pixelSize: 28 * root.renderScale
                        color: Theming.withAlpha(root.onSurface, 0.45)
                    }

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        text: "No Media"
                        size: Theming.fontSizeSmaller * root.renderScale
                        color: Theming.withAlpha(root.onSurface, 0.50)
                    }
                }
            }
        }
    }

    // 1x2 horizontal media card
    Component {
        id: oneByTwoContent

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            anchors.topMargin: 9
            anchors.bottomMargin: 11
            spacing: 0

            MatusText {
                Layout.fillWidth: true
                text: root.trackTitle
                size: 15
                weight: MatusText.Weight.Bold
                color: root.onSurface
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }

            MatusText {
                Layout.fillWidth: true
                Layout.topMargin: 2
                text: root.trackArtist
                size: 12
                color: Theming.withAlpha(root.onSurface, root.dimOpacity)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }

            // Cookie skips flanking the wide pill play/pause button
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 6
                spacing: 12
                visible: root.preview || root.hasPlayer

                MediaSeekButton {
                    usePrimaryContainer: root._seekPrimaryContainer
                    player: root.player
                    preview: root.preview
                    direction: "previous"
                    buttonSize: 32
                    iconSize: 15
                }

                MediaPlaybackButton {
                    Layout.preferredWidth: 84
                    buttonHeight: 32
                    iconSize: 16
                    player: root.player
                    preview: root.preview
                    previewPlaying: root.isPlaying
                }

                MediaSeekButton {
                    usePrimaryContainer: root._seekPrimaryContainer
                    player: root.player
                    preview: root.preview
                    direction: "next"
                    buttonSize: 32
                    iconSize: 15
                }
            }

            MatusText {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 5
                visible: root.preview || root.hasPlayer
                text: root._formatTime(root.trackPos) + " / " + root._formatTime(root.trackLen)
                size: 12
                color: Theming.withAlpha(root.onSurface, 0.85)
            }

            Item {
                Layout.fillHeight: true
            }

            MediaSquiggleSlider {
                Layout.fillWidth: true
                Layout.preferredHeight: 13
                Layout.topMargin: 6
                Layout.leftMargin: 34
                Layout.rightMargin: 34
                visible: root.preview || root.hasPlayer
                thumbSize: 12
                pixelScale: root.renderScale
                waveColor: Theming.withAlpha(root.onSurface, 0.38)
                trackColor: Theming.withAlpha(root.onSurface, 0.95)
                thumbColor: root.onSurface
                isPlaying: root.isPlaying
                position: root.trackPos
                duration: root.trackLen
                canSeek: !root.preview && root.player ? root.player.canSeek && root.player.positionSupported : false
                onSeekRequested: position => root._seekTo(position)
            }
        }
    }

    // 2x2 square card
    Component {
        id: twoByTwoContent

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            anchors.topMargin: 16
            anchors.bottomMargin: 14
            spacing: 0

            // Stadium-shaped hero album art
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 118
                Layout.leftMargin: 12
                Layout.rightMargin: 12

                MatusSupersampled {
                    anchors.fill: parent
                    renderScale: root.renderScale

                    MatusMaskedImage {
                        id: twoByTwoArt

                        anchors.fill: parent
                        radius: Math.min(width, height) / 2
                        color: root.preview ? Theming.secondary : root.artPlaceholderBg
                        source: root.artUrl
                        sourceSize: Qt.size(Math.ceil(Math.max(1, width)), Math.ceil(Math.max(1, height)))
                        fallbackIcon: root.preview ? "" : (root.hasPlayer ? "music_note" : "music_off")
                        fallbackIconColor: root.artPlaceholderIcon
                        fallbackIconSize: 40 * root.renderScale

                        // Bottom scrim for overlay text contrast (real art only)
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 56 * root.renderScale
                            visible: !root.preview && root.hasPlayer && twoByTwoArt.status === Image.Ready
                            gradient: Gradient {
                                orientation: Gradient.Vertical

                                GradientStop {
                                    position: 0.0
                                    color: "transparent"
                                }

                                GradientStop {
                                    position: 1.0
                                    color: Theming.withAlpha("#000000", 0.45)
                                }
                            }
                        }

                        // Title and artist overlaid on the artwork, centered;
                        // only with a loaded cover (or preview placeholder)
                        ColumnLayout {
                            width: parent.width - 36 * root.renderScale
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: root.preview ? Math.round((parent.height - height) / 2) : Math.round(parent.height - height - 12 * root.renderScale)
                            spacing: 1 * root.renderScale
                            visible: root.preview || (root.hasPlayer && twoByTwoArt.status === Image.Ready)

                            MatusText {
                                Layout.fillWidth: true
                                text: root.trackTitle
                                size: Theming.fontSizeNormal * root.renderScale
                                weight: MatusText.Weight.DemiBold
                                color: root.preview ? Theming.secondaryOn : Theming.primary
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                            }

                            MatusText {
                                Layout.fillWidth: true
                                text: root.trackArtist
                                size: Theming.fontSizeSmaller * root.renderScale
                                color: root.preview ? Theming.withAlpha(Theming.secondaryOn, 0.8) : Theming.withAlpha(Theming.primary, 0.8)
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            // Circle skips flanking the cookie play/pause button
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 14
                spacing: 16
                visible: root.preview || root.hasPlayer

                MediaSeekButton {
                    usePrimaryContainer: root._seekPrimaryContainer
                    player: root.player
                    preview: root.preview
                    direction: "previous"
                    cookie: false
                    buttonSize: 42
                    iconSize: 19
                }

                MediaPlaybackCircleButton {
                    player: root.player
                    preview: root.preview
                    previewPlaying: root.isPlaying
                    buttonSize: 52
                    iconSize: 24
                }

                MediaSeekButton {
                    usePrimaryContainer: root._seekPrimaryContainer
                    player: root.player
                    preview: root.preview
                    direction: "next"
                    cookie: false
                    buttonSize: 42
                    iconSize: 19
                }
            }

            Item {
                Layout.fillHeight: true
            }

            MediaSquiggleSlider {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                Layout.topMargin: 10
                visible: root.preview || root.hasPlayer
                pixelScale: root.renderScale
                waveColor: Theming.withAlpha(root.onSurface, 0.38)
                trackColor: Theming.withAlpha(root.onSurface, 0.95)
                thumbColor: root.onSurface
                isPlaying: root.isPlaying
                position: root.trackPos
                duration: root.trackLen
                canSeek: !root.preview && root.player ? root.player.canSeek && root.player.positionSupported : false
                onSeekRequested: position => root._seekTo(position)
            }

            MatusText {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 5
                visible: root.preview || root.hasPlayer
                text: root._formatTime(root.trackPos) + " / " + root._formatTime(root.trackLen)
                size: Theming.fontSizeSmall
                color: Theming.withAlpha(root.onSurface, 0.85)
            }
        }
    }

    // 1x3 wide pill card
    Component {
        id: oneByThreeContent

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 14
            spacing: 14

            // Circular album art
            Item {
                Layout.preferredWidth: 54
                Layout.preferredHeight: 54
                Layout.alignment: Qt.AlignVCenter

                MatusSupersampled {
                    anchors.fill: parent
                    renderScale: root.renderScale

                    MatusMaskedImage {
                        anchors.fill: parent
                        radius: Math.min(width, height) / 2
                        color: root.artPlaceholderBg
                        source: root.artUrl
                        sourceSize: Qt.size(Math.ceil(Math.max(1, width)), Math.ceil(Math.max(1, height)))
                        fallbackIcon: root.preview || root.hasPlayer ? "music_note" : "music_off"
                        fallbackIconColor: root.artPlaceholderIcon
                        fallbackIconSize: 22 * root.renderScale
                    }
                }
            }

            // Track metadata
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 1

                MatusText {
                    Layout.fillWidth: true
                    text: root.trackTitle
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.DemiBold
                    color: root.onSurface
                    elide: Text.ElideRight
                }

                MatusText {
                    Layout.fillWidth: true
                    text: root.trackArtist
                    size: Theming.fontSizeSmaller
                    color: Theming.withAlpha(root.onSurface, root.dimOpacity)
                    elide: Text.ElideRight
                }
            }

            // Tertiary pill with flat skips; the cookie play button
            // overlaps the pill center, larger than the pill itself.
            MediaTransportPill {
                Layout.alignment: Qt.AlignVCenter
                visible: root.preview || root.hasPlayer
                player: root.player
                preview: root.preview
                previewPlaying: root.isPlaying
                usePrimaryContainer: root._seekPrimaryContainer
            }
        }
    }

    // Bare shaped album art variant with per-track morphing M3 silhouette
    Component {
        id: shapeContent

        Item {
            id: shapeRoot

            anchors.fill: parent

            // Supersampled morphing album art shape
            Item {
                id: blobWrap

                x: 8
                y: 4
                width: shapeRoot.width - 16
                height: width

                MatusSupersampled {
                    anchors.fill: parent
                    renderScale: root.renderScale

                    ClippingMaterialShape {
                        anchors.fill: parent
                        shape: root.coverShape
                        morphDuration: MatusMotion.durationSlowSpatial
                        color: root.artPlaceholderBg

                        Image {
                            id: shapeArt

                            anchors.fill: parent
                            source: root.artUrl
                            sourceSize: Qt.size(Math.ceil(Math.max(1, width)), Math.ceil(Math.max(1, height)))
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            smooth: true
                            mipmap: true
                            visible: status === Image.Ready
                        }

                        MatusIcon {
                            anchors.centerIn: parent
                            text: root.preview || root.hasPlayer ? "music_note" : "music_off"
                            font.pixelSize: Math.round(blobWrap.width * 0.32 * root.renderScale)
                            fill: 1
                            color: root.artPlaceholderIcon
                            visible: shapeArt.status !== Image.Ready
                        }
                    }
                }
            }

            // Floating play/pause button overlapping bottom-right of the shape
            MediaPlaybackCircleButton {
                x: Math.round(blobWrap.x + blobWrap.width * 0.8 - width / 2)
                y: Math.round(blobWrap.y + blobWrap.height * 0.8 - height / 2)
                player: root.player
                preview: root.preview
                previewPlaying: root.isPlaying
                buttonSize: 56
                iconSize: 26
                playingScale: 1.08
                z: 2
            }

            // Bottom-left shadowed metadata and wavy progress
            ColumnLayout {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: shapeSkips.left
                anchors.rightMargin: 8
                y: blobWrap.y + blobWrap.height + 10
                spacing: 2

                MatusText {
                    Layout.fillWidth: true
                    text: root.trackTitle
                    size: 16
                    weight: MatusText.Weight.DemiBold
                    color: Theming.surfaceOn
                    style: Text.Raised
                    styleColor: Theming.withAlpha(Theming.shadow, 0.75)
                    elide: Text.ElideRight
                }

                MatusText {
                    Layout.fillWidth: true
                    text: root.trackArtist
                    size: 12
                    color: Theming.withAlpha(Theming.surfaceOn, 0.82)
                    style: Text.Raised
                    styleColor: Theming.withAlpha(Theming.shadow, 0.65)
                    elide: Text.ElideRight
                }

                MediaSquiggleSlider {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 12
                    visible: root.preview || root.hasPlayer
                    lineWidth: 3
                    waveAmplitude: 2
                    waveLength: 18
                    thumbSize: 0
                    pixelScale: root.renderScale
                    waveColor: Theming.withAlpha(Theming.surfaceOn, 0.95)
                    trackColor: Theming.withAlpha(Theming.surfaceOn, 0.28)
                    thumbColor: "transparent"
                    isPlaying: root.isPlaying
                    position: root.trackPos
                    duration: root.trackLen
                    canSeek: !root.preview && root.player ? root.player.canSeek && root.player.positionSupported : false
                    onSeekRequested: position => root._seekTo(position)
                }
            }

            // Bottom-right circular/morphing skip controls
            RowLayout {
                id: shapeSkips

                anchors.right: parent.right
                anchors.rightMargin: 10
                y: blobWrap.y + blobWrap.height + 10
                spacing: 6
                visible: root.preview || root.hasPlayer

                MediaSeekButton {
                    usePrimaryContainer: true
                    player: root.player
                    preview: root.preview
                    direction: "previous"
                    cookie: true
                    buttonSize: 38
                    iconSize: 18
                }

                MediaSeekButton {
                    usePrimaryContainer: true
                    player: root.player
                    preview: root.preview
                    direction: "next"
                    cookie: true
                    buttonSize: 38
                    iconSize: 18
                }
            }
        }
    }

    // Tall vertical capsule variant with rotated metadata and wavy progress
    Component {
        id: capsuleContent

        Item {
            id: capsuleRoot

            anchors.fill: parent

            // Circular album art at top
            Item {
                id: capArt

                anchors.horizontalCenter: parent.horizontalCenter
                y: 12
                width: capsuleRoot.width - 24
                height: width

                MatusSupersampled {
                    anchors.fill: parent
                    renderScale: root.renderScale

                    MatusMaskedImage {
                        anchors.fill: parent
                        radius: Math.min(width, height) / 2
                        color: root.artPlaceholderBg
                        source: root.artUrl
                        sourceSize: Qt.size(Math.ceil(Math.max(1, width)), Math.ceil(Math.max(1, height)))
                        fallbackIcon: root.preview || root.hasPlayer ? "music_note" : "music_off"
                        fallbackIconColor: root.artPlaceholderIcon
                        fallbackIconSize: Math.round(capArt.width * 0.4 * root.renderScale)
                    }
                }
            }

            // Rotated track metadata and wavy progress running vertically
            Item {
                readonly property real _spanFrom: capArt.y + capArt.height + 14
                readonly property real _spanTo: capNext.y - 14

                x: Math.round(capsuleRoot.width / 2 - width / 2)
                y: Math.round((_spanFrom + _spanTo) / 2 - height / 2)
                width: Math.max(0, _spanTo - _spanFrom)
                height: 54
                rotation: -90

                ColumnLayout {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    spacing: 2

                    MatusText {
                        Layout.fillWidth: true
                        text: root.trackTitle
                        size: 13
                        weight: MatusText.Weight.DemiBold
                        color: root.onSurface
                        elide: Text.ElideRight
                    }

                    MatusText {
                        Layout.fillWidth: true
                        text: root.trackArtist
                        size: 11
                        color: Theming.withAlpha(root.onSurface, root.dimOpacity)
                        elide: Text.ElideRight
                    }

                    MediaSquiggleSlider {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 10
                        visible: root.preview || root.hasPlayer
                        lineWidth: 3
                        waveAmplitude: 2
                        waveLength: 18
                        thumbSize: 0
                        pixelScale: root.renderScale
                        waveColor: Theming.withAlpha(root.onSurface, 0.9)
                        trackColor: Theming.withAlpha(root.onSurface, 0.22)
                        thumbColor: "transparent"
                        isPlaying: root.isPlaying
                        position: root.trackPos
                        duration: root.trackLen
                        canSeek: false
                    }
                }
            }

            // Skip next above large play/pause button
            MediaSeekButton {
                id: capNext

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: capPlay.top
                anchors.bottomMargin: 8
                visible: root.preview || root.hasPlayer
                usePrimaryContainer: root._seekPrimaryContainer
                player: root.player
                preview: root.preview
                direction: "next"
                cookie: true
                buttonSize: 42
                iconSize: 19
            }

            MediaPlaybackCircleButton {
                id: capPlay

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 14
                visible: root.preview || root.hasPlayer
                player: root.player
                preview: root.preview
                previewPlaying: root.isPlaying
                buttonSize: capsuleRoot.width - 30
                iconSize: 26
                playingScale: 1.06
            }
        }
    }

    // Vertical rounded card variant with source badge, wavy seek, and centered transport
    Component {
        id: cardContent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 0

            // Square rounded album art with optional player source pill badge
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: width

                MatusSupersampled {
                    anchors.fill: parent
                    renderScale: root.renderScale

                    MatusMaskedImage {
                        anchors.fill: parent
                        radius: 22 * root.renderScale
                        color: root.artPlaceholderBg
                        source: root.artUrl
                        sourceSize: Qt.size(Math.ceil(Math.max(1, width)), Math.ceil(Math.max(1, height)))
                        fallbackIcon: root.preview || root.hasPlayer ? "music_note" : "music_off"
                        fallbackIconColor: root.artPlaceholderIcon
                        fallbackIconSize: Math.round(width * 0.32)
                    }
                }

                Rectangle {
                    visible: root.playerIdentity !== ""
                    x: 10
                    y: 10
                    width: cardSrcLabel.implicitWidth + 18
                    height: 24
                    radius: 12
                    color: Theming.withAlpha(Theming.surfaceContainer, 0.85)

                    MatusText {
                        id: cardSrcLabel

                        anchors.centerIn: parent
                        text: root.playerIdentity
                        size: 11
                        color: Theming.surfaceOn
                    }
                }
            }

            // Track title and artist
            MatusText {
                Layout.fillWidth: true
                Layout.topMargin: 12
                text: root.trackTitle
                size: 16
                weight: MatusText.Weight.DemiBold
                color: root.onSurface
                elide: Text.ElideRight
            }

            MatusText {
                Layout.fillWidth: true
                Layout.topMargin: 1
                text: root.trackArtist
                size: 12
                color: Theming.withAlpha(root.onSurface, root.dimOpacity)
                elide: Text.ElideRight
            }

            Item {
                Layout.fillHeight: true
            }

            // Wavy seek slider with elapsed/total timestamps
            MediaSquiggleSlider {
                Layout.fillWidth: true
                Layout.preferredHeight: 14
                visible: root.preview || root.hasPlayer
                pixelScale: root.renderScale
                waveColor: Theming.withAlpha(root.onSurface, 0.95)
                trackColor: Theming.withAlpha(root.onSurface, 0.24)
                thumbColor: root.onSurface
                isPlaying: root.isPlaying
                position: root.trackPos
                duration: root.trackLen
                canSeek: !root.preview && root.player ? root.player.canSeek && root.player.positionSupported : false
                onSeekRequested: position => root._seekTo(position)
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 3
                visible: root.preview || root.hasPlayer

                MatusText {
                    text: root._formatTime(root.trackPos)
                    size: 11
                    color: Theming.withAlpha(root.onSurface, root.dimOpacity)
                }

                Item {
                    Layout.fillWidth: true
                }

                MatusText {
                    text: root._formatTime(root.trackLen)
                    size: 11
                    color: Theming.withAlpha(root.onSurface, root.dimOpacity)
                }
            }

            // Centered transport row (prev, play/pause pill, next)
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 10
                spacing: 12
                visible: root.preview || root.hasPlayer

                MediaSeekButton {
                    usePrimaryContainer: root._seekPrimaryContainer
                    player: root.player
                    preview: root.preview
                    direction: "previous"
                    cookie: false
                    buttonSize: 38
                    iconSize: 18
                }

                MediaPlaybackButton {
                    Layout.preferredWidth: 72
                    buttonHeight: 46
                    iconSize: 22
                    player: root.player
                    preview: root.preview
                    previewPlaying: root.isPlaying
                }

                MediaSeekButton {
                    usePrimaryContainer: root._seekPrimaryContainer
                    player: root.player
                    preview: root.preview
                    direction: "next"
                    cookie: false
                    buttonSize: 38
                    iconSize: 18
                }
            }
        }
    }
}

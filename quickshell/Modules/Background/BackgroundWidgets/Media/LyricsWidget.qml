pragma ComponentBehavior: Bound

import "../../../Bar/Popout/Dashboard/Music/LyricsLayout.js" as LyricsModel
import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components
import qs.Modules.Bar.Popout.Dashboard.Music

// Desktop lyrics widget displaying synced/unsynced lyrics with native font sizing and alignment
Item {
    id: root

    property int fontSize: MatusConfig.backgroundWidgets.lyrics.fontSize || 20
    property string size: (MatusConfig.backgroundWidgets.lyrics.size || "medium").toString()
    property bool showBackground: MatusConfig.backgroundWidgets.lyrics.showBackground ?? true
    property string backgroundType: MatusConfig.backgroundWidgets.lyrics.backgroundType || "default"
    property string alignment: MatusConfig.backgroundWidgets.lyrics.alignment || "center"
    property bool invertColors: MatusConfig.backgroundWidgets.lyrics.invertColors ?? false
    property bool locked: true
    // Catalog previews: simulated lyrics instead of the live service feed
    property bool preview: false

    // Simulated playback for edit mode / previews: real LyricsLine rendering off a fake clock
    readonly property bool _simulating: root.preview || MatusEditMode.active
    readonly property var _simTexts: ["this is a lyrics widget", "it sings the words you hear", "when a song is playing", "it lights up line by line", "but no song is playing", "so we're making this up", "la la la, still no music", "best widget on the desktop"]
    readonly property int _simLineMs: MatusMotion.durationExtraLong1 * 4
    readonly property real _simLineSec: root._simLineMs / 1000
    readonly property var _simItems: LyricsModel.buildItems(root._simTexts.map((text, i) => ({
                "t": i * root._simLineSec,
                "e": (i + 1) * root._simLineSec,
                "x": text,
                "parts": [
                    {
                        "x": text,
                        "t": i * root._simLineSec,
                        "e": (i + 1) * root._simLineSec,
                        "side": 0
                    }
                ]
            })), LyricsModel.metrics.breakGap)
    readonly property var _simPalette: Theming.rolePalette(root.invertColors)
    property real _simTime: 0
    readonly property int _simCentre: Math.min(root._simTexts.length - 1, Math.floor(root._simTime / root._simLineSec))

    readonly property var _player: MatusMprisService.activePlayer

    readonly property string _artUrl: root._player && root._player.trackArtUrl ? root._player.trackArtUrl.toString() : ""

    readonly property bool _hasArt: root._artUrl.length > 0

    readonly property real _screenWidth: root.Window.window ? root.Window.window.width : Screen.width

    readonly property real _screenHeight: root.Window.window ? root.Window.window.height : Screen.height

    readonly property real _canvasX: {
        const p1 = root.parent
        const p2 = p1 ? p1.parent : null
        const p3 = p2 ? p2.parent : null
        const p4 = p3 ? p3.parent : null
        return (p4 ? p4.x : 0) + (p3 ? p3.x : 0) + (p2 ? p2.x : 0) + (p1 ? p1.x : 0) + root.x
    }

    readonly property real _canvasY: {
        const p1 = root.parent
        const p2 = p1 ? p1.parent : null
        const p3 = p2 ? p2.parent : null
        const p4 = p3 ? p3.parent : null
        return (p4 ? p4.y : 0) + (p3 ? p3.y : 0) + (p2 ? p2.y : 0) + (p1 ? p1.y : 0) + root.y
    }

    readonly property string _borderColorRole: MatusConfig.backgroundWidgets.borderColorRole || "adaptive"
    readonly property bool _hasExplicitBorderColor: root._borderColorRole === "outline" || root._borderColorRole === "primary" || root._borderColorRole === "secondary" || root._borderColorRole === "tertiary" || root._borderColorRole === "surfaceOn"
    readonly property real _outerBorderWidth: MatusConfig.backgroundWidgets.showBorders ? Math.max(1, Math.min(4, Math.round(MatusConfig.backgroundWidgets.borderWidth))) : 0
    readonly property color _cardBorderColor: root._hasExplicitBorderColor ? Theming.withAlpha(Theming.roleColor(root._borderColorRole), root._borderColorRole === "outline" ? 0.45 : 0.55) : (root.backgroundType === "default" ? Theming.withAlpha(Theming.outline, 0.45) : (root.backgroundType === "blur" ? Theming.withAlpha(Theming.primary, 0.32) : Theming.withAlpha(Theming.surfaceOn, 0.14)))

    readonly property real _cornerRadius: 26

    readonly property real _linePitch: Math.ceil(root.fontSize * 1.25) + 18

    readonly property real _targetWidth: Math.max(380, Math.round(root.fontSize * 21))

    readonly property real _targetHeight: {
        switch (root.size.toLowerCase()) {
        case "small":
        case "3":
            return Math.round(root._linePitch * 3.5 + 40)
        case "large":
        case "7":
            return Math.round(root._linePitch * 7.5 + 40)
        case "medium":
        case "5":
        default:
            return Math.round(root._linePitch * 5.5 + 40)
        }
    }

    function _simFollow() {
        const transcript = simTranscript
        if (!transcript || transcript.count === 0)
            return
        const centre = root._simCentre
        const oldY = transcript.contentY
        transcript.cancelFlick()
        transcript.positionViewAtIndex(centre, ListView.Center)
        const delta = transcript.contentY - oldY
        const wrapped = Math.abs(delta) > transcript.height
        for (const row of transcript.contentItem.children) {
            if (!row.push || row.index < 0)
                continue
            if (wrapped) {
                row.settle()
                continue
            }
            const lag = Math.abs(centre - row.index)
            row.push(delta, Math.min(lag, LyricsModel.metrics.trackMaxPush) * row.moveDuration * LyricsModel.metrics.trackPushShare)
        }
    }

    implicitWidth: root._targetWidth
    implicitHeight: root._targetHeight
    width: implicitWidth
    height: implicitHeight
    opacity: 0.0
    scale: 0.9

    Component.onCompleted: Qt.callLater(popAnim.start)

    on_SimCentreChanged: root._simFollow()
    on_SimulatingChanged: {
        if (root._simulating)
            Qt.callLater(root._simFollow)
    }

    PopAnim {
        id: popAnim

        target: root
    }

    // Soft drop shadow (zero-FBO analytical shadow when card backdrop is enabled)
    BackgroundWidgetShadow {
        active: root.showBackground
        radius: root._cornerRadius
    }

    // Card background loader
    Loader {
        id: backdropLoader

        anchors.fill: parent
        active: root.showBackground
        sourceComponent: {
            if (root.backgroundType === "blur")
                return blurBackdrop
            if (root.backgroundType === "shadow")
                return shadowBackdrop
            if (root.backgroundType === "art")
                return artBackdrop
            return defaultBackdrop
        }
    }

    // Outer border overlay when card backdrop is enabled
    Rectangle {
        anchors.fill: parent
        radius: root._cornerRadius
        color: "transparent"
        border.width: root._outerBorderWidth
        border.color: root._cardBorderColor
        visible: root.showBackground && root._outerBorderWidth > 0
    }

    // Main lyrics viewport
    Item {
        id: contentArea

        anchors.fill: parent
        anchors.leftMargin: root.showBackground ? 16 : 4
        anchors.rightMargin: root.showBackground ? 16 : 4
        anchors.topMargin: root.showBackground ? 12 : 2
        anchors.bottomMargin: root.showBackground ? 12 : 2
        enabled: root.locked

        // Simulated lyrics (edit mode / preview): real LyricsLine rows off a fake clock,
        // so sweep, depth blur and push/settle springs match the live view exactly
        Item {
            id: simViewport

            anchors.fill: parent
            visible: root._simulating

            LyricsLineMeasure {
                id: simBoldMetrics

                size: root.fontSize
                weight: MatusText.Weight.Bold
            }

            LyricsLineMeasure {
                id: simBackgroundMetrics

                size: Math.round(root.fontSize * 0.72)
                weight: MatusText.Weight.Medium
                italic: true
            }

            ListView {
                id: simTranscript

                anchors.fill: parent
                clip: true
                interactive: false
                reuseItems: true
                cacheBuffer: Math.max(0, Math.round(height / 2))
                spacing: Theming.spacingSm
                model: root._simItems
                boundsBehavior: Flickable.StopAtBounds
                layer.enabled: visible && width > 0 && height > 0 && contentHeight > height
                layer.effect: MatusFadeEffect {
                    view: simTranscript
                    fadeAmount: 0.16
                }
                header: Item {
                    width: simTranscript.width
                    height: Math.max(0, simTranscript.height / 2 - root._linePitch / 2)
                }
                footer: Item {
                    width: simTranscript.width
                    height: Math.max(0, simTranscript.height / 2 - root._linePitch / 2)
                }

                delegate: LyricsLine {
                    id: line

                    required property var modelData

                    width: simTranscript.width
                    item: modelData
                    controller: simController
                    clock: Math.abs(line.index - root._simCentre) <= 1 ? root._simTime : (line.index < root._simCentre ? Infinity : -1)
                    promoted: line.index === root._simCentre
                    centreItem: root._simCentre
                    synced: true
                    following: true
                    playing: true
                    sweep: true
                    animationsEnabled: true
                    desktopPalette: true
                    leadFontSize: root.fontSize
                    leadMetrics: simBoldMetrics
                    backgroundMetrics: simBackgroundMetrics
                    breakSize: Theming.iconSize
                    textAlignment: root.alignment.toLowerCase() === "left" ? "left" : root.alignment.toLowerCase() === "right" ? "right" : "center"
                    activeWordColor: root._simPalette.inverseSurface
                    unsungWordColor: root._simPalette.primary
                    inactiveLineColor: root._simPalette.primary
                    textOnSurface: root._simPalette.surfaceOn
                    shadowBaseColor: root._simPalette.shadow
                }
            }
        }

        LyricsView {
            anchors.fill: parent
            visible: !root._simulating
            leadFontSize: root.fontSize
            textAlignment: root.alignment
            invertColors: root.invertColors
            desktopPalette: true
            showEmptyStates: false
            interactive: root.locked
        }
    }

    // Simulation drivers: fake playback clock + inert controller (lines can't seek)
    FrameAnimation {
        id: simClock

        running: root._simulating && root.visible
        onTriggered: root._simTime = (root._simTime + frameTime) % (root._simTexts.length * root._simLineSec)
    }

    QtObject {
        id: simController

        property bool jumping: false
        property bool canSeekLines: false
    }

    // Ambient blurred album art backdrop
    Component {
        id: artBackdrop

        ClippingRectangle {
            anchors.fill: parent
            radius: root._cornerRadius
            color: Theming.surfaceContainer

            Image {
                id: bgArt

                anchors.fill: parent
                source: root._artUrl
                sourceSize: Qt.size(480, 480)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                visible: false
            }

            MultiEffect {
                anchors.fill: bgArt
                source: bgArt
                blurEnabled: true
                blur: 1.0
                saturation: 0.35
                brightness: -0.25
                visible: root._hasArt
                opacity: 0.75
            }

            Rectangle {
                anchors.fill: parent
                radius: root._cornerRadius
                color: Theming.withAlpha(Theming.surface, root._hasArt ? 0.65 : 0.90)
            }
        }
    }

    // Wallpaper dither blur backdrop (matches MediaWidget blur transparency)
    Component {
        id: blurBackdrop

        Item {
            anchors.fill: parent

            MatusDitherBlur {
                anchors.fill: parent
                cornerRadius: root._cornerRadius
                canvasX: root._canvasX
                canvasY: root._canvasY
                screenWidth: root._screenWidth
                screenHeight: root._screenHeight
            }

            Rectangle {
                anchors.fill: parent
                radius: root._cornerRadius
                color: Theming.withAlpha("#ffffff", 0.12)
            }
        }
    }

    // Soft ambient scrim backdrop for floating legibility (unlayered — zero FBO)
    Component {
        id: shadowBackdrop

        Item {
            anchors.fill: parent

            Rectangle {
                anchors.fill: parent
                radius: root._cornerRadius
                color: Theming.withAlpha(Theming.shadow, 0.20)
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: Math.round(6 * Theming.paddingMultiplier)
                radius: Math.max(0, root._cornerRadius - Math.round(6 * Theming.paddingMultiplier))
                color: Theming.withAlpha(Theming.shadow, 0.22)
            }
        }
    }

    // Flat M3 card with accent shapes peeking from the top/bottom edges (clipped to the card radius)
    Component {
        id: defaultBackdrop

        ClippingRectangle {
            id: defaultCard

            readonly property real _shapeSize: Math.round(Math.max(96, width * 0.24))

            anchors.fill: parent
            radius: root._cornerRadius
            color: Theming.surfaceContainer

            MaterialShape {
                x: defaultCard.width * 0.24 - defaultCard._shapeSize / 2
                y: -defaultCard._shapeSize * 0.62
                implicitSize: defaultCard._shapeSize
                shape: MaterialShape.Shape.Cookie9Sided
                color: Theming.withAlpha(Theming.primary, 0.5)
            }

            MaterialShape {
                x: defaultCard.width * 0.70 - defaultCard._shapeSize / 2
                y: defaultCard.height - defaultCard._shapeSize * 0.38
                implicitSize: defaultCard._shapeSize
                shape: MaterialShape.Shape.Cookie9Sided
                color: Theming.withAlpha(Theming.tertiary, 0.5)
                rotation: 24
            }
        }
    }
}

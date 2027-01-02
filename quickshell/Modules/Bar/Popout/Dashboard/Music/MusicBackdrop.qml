pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Core

Item {
    id: root

    property bool isOpen: false
    property var player: null
    property int leftColWidth: 0
    property int rightColWidth: 0
    property int topRowHeight: 0
    property int bottomRowHeight: 0
    // Fills the right column above the tabs strip
    property int cardHeight: 0
    readonly property string artUrl: root.player ? (root.player.trackArtUrl || "") : ""
    readonly property bool hasArt: root.artUrl.length > 0
    // Chrome mirrors the popout card's shell surface gate (opaque black in OLED mode)
    readonly property color chromeColor: Theming.shellSurface
    readonly property real chromeOpacity: Theming.shellSurfaceOpacity
    readonly property int deckY: root.topRowHeight + Theming.spacingMd
    readonly property int tabX: root.leftColWidth + Theming.spacingMd

    layer.enabled: root.isOpen && root.hasArt
    layer.smooth: true
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: cardMask
        maskSpreadAtMin: 1.0
        maskThresholdMin: 0.5
    }

    // Dual-card mask: controls deck (bottom-left) + tab (right, below tabs)
    Item {
        id: cardMask

        anchors.fill: parent
        visible: false
        layer.enabled: root.isOpen && root.hasArt
        layer.smooth: true

        CardRect {
            x: 0
            y: root.deckY
            width: root.leftColWidth
            height: root.bottomRowHeight
            color: "black"
        }

        CardRect {
            x: root.tabX
            y: 0
            width: root.rightColWidth
            height: root.cardHeight
            color: "black"
        }
    }

    // Card surfaces: drawn at the deck + tab card geometry only (the hero
    // card paints itself)
    CardRect {
        x: 0
        y: root.deckY
        width: root.leftColWidth
        height: root.bottomRowHeight
    }

    CardRect {
        x: root.tabX
        y: 0
        width: root.rightColWidth
        height: root.cardHeight
    }

    // Album art: source for the blur MultiEffect only, never rendered directly.
    // Kept bound across open/close so warm Dashboard reopens without re-decoding.
    Image {
        id: bgArt

        anchors.fill: parent
        source: root.artUrl
        sourceSize.height: 300
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        retainWhileLoading: true
        visible: false
    }

    MultiEffect {
        anchors.fill: bgArt
        source: bgArt
        opacity: root.chromeOpacity
        blurEnabled: true
        blur: 1
        saturation: 0.3
        brightness: -0.3
        visible: root.hasArt
    }

    // Tinted scrim above the art for legible foreground content (popout pattern)
    Rectangle {
        anchors.fill: parent
        color: Theming.transparentize(root.chromeColor, 0.30)
        visible: root.hasArt
    }

    // Card-shaped surface shared by the visible backdrops and the mask source
    component CardRect: Rectangle {
        radius: Theming.radiusLg
        color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
    }
}

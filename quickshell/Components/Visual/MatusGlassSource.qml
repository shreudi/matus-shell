pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Core

// Shared per-monitor mipmapped wallpaper backdrop texture (optional MultiEffect pre-blur for BlobField).
Item {
    id: root

    property bool active: false
    property bool preblur: false
    property var screen: null
    property string wallpaperUrl: ""
    property real blurMax: Theming.liquidBlurMax

    readonly property bool direct: root.blurMax <= 0.01
    readonly property int grain: (root.preblur && root.blurMax >= 8) ? 2 : 1
    readonly property size kept: Qt.size(Math.max(1, Math.round(root.width / root.grain)), Math.max(1, Math.round(root.height / root.grain)))
    readonly property bool ready: root.active && root.wallpaperUrl !== "" && wallpaperImage.status === Image.Ready && (!root.preblur || root.direct || frostLoader.item !== null)
    readonly property Item clearTexture: wallpaperImage
    readonly property Item texture: (root.preblur && !root.direct) ? frostLoader.item : wallpaperImage

    width: root.screen ? root.screen.width : 0
    height: root.screen ? root.screen.height : 0
    // Hidden by opacity (not visible: false) so Qt keeps rendering updates into the layer texture.
    opacity: 0

    Image {
        id: wallpaperImage

        anchors.fill: parent
        source: root.active ? root.wallpaperUrl : ""
        sourceSize: root.kept
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        layer.enabled: root.active && root.wallpaperUrl !== "" && status === Image.Ready
        layer.mipmap: true
        layer.smooth: true
        layer.textureSize: root.kept
    }

    Loader {
        id: frostLoader

        anchors.fill: parent
        active: root.active && root.preblur && !root.direct && root.wallpaperUrl !== "" && wallpaperImage.status === Image.Ready && root.width > 0 && root.height > 0
        visible: false

        sourceComponent: MultiEffect {
            anchors.fill: parent
            layer.enabled: true
            layer.textureSize: root.kept
            layer.mipmap: true
            layer.smooth: true
            source: wallpaperImage
            autoPaddingEnabled: false
            blurEnabled: root.blurMax > 0.01
            blur: root.blurMax > 0.01 ? 1.0 : 0.0
            blurMax: root.blurMax
        }
    }
}

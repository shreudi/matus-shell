pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Visual

// Live lockscreen wallpaper stage (blur, tint wash, and vignette)
ClippingRectangle {
    id: root

    readonly property real _blurAmount: MatusConfig.configLoaded ? MatusConfig.lockscreen.blurStrength / 100 : 1.0
    readonly property real _tintAmount: MatusConfig.configLoaded ? MatusConfig.lockscreen.tintStrength / 100 : 0.0
    readonly property real _vignetteAmount: MatusConfig.configLoaded ? MatusConfig.lockscreen.vignetteStrength / 100 : 0.65
    readonly property bool _parallax: MatusConfig.configLoaded && MatusConfig.lockscreen.parallaxEnabled && MatusConfig.wallpaper.parallaxEnabled && MatusConfig.wallpaper.parallaxZoom > 1.0
    readonly property color _blurColor: (MatusConfig.configLoaded && MatusConfig.lockscreen.blurColor === "shadow") ? Theming.shadow : Theming.surface
    readonly property color _vignetteColor: (MatusConfig.configLoaded && MatusConfig.lockscreen.vignetteColor === "surface") ? Theming.surface : Theming.shadow

    radius: Math.round(12 * Theming.radiusMultiplier)
    color: root._blurColor
    clip: true

    // Overscanned live blur layer (extra bleed feeds the gaussian kernel past edges)
    Item {
        id: blurLayer

        readonly property real _bleed: Math.round(48 * Theming.paddingMultiplier)

        anchors.fill: parent
        anchors.margins: -_bleed
        layer.enabled: root._blurAmount > 0
        layer.smooth: true
        layer.effect: MultiEffect {
            blurEnabled: root._blurAmount > 0
            blur: root._blurAmount
            blurMax: 64
        }

        MatusWallVisual {
            id: wall

            readonly property real _zoom: root._parallax ? Math.max(1.1, MatusConfig.wallpaper.parallaxZoom) : 1.0

            anchors.fill: parent
            poster: true
            decodeSize: Qt.size(640, 360)
            scale: _zoom
            transformOrigin: Item.Center
            transform: Translate {
                x: root._parallax ? Math.round(wall.width * 0.03) : 0
            }
            // Mirror LockscreenSurface's source chain: configured wallpaper, or
            // the bundled default when the manager is disabled (never blank)
            path: MatusConfig.wallpaper.enabled ? (MatusWallpaperService.currentPath || MatusWallpaperService.defaultPath()) : MatusWallpaperService.defaultPath()
        }
    }

    // Reload poster once daemon finishes generating it for video/WE wallpapers
    Connections {
        function onStillImageUrlChanged() {
            wall.applySource()
        }

        target: MatusWallpaperService
    }

    // Tint color wash over the blur
    Rectangle {
        anchors.fill: parent
        color: Theming.withAlpha(root._blurColor, root._tintAmount)
    }

    // Cinematic radial vignette (same shader as LockscreenSurface)
    ShaderEffect {
        readonly property color vignetteColor: root._vignetteColor
        readonly property real innerRadius: 0.35
        readonly property real maxAlpha: 0.60

        anchors.fill: parent
        opacity: root._vignetteAmount
        visible: opacity > 0
        blending: true
        fragmentShader: Qt.resolvedUrl("../../../../../Shaders/qsb/lockvignette.frag.qsb")
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Services
import qs.Components.Visual

Item {
    id: root

    property MatusWallpaperSource wallpaperSource: null

    readonly property size _backdropSize: Qt.size(Math.max(1, Math.round(width / 5)), Math.max(1, Math.round(height / 5)))

    opacity: Math.min(1.0, MatusEditMode.progress * 1.4)
    visible: MatusEditMode.presented

    Component.onCompleted: {
        var p = MatusWallpaperService.resolvedPath()
        if (p && p.length > 0 && MatusWallpaperService.isAnimated(p))
            MatusWallpaperService.ensurePoster(p, 0)
    }

    // Solid fallback behind the blurred wallpaper
    Rectangle {
        anchors.fill: parent
        color: Theming.surface
    }

    ShaderEffectSource {
        id: backdropSource

        anchors.fill: parent
        sourceItem: root.wallpaperSource ? root.wallpaperSource.texture : null
        textureSize: root._backdropSize
        live: false
        smooth: true
        visible: false
        Component.onCompleted: {
            if (root.wallpaperSource && root.wallpaperSource.ready)
                scheduleUpdate()
        }
        onTextureSizeChanged: {
            if (root.wallpaperSource && root.wallpaperSource.ready)
                scheduleUpdate()
        }

        Connections {
            function onVersionChanged() {
                backdropSource.scheduleUpdate()
            }

            target: root.wallpaperSource
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: backdropSource
        autoPaddingEnabled: true
        blurEnabled: true
        blurMax: 48
        blur: 1.0
        visible: root.wallpaperSource !== null && root.wallpaperSource.ready
    }

    // Subtle dim scrim separating the desktop sandbox card from the backdrop
    Rectangle {
        anchors.fill: parent
        color: Theming.withAlpha(Theming.scrim, Theming.opacityScrim)
    }
}

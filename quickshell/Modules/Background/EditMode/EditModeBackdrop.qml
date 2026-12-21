pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Services

Item {
    id: root

    property string _posterUrl: MatusWallpaperService.stillImageUrl

    readonly property size _backdropSize: Qt.size(Math.max(1, Math.round(width / 5)), Math.max(1, Math.round(height / 5)))

    opacity: Math.min(1.0, MatusEditMode.progress * 1.4)
    visible: MatusEditMode.presented

    Component.onCompleted: {
        var p = MatusWallpaperService.resolvedPath()
        if (p && p.length > 0)
            MatusWallpaperService.ensurePoster(p, 0)
    }

    Connections {
        function onStillImageUrlChanged() {
            if (MatusWallpaperService.stillImageUrl !== "")
                root._posterUrl = MatusWallpaperService.stillImageUrl
        }

        target: MatusWallpaperService
    }

    // Solid fallback behind the blurred wallpaper
    Rectangle {
        anchors.fill: parent
        color: Theming.surface
    }

    // Low-res wallpaper decode sampled once for fullscreen frosted backdrop
    Image {
        id: backdropImage

        anchors.fill: parent
        source: root._posterUrl
        fillMode: Image.PreserveAspectCrop
        cache: false
        asynchronous: true
        sourceSize: root._backdropSize
        visible: false
        onStatusChanged: {
            if (status === Image.Ready)
                backdropSource.scheduleUpdate()
        }
    }

    ShaderEffectSource {
        id: backdropSource

        anchors.fill: parent
        sourceItem: backdropImage
        textureSize: root._backdropSize
        live: false
        smooth: true
        visible: false
        onTextureSizeChanged: {
            if (backdropImage.status === Image.Ready)
                scheduleUpdate()
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: backdropSource
        autoPaddingEnabled: true
        blurEnabled: true
        blurMax: 48
        blur: 1.0
        visible: root._posterUrl !== "" && backdropImage.status === Image.Ready
    }

    // Subtle dim scrim separating the desktop sandbox card from the backdrop
    Rectangle {
        anchors.fill: parent
        color: Theming.withAlpha(Theming.scrim, Theming.opacityScrim)
    }
}

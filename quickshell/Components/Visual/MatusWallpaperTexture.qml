pragma ComponentBehavior: Bound

import QtQuick

// One-shot ShaderEffectSource consumer synced to a MatusWallpaperSource
ShaderEffectSource {
    id: root

    property MatusWallpaperSource wallpaperSource: null

    sourceItem: root.wallpaperSource ? root.wallpaperSource.texture : null
    live: false
    smooth: true

    Component.onCompleted: {
        if (root.wallpaperSource && root.wallpaperSource.ready)
            root.scheduleUpdate()
    }
    onTextureSizeChanged: {
        if (root.wallpaperSource && root.wallpaperSource.ready)
            root.scheduleUpdate()
    }

    Connections {
        function onVersionChanged() {
            root.scheduleUpdate()
        }

        target: root.wallpaperSource
    }
}

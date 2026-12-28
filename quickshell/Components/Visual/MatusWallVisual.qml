pragma ComponentBehavior: Bound

import QtQuick
import qs.Services

// Wallpaper image resolving skwd thumb/poster URLs and requesting generation on error.
Image {
    id: root

    property string path: ""
    property bool poster: false
    property size decodeSize: Qt.size(MatusWallpaperService.thumbDecodeSize, MatusWallpaperService.thumbDecodeSize)

    function applySource() {
        if (!root.path) {
            source = ""
            return
        }
        var u = root.poster ? MatusWallpaperService.posterUrlFor(root.path) : MatusWallpaperService.thumbUrl(root.path)
        if (source === u)
            source = ""
        source = u
    }

    asynchronous: true
    cache: false
    fillMode: Image.PreserveAspectCrop
    visible: status === Image.Ready
    sourceSize: root.decodeSize

    onPathChanged: applySource()
    Component.onCompleted: applySource()
    onStatusChanged: if (status === Image.Error) {
        if (root.poster)
            MatusWallpaperService.ensurePoster(root.path)
        else
            MatusWallpaperService.ensureThumb(root.path)
    }

    // Reload once the skwd thumb lands
    Connections {
        function onThumbReady(readyPath) {
            if (MatusWallpaperService.cleanPath(readyPath) === MatusWallpaperService.cleanPath(root.path))
                root.applySource()
        }

        function onThumbIndexUpdated() {
            if (root.status !== Image.Ready && root.path)
                root.applySource()
        }

        target: MatusWallpaperService
    }
}

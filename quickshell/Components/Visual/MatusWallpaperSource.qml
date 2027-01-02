pragma ComponentBehavior: Bound

import QtQuick

// Single-slot pre-warmed wallpaper texture (cache: false + retainWhileLoading)
Item {
    id: root

    property bool active: true
    property string wallpaperUrl: ""
    property url fallbackUrl: Qt.resolvedUrl("../../assets/wallpaper/matushell.png")
    property size decodeSize: Qt.size(0, 0)

    readonly property bool ready: wallpaperImage.status === Image.Ready
    readonly property Item texture: wallpaperImage
    readonly property int version: root._version

    property bool _loadFailed: false
    property int _version: 0

    // Kept opacity: 0 (not visible: false) so Qt keeps the texture ready for ShaderEffectSource consumers
    opacity: 0

    onWallpaperUrlChanged: root._loadFailed = false

    Image {
        id: wallpaperImage

        anchors.fill: parent
        source: root.active ? ((!root._loadFailed && root.wallpaperUrl !== "") ? root.wallpaperUrl : root.fallbackUrl) : ""
        sourceSize: (root.decodeSize.width > 0 && root.decodeSize.height > 0) ? root.decodeSize : undefined
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        retainWhileLoading: true

        onStatusChanged: {
            if (status === Image.Error && root.wallpaperUrl !== "")
                root._loadFailed = true
            else if (status === Image.Ready) {
                root._loadFailed = false
                root._version++
            }
        }
    }
}

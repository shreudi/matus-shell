pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons

// Wide pill play/pause button shared by media widget variants
MatusButton {
    id: root

    property var player: null
    // Catalog preview: show simulated state, never touch the real player
    property bool preview: false
    property bool previewPlaying: false

    readonly property bool isPlaying: root.preview ? root.previewPlaying : (root.player ? root.player.isPlaying : false)

    iconName: root.isPlaying ? "pause" : "play_arrow"
    iconFill: 1
    showText: false
    customColor: Theming.primary
    customTextColor: Theming.primaryOn

    onClicked: {
        if (!root.preview && root.player)
            root.player.togglePlaying()
    }
}

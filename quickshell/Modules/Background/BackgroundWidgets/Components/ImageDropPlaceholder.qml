pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Visual

// Empty-state hint and image drop target shared by custom images and stickers
Item {
    id: root

    property bool hasImage: false
    property bool editMode: false
    property var acceptedExtensions: []

    property bool _dropHover: false

    signal pathDropped(string cleanPath)

    Column {
        anchors.centerIn: parent
        spacing: Theming.spacingSm
        visible: !root.hasImage

        MatusIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: Math.max(32, Math.round(root.width / 4))
            text: root._dropHover ? "download" : "add_photo_alternate"
            color: Theming.primaryContainerOn
        }

        MatusText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root._dropHover ? "Drop to pin" : "Drop image to pin"
            size: Theming.fontSizeSmall
            color: Theming.withAlpha(Theming.primaryContainerOn, 0.8)
        }
    }

    DropArea {
        anchors.fill: parent
        enabled: !root.hasImage || root.editMode
        keys: ["text/uri-list"]
        onEntered: drag => {
            drag.accept(Qt.CopyAction)
            root._dropHover = true
        }
        onExited: root._dropHover = false
        onDropped: drop => {
            if (drop.hasUrls && drop.urls.length > 0) {
                const cleanPath = decodeURIComponent(drop.urls[0].toString().replace(/^file:\/\//, ""))
                const ext = cleanPath.split(".").pop().toLowerCase()
                if (root.acceptedExtensions.includes(ext))
                    root.pathDropped(cleanPath)
            }
            root._dropHover = false
        }
    }
}

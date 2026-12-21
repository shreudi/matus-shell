pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Drawers.Launcher.Components

// Clipboard history view backed by the Go daemon (matus).
Item {
    id: root

    property string filterText: ""
    property var launcher: null
    property int maxVisibleItems: 8

    readonly property string _clipImageDir: (Quickshell.env("XDG_RUNTIME_DIR") ? Quickshell.env("XDG_RUNTIME_DIR") : "/tmp") + "/matushell/cliphist-image"
    property point _lastCursorPos: Qt.point(-1, -1)
    property var _entries: []
    property var _filteredEntries: []
    readonly property var _decodedImages: launcher ? launcher.decodedImages : _localDecodedImages
    property var _queuedImages: ({})
    property var _localDecodedImages: ({})

    signal closeRequested

    function activateCurrent() {
        if (clipList.currentIndex >= 0 && clipList.currentIndex < clipList.count) {
            const entry = _filteredEntries[clipList.currentIndex]
            if (!entry)
                return
            MatusDaemonService.send("copy_clipboard_entry", {
                "id": entry.id,
                "isImage": entry.isImage,
                "imageType": entry.imageType || "image/png"
            })
            MatusLogger.log("Clip", "Copied entry " + entry.id)
            closeRequested()
        }
    }

    function deleteCurrent() {
        if (clipList.currentIndex >= 0 && clipList.currentIndex < clipList.count) {
            const entry = _filteredEntries[clipList.currentIndex]
            if (entry)
                _deleteEntry(entry.id)
        }
    }

    function clearAll() {
        MatusDaemonService.send("wipe_clipboard")
        root._entries = []
        root._filteredEntries = []
        clipScriptModel.values = []
        clipList.currentIndex = -1
        if (launcher)
            launcher.decodedImages = {}
        else
            _localDecodedImages = {}
        _queuedImages = {}
        MatusLogger.log("Clip", "Cleared all entries — image cache reset")
    }

    function _deleteEntry(id) {
        MatusDaemonService.send("delete_clipboard_entry", {
            "id": id
        })
        root._entries = root._entries.filter(function (e) {
            return e.id !== id
        })
        root._updateFilteredEntries()
        MatusLogger.log("Clip", "Deleted entry " + id)
    }

    function selectUp() {
        if (clipList.count > 0) {
            clipList.decrementCurrentIndex()
            clipList.positionViewAtIndex(clipList.currentIndex, ListView.Contain)
        }
    }

    function selectDown() {
        if (clipList.count > 0) {
            clipList.incrementCurrentIndex()
            clipList.positionViewAtIndex(clipList.currentIndex, ListView.Contain)
        }
    }

    function _updateFilteredEntries() {
        const query = filterText.toLowerCase().trim()
        if (query.length === 0) {
            _filteredEntries = _entries.slice()
        } else {
            const results = []
            for (let i = 0; i < _entries.length; i++) {
                if (_entries[i].isImage)
                    continue
                if (_entries[i].content.toLowerCase().indexOf(query) !== -1) {
                    results.push(_entries[i])
                    if (results.length >= 50)
                        break
                }
            }
            _filteredEntries = results
        }
        clipScriptModel.values = _filteredEntries
        clipList.currentIndex = _filteredEntries.length > 0 ? 0 : -1
        clipList.positionViewAtIndex(0, ListView.Beginning)
    }

    function _markDecodedBatch(map) {
        if (!map)
            return
        if (launcher) {
            const d = Object.assign({}, launcher.decodedImages)
            for (const idStr in map)
                d[parseInt(idStr, 10)] = map[idStr]
            launcher.decodedImages = d
        } else {
            const d2 = Object.assign({}, _localDecodedImages)
            for (const idStr in map)
                d2[parseInt(idStr, 10)] = map[idStr]
            _localDecodedImages = d2
        }
    }

    function _markDecoded(id, ext) {
        const patch = {}
        patch[id] = ext
        _markDecodedBatch(patch)
    }

    function _queueVisibleImageDecodes() {
        if (_filteredEntries.length === 0)
            return
        const firstIdx = Math.max(0, Math.floor(clipList.contentY / Theming.rowHeightTall) - 1)
        const lastIdx = Math.min(_filteredEntries.length - 1, Math.ceil((clipList.contentY + clipList.height) / Theming.rowHeightTall) + 2)

        let nextQueued = null
        for (let i = firstIdx; i <= lastIdx; i++) {
            const item = _filteredEntries[i]
            if (!item || !item.isImage)
                continue
            const id = item.id
            if (root._decodedImages[id] !== undefined || root._queuedImages[id] || (nextQueued && nextQueued[id]))
                continue
            if (!nextQueued)
                nextQueued = Object.assign({}, _queuedImages)
            nextQueued[id] = true
            MatusDaemonService.send("decode_clipboard_image", {
                "id": id,
                "imageType": item.imageType || "image/png"
            })
        }
        if (nextQueued)
            _queuedImages = nextQueued
    }

    function refresh() {
        searchDebounceTimer.stop()
        if (MatusDaemonService.isConnected)
            MatusDaemonService.send("get_clipboard_history")
    }

    function dismiss() {
        searchDebounceTimer.stop()
    }

    implicitHeight: _filteredEntries.length === 0 ? emptyText.height : clipList.height

    onFilterTextChanged: searchDebounceTimer.restart()
    Component.onCompleted: root.refresh()

    ScriptModel {
        id: clipScriptModel

        objectProp: "id"
        comparisonMode: ObjectComparison.Identity
    }

    Timer {
        id: searchDebounceTimer

        interval: 60
        onTriggered: root._updateFilteredEntries()
    }

    Connections {
        function onMessageReceived(type, data) {
            if (type === "clipboard_history") {
                if (!data)
                    return
                root._entries = data.entries || []
                if (data.decodedImages)
                    root._markDecodedBatch(data.decodedImages)
                root._updateFilteredEntries()
                root._queueVisibleImageDecodes()
                MatusLogger.log("Clip", "Loaded " + root._entries.length + " entries from daemon")
            } else if (type === "clipboard_image_decoded") {
                if (!data || !data.id)
                    return
                root._markDecoded(data.id, data.ext || "png")
            }
        }

        function onIsConnectedChanged() {
            if (root.visible && MatusDaemonService.isConnected)
                root.refresh()
        }

        target: MatusDaemonService
    }

    // Clipboard entry list
    LauncherList {
        id: clipList

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        maxVisibleItems: root.maxVisibleItems
        model: clipScriptModel

        listView.onContentYChanged: root._queueVisibleImageDecodes()
        listView.onHeightChanged: root._queueVisibleImageDecodes()

        delegate: Item {
            id: clipDelegate

            required property int index
            required property var modelData

            readonly property bool hasImage: root._decodedImages[modelData.id] !== undefined
            readonly property string imageExt: root._decodedImages[modelData.id] || "png"
            readonly property bool showImage: Boolean(modelData.isImage && clipDelegate.hasImage)

            width: ListView.view.width
            height: clipDelegate.showImage ? clipList.rowHeight * 3 : clipList.rowHeight

            ListView.onPooled: clipBg.animateTransitions = false
            ListView.onReused: clipBg.snap()

            LauncherRowBackground {
                id: clipBg

                index: clipDelegate.index
                currentIndex: clipList.currentIndex
                hovered: clipMouseArea.containsMouse
                pressed: clipMouseArea.pressed
                groupFirst: clipDelegate.index === 0
                groupLast: clipDelegate.index === clipList.count - 1
            }

            MatusIcon {
                id: clipIcon

                anchors.left: parent.left
                anchors.leftMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                text: clipDelegate.modelData.isImage ? "image" : "content_paste"
                color: clipBg.iconColor
                font.pixelSize: Theming.iconSizeLg
                visible: !clipDelegate.showImage
            }

            Image {
                id: clipImage

                anchors.left: parent.left
                anchors.leftMargin: Theming.spacingMd
                anchors.right: deleteBtn.left
                anchors.rightMargin: Theming.spacingMd
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.topMargin: Theming.spacingMd
                anchors.bottomMargin: Theming.spacingMd
                visible: clipDelegate.showImage
                source: visible ? ("file://" + root._clipImageDir + "/" + clipDelegate.modelData.id + "." + clipDelegate.imageExt) : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                sourceSize.height: Math.round((clipList.rowHeight * 3 - Theming.spacingMd * 2) * Screen.devicePixelRatio)

                Rectangle {
                    anchors.fill: parent
                    color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
                    radius: Theming.radiusSm
                    visible: clipImage.status === Image.Loading
                }
            }

            MatusText {
                anchors.left: clipIcon.right
                anchors.leftMargin: Theming.spacingMd
                anchors.right: deleteBtn.left
                anchors.rightMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                text: {
                    if (clipDelegate.modelData.isImage) {
                        if (clipDelegate.hasImage)
                            return ""

                        return "Image" + (clipDelegate.modelData.dimensions ? " (" + clipDelegate.modelData.dimensions + ")" : "")
                    }
                    return clipDelegate.modelData.content
                }
                visible: !clipDelegate.showImage && text.length > 0
                color: clipBg.primaryTextColor
                size: Theming.fontSizeNormal
                elide: Text.ElideRight
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }

            MouseArea {
                id: clipMouseArea

                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    clipList.currentIndex = clipDelegate.index
                    root.activateCurrent()
                }
                onPositionChanged: function (mouse) {
                    const globalPos = mapToGlobal(mouse.x, mouse.y)
                    if (globalPos.x === root._lastCursorPos.x && globalPos.y === root._lastCursorPos.y)
                        return
                    root._lastCursorPos = globalPos
                    if (clipList.currentIndex !== clipDelegate.index)
                        clipList.currentIndex = clipDelegate.index
                }
            }

            // Delete entry button
            Rectangle {
                id: deleteBtn

                anchors.right: parent.right
                anchors.rightMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                width: Theming.iconSizeXXl
                height: width
                radius: Theming.radiusSm
                color: deleteMouse.containsMouse ? Theming.withAlpha(Theming.error, Theming.opacityHover) : "transparent"

                MatusIcon {
                    anchors.centerIn: parent
                    text: "delete"
                    color: deleteMouse.containsMouse ? Theming.error : clipBg.secondaryTextColor
                    font.pixelSize: Theming.iconSize

                    Behavior on color {
                        enabled: clipBg.animateTransitions

                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                MouseArea {
                    id: deleteMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root._deleteEntry(clipDelegate.modelData.id)
                    onEntered: clipList.currentIndex = clipDelegate.index
                }
            }
        }
    }

    // Empty state
    MatusText {
        id: emptyText

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: clipList.rowHeight
        visible: _filteredEntries.length === 0
        text: _entries.length === 0 ? "No clipboard history" : "No matches found"
        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
        size: Theming.fontSizeLarger
        horizontalAlignment: Text.AlignHCenter
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Drawers.Launcher.Components

// Split-pane clipboard history view backed by the Go daemon (matus).
Item {
    id: root

    property string filterText: ""
    property var launcher: null
    property int maxVisibleItems: 8

    readonly property bool _simple: MatusConfig.launcher.style === "simple"
    readonly property string _clipImageDir: (Quickshell.env("XDG_RUNTIME_DIR") ? Quickshell.env("XDG_RUNTIME_DIR") : "/tmp") + "/matushell/cliphist-image"
    readonly property int _gap: Theming.spacingMd
    readonly property int _leftWidth: Math.round((width - _gap) * 0.52)
    readonly property int _rowHeight: Math.round(44 * Theming.paddingMultiplier)
    readonly property int _headerHeight: Math.round(28 * Theming.paddingMultiplier)
    readonly property int _badgeSize: Math.round(28 * Theming.paddingMultiplier)
    readonly property var _filters: [
        {
            "kind": "",
            "icon": "content_paste",
            "title": "",
            "label": "All",
            "shape": MaterialShape.Shape.Ghostish
        },
        {
            "kind": "text",
            "icon": "description",
            "title": "",
            "label": "Text",
            "shape": MaterialShape.Shape.Cookie4Sided
        },
        {
            "kind": "link",
            "icon": "link",
            "title": "",
            "label": "Link",
            "shape": MaterialShape.Shape.Pill
        },
        {
            "kind": "image",
            "icon": "image",
            "title": "",
            "label": "Image",
            "shape": MaterialShape.Shape.Clover4Leaf
        },
        {
            "kind": "color",
            "icon": "palette",
            "title": "",
            "label": "Color",
            "shape": MaterialShape.Shape.Flower
        }
    ]
    readonly property var _ages: ["Pinned", "Just now", "Today", "Yesterday", "This week", "This month", "Older"]

    property int _filterIndex: 0
    property bool _wiping: false
    property var _entries: []
    property var _pins: []
    property var _rows: []
    property int _totalFiltered: 0
    property var _appMetaCache: ({})
    property var _rowCache: ({})
    property var _headCache: ({})
    property var _queuedImages: ({})
    property var _localDecodedImages: ({})
    property var _decodedPaths: ({})
    property point _lastCursorPos: Qt.point(-1, -1)
    property string _previewText: ""
    property bool _previewTruncated: false
    property string _previewKey: ""
    property bool _hasLoaded: false

    readonly property var _decodedImages: launcher ? launcher.decodedImages : _localDecodedImages
    readonly property var _currentRow: (clipList.currentIndex >= 0 && clipList.currentIndex < _rows.length && !_rows[clipList.currentIndex].head) ? _rows[clipList.currentIndex] : null

    signal closeRequested

    function activateCurrent(): void {
        const row = root._currentRow
        if (!row)
            return
        disarmWipe()
        MatusDaemonService.send("copy_clipboard_entry", {
            "id": row.isPin ? 0 : row.id,
            "pinId": row.isPin ? row.pinId : "",
            "isImage": row.isImage,
            "imageType": row.imageType || "image/png"
        })
        MatusLogger.log("Clip", "Copied " + (row.isPin ? "pin " + row.pinId : "entry " + row.id))
        closeRequested()
    }

    function deleteCurrent(): void {
        const row = root._currentRow
        if (!row)
            return
        disarmWipe()
        _deleteRow(row)
    }

    function togglePinCurrent(): void {
        const row = root._currentRow
        if (!row)
            return
        disarmWipe()
        _togglePinRow(row)
    }

    function armOrWipe(): void {
        if (root._entries.length === 0)
            return
        if (root._wiping) {
            clearAll()
        } else {
            root._wiping = true
        }
    }

    function disarmWipe(): void {
        if (root._wiping)
            root._wiping = false
    }

    function clearAll(): void {
        disarmWipe()
        MatusDaemonService.send("wipe_clipboard", {})
        root._entries = []
        if (launcher)
            launcher.decodedImages = ({})
        else
            root._localDecodedImages = ({})
        root._decodedPaths = ({})
        root._queuedImages = ({})
        root._rebuildRows()
        MatusLogger.log("Clip", "Wiped unpinned clipboard entries")
    }

    function setFilter(index: int): bool {
        if (index < 0 || index >= _filters.length)
            return false
        disarmWipe()
        if (_filterIndex === index)
            return true
        _filterIndex = index
        return true
    }

    function cycleSourceIndex(delta: int): bool {
        disarmWipe()
        const n = _filters.length
        _filterIndex = (_filterIndex + delta + n) % n
        return true
    }

    function selectUp(): void {
        disarmWipe()
        _moveSelection(-1)
    }

    function selectDown(): void {
        disarmWipe()
        _moveSelection(1)
    }

    function selectPageUp(): void {
        disarmWipe()
        for (let i = 0; i < 5; i++)
            _moveSelection(-1)
    }

    function selectPageDown(): void {
        disarmWipe()
        for (let i = 0; i < 5; i++)
            _moveSelection(1)
    }

    function refresh(): void {
        searchDebounceTimer.stop()
        disarmWipe()
        if (MatusDaemonService.isConnected)
            MatusDaemonService.send("get_clipboard_history")
    }

    function dismiss(): void {
        searchDebounceTimer.stop()
        textDecodeTimer.stop()
        disarmWipe()
    }

    function _moveSelection(delta: int): void {
        const n = _rows.length
        if (_totalFiltered === 0 || n === 0)
            return
        let i = clipList.currentIndex
        if (i < 0 || i >= n)
            i = delta > 0 ? -1 : n
        let guard = 0
        do {
            i = (i + delta + n) % n
            guard++
        } while (_rows[i].head && guard < n)
        if (!_rows[i].head) {
            clipList.currentIndex = i
            if (i === 1)
                clipList.positionViewAtBeginning()
            else
                clipList.positionViewAtIndex(i, ListView.Contain)
        }
    }

    function _settleSelection(preferredKey: string): void {
        const n = _rows.length
        if (n === 0) {
            clipList.currentIndex = -1
            return
        }
        let i = preferredKey !== "" ? _rows.findIndex(r => r._key === preferredKey) : -1
        if (i < 0)
            i = Math.max(0, Math.min(clipList.currentIndex, n - 1))
        if (_rows[i].head) {
            if (i + 1 < n)
                i++
            else if (i - 1 >= 0)
                i--
        }
        clipList.currentIndex = _rows[i].head ? -1 : i
    }

    function _deleteRow(row: var): void {
        const prevKey = row._key
        const prevIdx = clipList.currentIndex
        MatusDaemonService.send("delete_clipboard_entry", {
            "id": row.isPin ? 0 : row.id,
            "pinId": row.isPin ? row.pinId : ""
        })
        if (row.isPin) {
            root._pins = root._pins.filter(p => p.pinId !== row.pinId)
            MatusLogger.log("Clip", "Deleted pin " + row.pinId)
        } else {
            root._entries = root._entries.filter(e => e.id !== row.id)
            MatusLogger.log("Clip", "Deleted entry " + row.id)
        }
        root._rebuildRows(false)
        clipList.currentIndex = Math.min(prevIdx, root._rows.length - 1)
        root._settleSelection("")
        if (root._previewKey === prevKey)
            root._syncPreviewToCurrent()
    }

    function _togglePinRow(row: var): void {
        const prevIdx = clipList.currentIndex
        if (row.isPin) {
            MatusDaemonService.send("unpin_clipboard_entry", {
                "pinId": row.pinId
            })
            MatusLogger.log("Clip", "Unpinning " + row.pinId)
        } else {
            MatusDaemonService.send("pin_clipboard_entry", {
                "id": row.id
            })
            MatusLogger.log("Clip", "Pinning entry " + row.id)
        }
        Qt.callLater(function () {
            if (root._rows.length === 0)
                return
            clipList.currentIndex = Math.min(prevIdx, root._rows.length - 1)
            root._settleSelection("")
        })
    }

    function _detectKind(entry: var): string {
        if (entry.isImage)
            return "image"
        const trimmed = (entry.content || "").trim()
        if (/^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(trimmed))
            return "color"
        if (/^https?:\/\/\S+$/i.test(trimmed))
            return "link"
        return "text"
    }

    function _parseColorRgb(hex: string): string {
        let h = (hex || "").trim()
        if (h.startsWith("#"))
            h = h.slice(1)
        if (h.length === 3)
            h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2]
        if (h.length !== 6 && h.length !== 8)
            return ""
        const r = parseInt(h.slice(0, 2), 16)
        const g = parseInt(h.slice(2, 4), 16)
        const b = parseInt(h.slice(4, 6), 16)
        if (h.length === 8) {
            const a = parseInt(h.slice(6, 8), 16)
            if (a < 255)
                return "rgba(" + r + ", " + g + ", " + b + ", " + (a / 255).toFixed(2) + ")"
        }
        return "rgb(" + r + ", " + g + ", " + b + ")"
    }

    function _appMeta(appId: string): var {
        if (!appId)
            return {
                "name": "",
                "iconUrl": ""
            }
        const cached = root._appMetaCache[appId]
        if (cached)
            return cached
        const entry = DesktopEntries.heuristicLookup(appId) || null
        const meta = {
            "name": entry ? entry.name : appId,
            "iconUrl": (entry && entry.icon) ? (Quickshell.iconPath(entry.icon, true) || "") : ""
        }
        root._appMetaCache[appId] = meta
        return meta
    }

    function _appName(appId: string): string {
        return _appMeta(appId).name
    }

    function _appIconSource(appId: string): string {
        return _appMeta(appId).iconUrl
    }

    function _ageBucket(ts: int): int {
        void minuteClock.date
        if (!ts || ts <= 0)
            return 6
        const now = new Date()
        const nowSec = now.getTime() / 1000
        if (nowSec - ts < 600)
            return 1
        const dayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime() / 1000
        if (ts >= dayStart)
            return 2
        if (ts >= dayStart - 86400)
            return 3
        if (ts >= dayStart - 6 * 86400)
            return 4
        if (ts >= dayStart - 30 * 86400)
            return 5
        return 6
    }

    function _formatAge(ts: int, shortForm: bool): string {
        void minuteClock.date
        if (!ts || ts <= 0)
            return ""
        const s = Math.max(0, Date.now() / 1000 - ts)
        const day = 86400
        let n = 0
        let word = ""
        let brief = ""
        if (s < 60) {
            return shortForm ? "now" : "just now"
        } else if (s < 3600) {
            n = s / 60
            word = "min"
            brief = "min"
        } else if (s < day) {
            n = s / 3600
            word = "hour"
            brief = "h"
        } else if (s < 14 * day) {
            n = s / day
            word = "day"
            brief = "d"
        } else if (s < 60 * day) {
            n = s / (7 * day)
            word = "week"
            brief = "wk"
        } else if (s < 365 * day) {
            n = s / (30.4 * day)
            word = "month"
            brief = "mo"
        } else {
            n = s / (365 * day)
            word = "year"
            brief = "y"
        }
        const k = Math.floor(n)
        return shortForm ? (k + " " + brief) : (k + " " + word + (k === 1 ? "" : "s") + " ago")
    }

    function _makeRow(entry: var, isPin: bool): var {
        const key = isPin ? ("p:" + entry.pinId) : ("e:" + entry.id)
        const content = entry.content || ""
        const appId = entry.appId || ""
        const isImage = !!entry.isImage
        const imageType = entry.imageType || "image/png"
        const imagePath = entry.imagePath || ""
        const dimensions = entry.dimensions || ""
        const sizeBytes = entry.sizeBytes || ""
        const timestamp = entry.timestamp || 0

        const cached = root._rowCache[key]
        if (cached && cached.content === content && cached.appId === appId && cached.isImage === isImage && cached.imageType === imageType && cached.imagePath === imagePath && cached.dimensions === dimensions && cached.sizeBytes === sizeBytes && cached.timestamp === timestamp)
            return cached

        const kind = _detectKind(entry)
        const appName = _appName(appId)
        let displayText = content
        if (kind === "image")
            displayText = dimensions ? ("Image · " + dimensions) : "Image"
        else if (kind === "link")
            displayText = content.trim().replace(/^https?:\/\/(www\.)?/i, "")
        else if (kind === "color")
            displayText = content.trim().toUpperCase()
        else
            displayText = content.replace(/\s+/g, " ").trim()

        const row = {
            "_key": key,
            "head": "",
            "isFirstHead": false,
            "groupFirst": false,
            "groupLast": false,
            "isPin": isPin,
            "id": entry.id || 0,
            "pinId": entry.pinId || "",
            "fromId": entry.fromId || 0,
            "content": content,
            "displayText": displayText,
            "kind": kind,
            "isImage": isImage,
            "imageType": imageType,
            "imagePath": imagePath,
            "dimensions": dimensions,
            "sizeBytes": sizeBytes,
            "timestamp": timestamp,
            "appId": appId,
            "appName": appName,
            "searchBlob": (content + " " + appName + " " + dimensions).toLowerCase()
        }
        root._rowCache[key] = row
        return row
    }

    function _rebuildRows(resetToTop = true): void {
        const prevKey = (!resetToTop && root._currentRow) ? root._currentRow._key : ""
        const query = filterText.toLowerCase().trim()
        const words = query.length > 0 ? query.split(/\s+/).filter(w => w.length > 0) : []
        const activeKind = _filters[_filterIndex].kind

        const fits = function (row) {
            if (activeKind !== "" && row.kind !== activeKind)
                return false
            if (words.length === 0)
                return true
            for (let i = 0; i < words.length; i++) {
                if (row.searchBlob.indexOf(words[i]) === -1)
                    return false
            }
            return true
        }

        const groups = [[], [], [], [], [], [], []]
        const pinnedIds = ({})
        for (let i = 0; i < _pins.length; i++) {
            const p = _pins[i]
            if (!p)
                continue
            if (p.fromId)
                pinnedIds[p.fromId] = true
            const row = _makeRow(p, true)
            if (fits(row))
                groups[0].push(row)
        }

        let bucket = 6
        for (let i = _entries.length - 1; i >= 0; i--) {
            const e = _entries[i]
            if (!e)
                continue
            if (e.timestamp && e.timestamp > 0)
                bucket = Math.min(bucket, _ageBucket(e.timestamp))
            if (pinnedIds[e.id])
                continue
            const row = _makeRow(e, false)
            if (fits(row))
                groups[bucket].unshift(row)
        }

        const out = []
        const nextRowCache = ({})
        const nextHeadCache = ({})
        let count = 0
        let firstHeadPlaced = false
        for (let g = 0; g < groups.length; g++) {
            const items = groups[g]
            if (items.length === 0)
                continue
            const headKey = "h:" + g
            const isFirst = !firstHeadPlaced
            firstHeadPlaced = true
            let headObj = root._headCache[headKey]
            if (!headObj || headObj.isFirstHead !== isFirst) {
                headObj = {
                    "_key": headKey,
                    "head": _ages[g],
                    "isFirstHead": isFirst
                }
            }
            nextHeadCache[headKey] = headObj
            out.push(headObj)
            for (let j = 0; j < items.length; j++) {
                let it = items[j]
                const gFirst = (j === 0)
                const gLast = (j === items.length - 1)
                if (it.groupFirst !== gFirst || it.groupLast !== gLast) {
                    it = Object.assign({}, it, {
                        "groupFirst": gFirst,
                        "groupLast": gLast
                    })
                }
                nextRowCache[it._key] = it
                out.push(it)
                count++
            }
        }

        root._rowCache = nextRowCache
        root._headCache = nextHeadCache
        root._rows = out
        root._totalFiltered = count
        clipScriptModel.values = out

        if (resetToTop) {
            if (out.length > 0) {
                clipList.currentIndex = out[0].head ? (out.length > 1 ? 1 : -1) : 0
                clipList.positionViewAtBeginning()
            } else {
                clipList.currentIndex = -1
            }
        } else {
            root._settleSelection(prevKey)
        }

        root._queueVisibleImageDecodes()
        root._syncPreviewToCurrent()
    }

    function _markDecodedBatch(map: var): void {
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

    function _markDecoded(id: int, ext: string, path: string): void {
        const patch = {}
        patch[id] = ext
        _markDecodedBatch(patch)
        if (path && path.length > 0) {
            const nextPaths = Object.assign({}, _decodedPaths)
            nextPaths[id] = path
            _decodedPaths = nextPaths
        }
    }

    function _imageUrlForRow(row: var): string {
        if (!row || !row.isImage)
            return ""
        if (row.isPin)
            return row.imagePath ? ("file://" + row.imagePath) : ""
        const ext = root._decodedImages[row.id]
        if (ext === undefined)
            return ""
        const customPath = root._decodedPaths[row.id]
        if (customPath)
            return "file://" + customPath
        return "file://" + root._clipImageDir + "/" + row.id + "." + ext
    }

    function _enqueueImageDecode(row: var, pending: var): var {
        if (!row || row.head || !row.isImage || row.isPin)
            return pending
        const id = row.id
        if (root._decodedImages[id] !== undefined || root._queuedImages[id] || (pending && pending[id]))
            return pending
        const nextPending = pending || Object.assign({}, _queuedImages)
        nextPending[id] = true
        MatusDaemonService.send("decode_clipboard_image", {
            "id": id,
            "imageType": row.imageType || "image/png"
        })
        return nextPending
    }

    function _queueImageDecodeForRow(row: var): void {
        const nextQueued = _enqueueImageDecode(row, null)
        if (nextQueued)
            _queuedImages = nextQueued
    }

    function _queueVisibleImageDecodes(): void {
        if (_rows.length === 0)
            return
        const approxFirst = Math.max(0, Math.floor(clipList.contentY / root._rowHeight) - 2)
        const approxLast = Math.min(_rows.length - 1, Math.ceil((clipList.contentY + clipList.height) / root._rowHeight) + 4)

        let nextQueued = null
        for (let i = approxFirst; i <= approxLast; i++)
            nextQueued = _enqueueImageDecode(_rows[i], nextQueued)
        if (nextQueued)
            _queuedImages = nextQueued
    }

    function _syncPreviewToCurrent(): void {
        const row = root._currentRow
        if (!row) {
            _previewKey = ""
            _previewText = ""
            _previewTruncated = false
            textDecodeTimer.stop()
            return
        }
        if (_previewKey === row._key)
            return
        _previewKey = row._key
        _previewText = row.content || ""
        _previewTruncated = false
        previewFlickable.contentY = 0
        if (row.isImage) {
            textDecodeTimer.stop()
            _queueImageDecodeForRow(row)
        } else if (row.kind === "text" || row.kind === "link") {
            textDecodeTimer.restart()
        } else {
            textDecodeTimer.stop()
        }
    }

    implicitWidth: Math.round(800 * Theming.paddingMultiplier)
    implicitHeight: Math.round(430 * Theming.paddingMultiplier)

    onFilterTextChanged: searchDebounceTimer.restart()
    on_FilterIndexChanged: root._rebuildRows(true)
    on_CurrentRowChanged: root._syncPreviewToCurrent()
    Component.onCompleted: root.refresh()

    SystemClock {
        id: minuteClock

        precision: SystemClock.Minutes
    }

    ScriptModel {
        id: clipScriptModel

        objectProp: "_key"
        comparisonMode: ObjectComparison.Identity
    }

    Timer {
        id: searchDebounceTimer

        interval: 60
        onTriggered: root._rebuildRows(true)
    }

    Timer {
        id: textDecodeTimer

        interval: 70
        onTriggered: {
            const row = root._currentRow
            if (!row || (row.kind !== "text" && row.kind !== "link"))
                return
            MatusDaemonService.send("decode_clipboard_text", {
                "id": row.isPin ? 0 : row.id,
                "pinId": row.isPin ? row.pinId : ""
            })
        }
    }

    Connections {
        function onMessageReceived(type, data) {
            if (type === "clipboard_history") {
                if (!data)
                    return
                root._hasLoaded = true
                root._entries = data.entries || []
                root._pins = data.pins || []
                if (data.decodedImages)
                    root._markDecodedBatch(data.decodedImages)
                root._rebuildRows(true)
                MatusLogger.log("Clip", "Loaded " + root._entries.length + " entries, " + root._pins.length + " pins")
            } else if (type === "clipboard_pins_updated") {
                if (!data)
                    return
                root._pins = data.pins || []
                root._rebuildRows(false)
            } else if (type === "clipboard_image_decoded") {
                if (!data || !data.id)
                    return
                root._markDecoded(data.id, data.ext || "png", data.path || "")
            } else if (type === "clipboard_text_decoded") {
                if (!data)
                    return
                const row = root._currentRow
                if (!row)
                    return
                const matchPin = row.isPin && data.pinId && data.pinId === row.pinId
                const matchEntry = !row.isPin && data.id && data.id === row.id
                if (!matchPin && !matchEntry)
                    return
                if (typeof data.text === "string")
                    root._previewText = data.text
                root._previewTruncated = !!data.truncated
            }
        }

        function onIsConnectedChanged() {
            if (root.visible && MatusDaemonService.isConnected)
                root.refresh()
        }

        target: MatusDaemonService
    }

    // Left column: category tabs and age-grouped history list
    Item {
        id: leftPane

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root._leftWidth

        // 5-tab category filter strip
        MatusTabStrip {
            id: filterBar

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            animateReveal: false
            showShape: !root._simple
            tabs: root._filters
            activeTab: root._filterIndex
            tabHeight: Math.round(30 * Theming.paddingMultiplier)
            tabPaddingH: Math.round(6 * Theming.paddingMultiplier)
            trackColor: root._simple ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover) : Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
            activeColor: root._simple ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress) : Theming.primaryContainer
            activeContentColor: root._simple ? Theming.surfaceOn : Theming.primaryContainerOn
            inactiveContentColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
            onTabSelected: tab => root.setFilter(tab)
        }

        // Age-grouped clipboard list
        ListView {
            id: clipList

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: filterBar.bottom
            anchors.topMargin: Theming.spacingSm
            anchors.bottom: parent.bottom
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            reuseItems: true
            cacheBuffer: Math.max(320, root._rowHeight * 4)
            spacing: root._simple ? 0 : Theming.spacingXs
            currentIndex: -1
            model: clipScriptModel
            highlightMoveDuration: MatusMotion.durationShort2
            highlightMoveVelocity: -1
            layer.enabled: clipList.visible && clipList.height > 0 && clipList.contentHeight > clipList.height
            layer.effect: MatusFadeEffect {
                view: clipList
                fadeLeft: false
                fadeRight: false
            }

            onContentYChanged: root._queueVisibleImageDecodes()
            onHeightChanged: root._queueVisibleImageDecodes()

            ScrollBar.vertical: MatusScrollBar {
                flickable: clipList
            }

            delegate: Item {
                id: clipDelegate

                required property int index
                required property var modelData

                readonly property bool _isHeading: Boolean(modelData.head && modelData.head.length > 0)
                readonly property bool _isCurrent: !_isHeading && clipList.currentIndex === index
                readonly property bool _isImage: !_isHeading && Boolean(modelData.isImage)
                readonly property bool _isColor: !_isHeading && modelData.kind === "color"
                readonly property bool _isLink: !_isHeading && modelData.kind === "link"
                readonly property string _imageSource: _isImage ? root._imageUrlForRow(modelData) : ""
                readonly property bool _showTools: !_isHeading && (rowMouse.containsMouse || pinBtn.hovered || delBtn.hovered)

                width: ListView.view ? ListView.view.width : 0
                height: _isHeading ? root._headerHeight : root._rowHeight

                ListView.onPooled: rowBg.animateTransitions = false
                ListView.onReused: rowBg.snap()

                // Age section header
                Item {
                    anchors.fill: parent
                    visible: clipDelegate._isHeading

                    MatusText {
                        anchors.left: parent.left
                        anchors.leftMargin: Theming.spacingMd
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Theming.spacingSm
                        text: clipDelegate._isHeading ? clipDelegate.modelData.head : ""
                        size: Theming.fontSizeSmallie
                        weight: MatusText.Weight.DemiBold
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    }

                    MatusText {
                        anchors.right: parent.right
                        anchors.rightMargin: Theming.spacingMd
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Theming.spacingSm
                        visible: clipDelegate._isHeading && Boolean(clipDelegate.modelData.isFirstHead) && root._totalFiltered > 0
                        text: root._totalFiltered + (root._totalFiltered === 1 ? " item" : " items")
                        size: Theming.fontSizeSmallie
                        weight: MatusText.Weight.Medium
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    }
                }

                // Entry row background
                LauncherRowBackground {
                    id: rowBg

                    visible: !clipDelegate._isHeading
                    index: clipDelegate.index
                    currentIndex: clipList.currentIndex
                    hovered: clipDelegate._showTools
                    pressed: rowMouse.pressed
                    groupFirst: !clipDelegate._isHeading && Boolean(clipDelegate.modelData.groupFirst)
                    groupLast: !clipDelegate._isHeading && Boolean(clipDelegate.modelData.groupLast)
                }

                // Row click/hover area
                MouseArea {
                    id: rowMouse

                    anchors.fill: parent
                    visible: !clipDelegate._isHeading
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        clipList.currentIndex = clipDelegate.index
                        root.activateCurrent()
                    }
                    onPositionChanged: function (mouse) {
                        const globalPos = mapToGlobal(mouse.x, mouse.y)
                        if (globalPos.x === root._lastCursorPos.x && globalPos.y === root._lastCursorPos.y)
                            return
                        root._lastCursorPos = globalPos
                        if (clipList.currentIndex !== clipDelegate.index && !clipList.moving)
                            clipList.currentIndex = clipDelegate.index
                    }
                }

                // 28x28 rounded thumbnail/swatch/icon badge
                ClippingRectangle {
                    id: rowBadge

                    anchors.left: parent.left
                    anchors.leftMargin: Math.round(10 * Theming.paddingMultiplier)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !clipDelegate._isHeading
                    width: root._badgeSize
                    height: root._badgeSize
                    radius: Theming.radiusSm
                    color: {
                        if (clipDelegate._isColor)
                            return clipDelegate.modelData.content.trim()
                        if (rowBg.accentSelected)
                            return Theming.withAlpha(Theming.primaryOn, Theming.opacityPress)
                        return root._simple ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover) : Theming.surfaceContainerHighest
                    }

                    MatusIcon {
                        anchors.centerIn: parent
                        visible: !clipDelegate._isColor && (!clipDelegate._isImage || clipDelegate._imageSource.length === 0)
                        text: clipDelegate._isImage ? "image" : (clipDelegate._isLink ? "link" : "description")
                        font.pixelSize: Theming.iconSizeSm
                        color: rowBg.accentSelected ? Theming.primaryOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    }

                    Image {
                        anchors.fill: parent
                        visible: clipDelegate._isImage && clipDelegate._imageSource.length > 0
                        source: visible ? clipDelegate._imageSource : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        sourceSize: Qt.size(Math.round(root._badgeSize * Screen.devicePixelRatio), Math.round(root._badgeSize * Screen.devicePixelRatio))
                    }
                }

                // Single-line entry label
                MatusText {
                    anchors.left: rowBadge.right
                    anchors.leftMargin: Theming.spacing
                    anchors.right: clipDelegate._showTools ? rowTools.left : rowAge.left
                    anchors.rightMargin: Theming.spacingSm
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !clipDelegate._isHeading
                    text: clipDelegate._isHeading ? "" : clipDelegate.modelData.displayText
                    textFormat: Text.PlainText
                    color: rowBg.primaryTextColor
                    size: Theming.fontSizeNormal
                    weight: MatusText.Weight.Medium
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                // Relative age label
                MatusText {
                    id: rowAge

                    anchors.right: parent.right
                    anchors.rightMargin: Theming.spacingMd
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !clipDelegate._isHeading && !clipDelegate._showTools
                    text: clipDelegate._isHeading ? "" : root._formatAge(clipDelegate.modelData.timestamp, true)
                    size: Theming.fontSizeSmallie
                    weight: MatusText.Weight.Medium
                    color: rowBg.secondaryTextColor
                }

                // Hover-revealed pin and delete buttons
                Row {
                    id: rowTools

                    anchors.right: parent.right
                    anchors.rightMargin: Theming.spacingSm
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !clipDelegate._isHeading && clipDelegate._showTools
                    spacing: Theming.spacingXs

                    // Pin toggle button
                    MatusIconButton {
                        id: pinBtn

                        iconName: "keep"
                        active: Boolean(clipDelegate.modelData.isPin)
                        iconFill: active ? 1.0 : 0.0
                        flat: root._simple
                        morphShape: MaterialShape.Shape.Pill
                        buttonSize: Math.round(28 * Theming.paddingMultiplier)
                        iconSize: Theming.iconSizeSm
                        bgColor: active ? (rowBg.accentSelected ? Theming.primaryOn : Theming.primary) : "transparent"
                        iconColor: {
                            if (active)
                                return root._simple ? (rowBg.accentSelected ? Theming.primaryOn : Theming.primary) : (rowBg.accentSelected ? Theming.primary : Theming.primaryOn)
                            return rowBg.secondaryTextColor
                        }
                        onClicked: {
                            clipList.currentIndex = clipDelegate.index
                            root._togglePinRow(clipDelegate.modelData)
                        }
                    }

                    // Delete button
                    MatusIconButton {
                        id: delBtn

                        iconName: "delete"
                        flat: root._simple
                        morphShape: MaterialShape.Shape.Pill
                        buttonSize: Math.round(28 * Theming.paddingMultiplier)
                        iconSize: Theming.iconSizeSm
                        bgColor: "transparent"
                        hoverColor: Theming.withAlpha(Theming.error, Theming.opacityHover)
                        iconColor: rowBg.secondaryTextColor
                        hoverIconColor: Theming.error
                        onClicked: {
                            clipList.currentIndex = clipDelegate.index
                            root._deleteRow(clipDelegate.modelData)
                        }
                    }
                }
            }

            MatusTrackpadWheel {
                flickable: clipList
            }
        }

        // Left-column empty state
        Column {
            anchors.centerIn: clipList
            visible: root._hasLoaded && root._totalFiltered === 0
            spacing: Theming.spacingSm

            MatusIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root._filterIndex > 0 ? root._filters[root._filterIndex].icon : "content_paste_off"
                font.pixelSize: Theming.iconSizeXl
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
            }

            MatusText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: {
                    if (root._entries.length === 0 && root._pins.length === 0)
                        return "No clipboard history"
                    if (root.filterText.trim().length > 0)
                        return "No matches found"
                    return "Nothing in this category"
                }
                size: Theming.fontSizeNormal
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
            }
        }
    }

    // Right column: live entry preview card
    ClippingRectangle {
        id: previewCard

        readonly property var _entry: root._currentRow
        readonly property string _kind: _entry ? _entry.kind : ""
        readonly property string _imageSource: (_entry && _entry.isImage) ? root._imageUrlForRow(_entry) : ""
        readonly property string _appIconUrl: _entry ? root._appIconSource(_entry.appId) : ""
        readonly property int _footerHeight: Math.round(58 * Theming.paddingMultiplier)

        anchors.left: leftPane.right
        anchors.leftMargin: root._gap
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        radius: Theming.radiusLg
        color: root._simple ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover) : Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
        visible: _entry !== null

        // Color swatch hero
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: previewFooter.top
            visible: previewCard._kind === "color"
            color: (previewCard._kind === "color" && previewCard._entry) ? previewCard._entry.content.trim() : "transparent"
        }

        // Image preview
        Item {
            id: imageArea

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: previewFooter.top
            anchors.margins: Theming.spacingMd
            visible: previewCard._kind === "image"

            ClippingRectangle {
                id: previewImageClip

                readonly property real _aspect: (previewImage.implicitWidth > 0 && previewImage.implicitHeight > 0) ? (previewImage.implicitWidth / previewImage.implicitHeight) : 0
                readonly property real _fitW: _aspect > 0 ? Math.min(imageArea.width, imageArea.height * _aspect) : imageArea.width
                readonly property real _fitH: _aspect > 0 ? Math.min(imageArea.height, imageArea.width / _aspect) : imageArea.height

                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(_fitW)
                height: Math.round(_fitH)
                radius: Theming.radius
                color: "transparent"
                visible: previewCard._imageSource.length > 0 && previewImage.status === Image.Ready

                Image {
                    id: previewImage

                    anchors.fill: parent
                    source: previewCard._imageSource.length > 0 ? previewCard._imageSource : ""
                    fillMode: Image.PreserveAspectFit
                    verticalAlignment: Image.AlignTop
                    asynchronous: true
                    cache: false
                    sourceSize: Qt.size(Math.round(imageArea.width * Screen.devicePixelRatio), Math.round(imageArea.height * Screen.devicePixelRatio))
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                visible: previewCard._imageSource.length === 0 || previewImage.status === Image.Loading
                text: "image"
                font.pixelSize: Theming.iconSizeXXl
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
            }
        }

        // Text / Link preview
        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: previewFooter.top
            visible: previewCard._kind === "text" || previewCard._kind === "link"

            // Preview header badge
            Row {
                id: textHeader

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theming.spacingLg
                spacing: Theming.spacingMd

                Rectangle {
                    width: Math.round(40 * Theming.paddingMultiplier)
                    height: Math.round(40 * Theming.paddingMultiplier)
                    radius: Theming.radius
                    color: root._simple ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress) : Theming.primaryContainer

                    MatusIcon {
                        anchors.centerIn: parent
                        text: previewCard._kind === "link" ? "link" : "description"
                        font.pixelSize: Theming.iconSizeMd
                        color: root._simple ? Theming.surfaceOn : Theming.primaryContainerOn
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(2 * Theming.spacingMultiplier)

                    MatusText {
                        text: previewCard._kind === "link" ? "Link" : "Text"
                        size: Theming.fontSizeLarge
                        weight: MatusText.Weight.DemiBold
                        color: Theming.surfaceOn
                    }

                    MatusText {
                        visible: root._previewTruncated
                        text: "Preview truncated"
                        size: Theming.fontSizeSmallie
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    }
                }
            }

            // Scrollable text body
            Flickable {
                id: previewFlickable

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: textHeader.bottom
                anchors.topMargin: Theming.spacingMd
                anchors.bottom: parent.bottom
                anchors.leftMargin: Theming.spacingLg
                anchors.rightMargin: Theming.spacingLg
                anchors.bottomMargin: Theming.spacingMd
                clip: true
                contentWidth: width
                contentHeight: previewBodyText.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: MatusScrollBar {
                    flickable: previewFlickable
                }

                MatusTrackpadWheel {
                    flickable: previewFlickable
                }

                MatusText {
                    id: previewBodyText

                    width: previewFlickable.width
                    text: root._previewText.replace(/^(?:[ \t]*\n)+/, "").replace(/\n+$/, "")
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityNearFull)
                    size: Theming.fontSizeNormal
                    lineHeight: 1.25
                }
            }
        }

        // Preview card footer
        Rectangle {
            id: previewFooter

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: previewCard._footerHeight
            color: root._simple ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover) : Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)

            Image {
                id: footerAppIcon

                anchors.left: parent.left
                anchors.leftMargin: Theming.spacingLg
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(24 * Theming.paddingMultiplier)
                height: Math.round(24 * Theming.paddingMultiplier)
                visible: previewCard._appIconUrl.length > 0
                source: visible ? previewCard._appIconUrl : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
            }

            Column {
                anchors.left: footerAppIcon.visible ? footerAppIcon.right : parent.left
                anchors.leftMargin: footerAppIcon.visible ? Theming.spacingMd : Theming.spacingLg
                anchors.right: footerActions.left
                anchors.rightMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(2 * Theming.spacingMultiplier)

                MatusText {
                    width: parent.width
                    elide: Text.ElideRight
                    text: {
                        const e = previewCard._entry
                        if (!e)
                            return ""
                        const age = e.timestamp > 0 ? root._formatAge(e.timestamp, false) : ""
                        const name = e.appName
                        if (name !== "" && age !== "")
                            return name + " · " + age
                        if (name !== "")
                            return name + " · Copied before times were kept"
                        if (age !== "")
                            return age.charAt(0).toUpperCase() + age.slice(1)
                        return "Copied before times were kept"
                    }
                    size: Theming.fontSizeMedium
                    weight: MatusText.Weight.DemiBold
                    color: Theming.surfaceOn
                }

                MatusText {
                    width: parent.width
                    elide: Text.ElideRight
                    text: {
                        if (root._wiping)
                            return "Shift+Delete again wipes " + root._entries.length + (root._pins.length > 0 ? " unpinned" : " entries")
                        const e = previewCard._entry
                        if (!e)
                            return ""
                        if (previewCard._kind === "image") {
                            const sizeStr = e.sizeBytes || ""
                            if (e.dimensions && sizeStr)
                                return e.dimensions + " · " + sizeStr
                            return e.dimensions || sizeStr || e.imageType
                        }
                        if (previewCard._kind === "color") {
                            const hex = e.content.trim().toUpperCase()
                            const rgb = root._parseColorRgb(hex)
                            return rgb ? (hex + " · " + rgb) : hex
                        }
                        const body = root._previewText || ""
                        const chars = body.length
                        const lines = body.length > 0 ? body.replace(/\n+$/, "").split("\n").length : 0
                        const prefix = root._previewTruncated ? "over " : ""
                        return prefix + chars + (chars === 1 ? " character" : " characters") + (lines > 1 ? (" · " + lines + " lines") : "")
                    }
                    size: Theming.fontSizeSmallie
                    weight: MatusText.Weight.Medium
                    color: root._wiping ? Theming.error : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                }
            }

            Row {
                id: footerActions

                anchors.right: parent.right
                anchors.rightMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theming.spacingSm

                MatusIconButton {
                    iconName: "keep"
                    active: Boolean(previewCard._entry && previewCard._entry.isPin)
                    iconFill: active ? 1.0 : 0.0
                    flat: root._simple
                    morphShape: MaterialShape.Shape.Pill
                    buttonSize: Math.round(32 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    iconColor: active ? (root._simple ? Theming.primary : Theming.primaryOn) : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    onClicked: root.togglePinCurrent()
                }

                MatusIconButton {
                    iconName: root._wiping ? "warning" : "content_copy"
                    flat: root._simple
                    buttonSize: Math.round(32 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    iconColor: root._wiping ? Theming.error : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    onClicked: root.activateCurrent()
                }
            }
        }
    }

    // Empty preview placeholder when no item is selected
    Rectangle {
        anchors.left: leftPane.right
        anchors.leftMargin: root._gap
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        visible: previewCard._entry === null
        radius: Theming.radiusLg
        color: root._simple ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover) : Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

        MatusText {
            anchors.centerIn: parent
            text: "Select an item to preview"
            size: Theming.fontSizeNormal
            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
        }
    }
}

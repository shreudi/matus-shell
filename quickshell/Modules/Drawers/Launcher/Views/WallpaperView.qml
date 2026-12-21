pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Center-snap wallpaper carousel view.
Item {
    id: root

    property string filterText: ""

    property string _searchQuery: ""
    property string _selectedWallpaperUrl: ""
    property bool _indexSeeded: false
    property bool _suspended: false
    property bool _carouselGliding: false
    property bool _applyingWallpaper: false
    property real _lastCarouselMove: 0
    property int _lastPreviewIndex: -1
    readonly property int _cardHeight: Math.round(200 * Theming.paddingMultiplier)
    readonly property int _cardWidthMax: Math.round(_cardHeight * 16 / 9)
    readonly property int _midWidth: _cardHeight
    readonly property int _pillWidth: Math.round(_cardHeight * 9 / 16)
    readonly property int _parallaxPad: Math.round(_cardWidthMax * 0.2)
    readonly property int _carouselSpacing: Theming.spacing
    readonly property real _focusFalloff: _cardWidthMax / 2 + _carouselSpacing + _cardHeight / 2
    readonly property int _edgePad: Math.max(0, Math.round((carousel.width - root._cardWidthMax) / 2) - root._carouselSpacing)
    readonly property bool _sourceChooserActive: root._indexSeeded && !Theming.isCustomSource && MatusConfig.wallpaper.enabled && MatusMatugenService.sourceColors.length > 0 && MatusWallpaperService.isCurrentWallpaper(root._currentItemUrl())
    readonly property bool _sourcePreviewActive: root._sourceChooserActive && MatusMatugenService.previewSourceIndex >= 0
    property var _entryCache: ({})
    readonly property var _unifiedModel: {
        const items = []
        const cache = root._entryCache
        const rawQ = root._searchQuery.toLowerCase().trim()
        const isWeQuery = rawQ === "we" || rawQ === "wallpaper engine" || rawQ.indexOf("we ") === 0 || rawQ.indexOf("we:") === 0
        const weSubQuery = isWeQuery ? rawQ.replace(/^we:?\s*/, "").trim() : rawQ

        if (!isWeQuery && wallModel.status === FolderListModel.Ready) {
            for (let i = 0; i < wallModel.count; i++) {
                const u = wallModel.get(i, "fileUrl")
                const fname = wallModel.get(i, "fileName")
                const anim = MatusWallpaperService.isAnimated(u)
                const key = String(u)
                let cached = cache[key]
                if (!cached || cached.fileName !== fname || cached.isWE || cached.isAnimated !== anim) {
                    cached = {
                        "fileUrl": u,
                        "fileName": fname,
                        "isWE": false,
                        "weItem": null,
                        "isAnimated": anim
                    }
                    cache[key] = cached
                }
                items.push(cached)
            }
        }

        if (MatusWallpaperService.weAvailable && MatusWallpaperService.weItems) {
            const list = MatusWallpaperService.weItems
            for (let j = 0; j < list.length; j++) {
                const it = list[j]
                if (!it)
                    continue
                if (rawQ !== "") {
                    if (isWeQuery) {
                        if (weSubQuery !== "") {
                            const matchSubTitle = it.title && it.title.toLowerCase().indexOf(weSubQuery) !== -1
                            const matchSubId = it.id && it.id.indexOf(weSubQuery) !== -1
                            if (!matchSubTitle && !matchSubId)
                                continue
                        }
                    } else {
                        const matchTitle = it.title && it.title.toLowerCase().indexOf(rawQ) !== -1
                        const matchId = it.id && it.id.indexOf(rawQ) !== -1
                        const matchTag = rawQ === "wallpaper engine" || rawQ === "we"
                        const matchType = it.type && it.type.toLowerCase() === rawQ
                        if (!matchTitle && !matchId && !matchTag && !matchType)
                            continue
                    }
                }

                const weUrl = "file://" + it.path
                const weName = it.title || it.id || ""
                let weCached = cache[weUrl]
                if (!weCached || weCached.fileName !== weName || !weCached.isWE || weCached.weItem !== it) {
                    weCached = {
                        "fileUrl": weUrl,
                        "fileName": weName,
                        "isWE": true,
                        "weItem": it,
                        "isAnimated": true
                    }
                    cache[weUrl] = weCached
                }
                items.push(weCached)
            }
        }

        return items
    }

    signal closeRequested

    function _currentItemUrl() {
        if (carousel.currentIndex < 0 || carousel.currentIndex >= root._unifiedModel.length)
            return ""
        const item = root._unifiedModel[carousel.currentIndex]
        return item ? item.fileUrl : ""
    }

    function _resetToCurrent() {
        root._applyingWallpaper = false
        if (root._unifiedModel.length === 0) {
            root._indexSeeded = false
            root._lastPreviewIndex = -1
            return
        }
        root._indexSeeded = true
        let targetIdx = 0
        for (let i = 0; i < root._unifiedModel.length; i++) {
            if (MatusWallpaperService.isCurrentWallpaper(root._unifiedModel[i].fileUrl)) {
                targetIdx = i
                break
            }
        }
        carousel.currentIndex = targetIdx
        root._selectedWallpaperUrl = root._unifiedModel[targetIdx].fileUrl
        carousel.positionViewAtIndex(targetIdx, ListView.Center)
        root._lastPreviewIndex = targetIdx
        if (MatusConfig.wallpaper.livePreview)
            root._updatePreview()
    }

    // Seed one tick late so stacked signal handlers see a flushed _unifiedModel.
    function _seedCurrentIndex() {
        Qt.callLater(root._seedCurrentIndexNow)
    }

    function _seedCurrentIndexNow() {
        const rawQ = root._searchQuery.toLowerCase().trim()
        const isWeQuery = rawQ === "we" || rawQ === "wallpaper engine" || rawQ.indexOf("we ") === 0 || rawQ.indexOf("we:") === 0
        if (!isWeQuery && wallModel.status !== FolderListModel.Ready)
            return
        if (root._indexSeeded || root._unifiedModel.length === 0)
            return
        root._resetToCurrent()
    }

    function refresh() {
        _suspended = false
        searchDebounce.stop()
        _searchQuery = filterText.trim()
        _seedCurrentIndex()
    }

    function dismiss() {
        _suspended = true
        searchDebounce.stop()
        _searchQuery = ""
        previewDebounce.stop()
        glideResetTimer.stop()
        _carouselGliding = false
        _lastCarouselMove = 0
        _lastPreviewIndex = -1
        MatusMatugenService.previewSourceIndex = -1
        if (!root._applyingWallpaper && MatusWallpaperService.previewPath.length > 0)
            MatusWallpaperService.stopPreview()
        root._selectedWallpaperUrl = ""
        root._indexSeeded = false
    }

    function cancelPending() {
        searchDebounce.stop()
    }

    function selectUp() {
        carousel.decrementCurrentIndex()
    }

    function selectDown() {
        carousel.incrementCurrentIndex()
    }

    function cycleSourceIndex(delta) {
        if (!root._sourceChooserActive)
            return false
        const count = MatusMatugenService.sourceColors.length
        const current = MatusMatugenService.previewSourceIndex >= 0 ? MatusMatugenService.previewSourceIndex : MatusMatugenService.sourceIndex
        MatusMatugenService.previewSourceIndex = (current + delta + count) % count
        return true
    }

    function _updatePreview() {
        if (!MatusConfig.wallpaper.livePreview || root._applyingWallpaper)
            return
        if (root._suspended || !root._indexSeeded || root._unifiedModel.length === 0)
            return
        const targetUrl = root._currentItemUrl()
        if (!targetUrl || targetUrl.length === 0)
            return
        if (MatusConfig.wallpaper.parallaxEnabled && MatusWallpaperService.isAnimated(targetUrl))
            return
        MatusMatugenService.previewSourceIndex = -1
        const dir = root._lastPreviewIndex >= 0 ? (carousel.currentIndex > root._lastPreviewIndex ? 1 : carousel.currentIndex < root._lastPreviewIndex ? -1 : 0) : 0
        root._lastPreviewIndex = carousel.currentIndex
        MatusWallpaperService.startPreview(targetUrl, dir)
    }

    function activateCurrent() {
        if (root._applyingWallpaper)
            return
        if (root._unifiedModel.length === 0)
            return
        const targetUrl = root._currentItemUrl()
        if (!targetUrl || targetUrl.length === 0)
            return
        if (MatusConfig.wallpaper.parallaxEnabled && MatusWallpaperService.isAnimated(targetUrl)) {
            MatusLogger.warn("Launcher", "Cannot apply animated wallpaper while parallax is active")
            return
        }
        // Hold preview colour while matugen finishes to avoid flickering back.
        if (root._sourcePreviewActive) {
            MatusSoundService.playUi("ui-nav")
            MatusMatugenService.holdPreview()
            MatusMatugenService.setSourceIndex(MatusMatugenService.previewSourceIndex)
            MatusMatugenService.previewSourceIndex = -1
            MatusLogger.log("Launcher", "Applied source colour index " + MatusMatugenService.sourceIndex)
            closeRequested()
            return
        }
        root._applyingWallpaper = true
        MatusSoundService.playUi("ui-nav")
        MatusWallpaperService.applyWallpaper(targetUrl, !MatusConfig.wallpaper.livePreview)
        MatusLogger.log("Launcher", "Applied wallpaper from carousel")
        closeRequested()
    }

    implicitWidth: _cardWidthMax + 2 * (_carouselSpacing + _midWidth) + 2 * (_carouselSpacing + _pillWidth)
    implicitHeight: _cardHeight

    onFilterTextChanged: searchDebounce.schedule()

    on_SearchQueryChanged: {
        root._indexSeeded = false
        root._seedCurrentIndex()
    }

    on_UnifiedModelChanged: {
        if (!root._indexSeeded)
            root._seedCurrentIndex()
    }

    Component.onDestruction: {
        previewDebounce.stop()
        glideResetTimer.stop()
        MatusMatugenService.previewSourceIndex = -1
        if (!root._applyingWallpaper && MatusWallpaperService.previewPath.length > 0)
            MatusWallpaperService.stopPreview()
    }

    MatusDebounce {
        id: searchDebounce

        interval: 150
        onTriggered: root._searchQuery = root.filterText.trim()
    }

    MatusDebounce {
        id: previewDebounce

        interval: 120
        onTriggered: root._updatePreview()
    }

    Timer {
        id: glideResetTimer

        interval: MatusMotion.durationFastSpatial
        repeat: false
        onTriggered: root._carouselGliding = false
    }

    Connections {
        function onLivePreviewChanged() {
            if (!MatusConfig.wallpaper.livePreview) {
                previewDebounce.stop()
                if (MatusWallpaperService.previewPath.length > 0)
                    MatusWallpaperService.stopPreview()
            } else {
                root._updatePreview()
            }
        }

        function onParallaxEnabledChanged() {
            root._indexSeeded = false
            root._seedCurrentIndex()
        }

        target: MatusConfig.wallpaper
    }

    Connections {
        function onWeItemsChanged() {
            root._indexSeeded = false
            root._seedCurrentIndex()
        }

        target: MatusWallpaperService
    }

    Connections {
        function onCurrentPathChanged() {
            root._indexSeeded = false
            root._seedCurrentIndex()
        }

        target: MatusWallpaperService
    }

    FolderListModel {
        id: wallModel

        folder: MatusWallpaperService.effectiveDirectory
        nameFilters: {
            const stillExts = ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.avif"]
            const animatedExts = ["*.gif", "*.mp4", "*.m4v", "*.mkv", "*.webm", "*.mov", "*.avi"]
            const exts = MatusConfig.wallpaper.parallaxEnabled ? stillExts : stillExts.concat(animatedExts)
            const q = root._searchQuery
            if (q === "")
                return exts
            const typed = q.replace(/^\*+/, "")
            const dot = typed.lastIndexOf(".")
            const ext = (dot >= 0 ? typed.substring(dot + 1) : typed).toLowerCase()
            const typeExts = exts.filter(e => e.substring(2) === ext)
            if (typeExts.length > 0) {
                const stem = dot > 0 ? typed.substring(0, dot) : ""
                return typeExts.map(e => (stem === "" ? "" : "*" + stem) + e)
            }
            return exts.map(e => "*" + q + "*" + e.substring(1))
        }
        showDirs: false
        showDotAndDotDot: false
        caseSensitive: false
        sortCaseSensitive: false
        onStatusChanged: {
            if (status === FolderListModel.Ready) {
                root._indexSeeded = false
                root._seedCurrentIndex()
            }
        }
        onCountChanged: {
            if (status === FolderListModel.Ready && !root._indexSeeded)
                root._seedCurrentIndex()
        }
    }

    ScriptModel {
        id: wallScriptModel

        objectProp: "fileUrl"
        comparisonMode: ObjectComparison.Identity
        values: root._unifiedModel
        onValuesChanged: {
            if (root._suspended || root._unifiedModel.length === 0)
                return
            const targetUrl = root._selectedWallpaperUrl
            let targetIdx = -1
            if (targetUrl.length > 0) {
                for (let i = 0; i < root._unifiedModel.length; i++) {
                    if (root._unifiedModel[i].fileUrl === targetUrl) {
                        targetIdx = i
                        break
                    }
                }
            }
            if (targetIdx < 0) {
                for (let j = 0; j < root._unifiedModel.length; j++) {
                    if (MatusWallpaperService.isCurrentWallpaper(root._unifiedModel[j].fileUrl)) {
                        targetIdx = j
                        break
                    }
                }
            }
            if (targetIdx >= 0) {
                carousel.currentIndex = targetIdx
                carousel.positionViewAtIndex(targetIdx, ListView.Center)
                root._lastPreviewIndex = targetIdx
            }
        }
    }

    // Center-snap carousel
    ListView {
        id: carousel

        anchors.fill: parent
        clip: true
        orientation: ListView.Horizontal
        reuseItems: true
        cacheBuffer: root._cardWidthMax * 2
        spacing: root._carouselSpacing
        boundsBehavior: Flickable.StopAtBounds
        snapMode: ListView.SnapToItem
        highlightRangeMode: ListView.StrictlyEnforceRange
        highlightMoveDuration: root._carouselGliding ? MatusMotion.durationLarge : MatusMotion.durationFastSpatial
        preferredHighlightBegin: (width - root._cardWidthMax) / 2
        preferredHighlightEnd: preferredHighlightBegin
        onCurrentIndexChanged: {
            if (wallModel.status === FolderListModel.Ready || MatusWallpaperService.weAvailable) {
                const now = Date.now()
                root._carouselGliding = now - root._lastCarouselMove < MatusMotion.durationFastSpatial
                root._lastCarouselMove = now
                glideResetTimer.restart()
            } else {
                root._lastCarouselMove = 0
                root._carouselGliding = false
                glideResetTimer.stop()
            }
            if (!root._suspended && root._indexSeeded) {
                const newUrl = root._currentItemUrl()
                if (newUrl.length > 0)
                    root._selectedWallpaperUrl = newUrl
                MatusMatugenService.previewSourceIndex = -1
                if (MatusConfig.wallpaper.livePreview)
                    previewDebounce.schedule()
            }
        }
        model: wallScriptModel

        delegate: Item {
            id: wpCard

            required property int index
            required property var modelData
            readonly property url fileUrl: modelData ? modelData.fileUrl : ""
            readonly property string fileName: modelData ? modelData.fileName : ""
            readonly property bool isWE: modelData ? Boolean(modelData.isWE) : false
            readonly property var weItem: modelData ? modelData.weItem : null
            readonly property bool isAnimated: modelData ? Boolean(modelData.isAnimated) : false
            readonly property bool isCurrent: ListView.isCurrentItem
            readonly property bool isBlockedByParallax: wpCard.isAnimated && MatusConfig.wallpaper.parallaxEnabled
            readonly property bool isApplied: MatusWallpaperService.isCurrentWallpaper(wpCard.fileUrl)
            readonly property real centerNorm: (wpCard.x - carousel.contentX + wpCard.width / 2 - carousel.width / 2) / root._focusFalloff
            readonly property int indexOffset: wpCard.index - carousel.currentIndex

            width: wpCard.indexOffset === 0 ? root._cardWidthMax : Math.abs(wpCard.indexOffset) === 1 ? root._midWidth : root._pillWidth
            height: root._cardHeight
            z: isCurrent ? 2 : 1

            Behavior on width {
                MatusAnim {
                    type: MatusAnim.StandardLarge
                }
            }

            Rectangle {
                id: thumb

                anchors.fill: parent
                radius: Theming.radiusLg
                color: Theming.surfaceContainerHigh
                opacity: wpCard.isBlockedByParallax ? Theming.opacityDisabled : 1.0

                ClippingRectangle {
                    id: thumbClip

                    anchors.fill: parent
                    radius: thumb.radius
                    color: "transparent"

                    MatusWallVisual {
                        id: thumbImage

                        readonly property real parallaxNorm: Math.max(-1, Math.min(1, wpCard.centerNorm))

                        x: -root._parallaxPad - parallaxNorm * root._parallaxPad
                        width: root._cardWidthMax + 2 * root._parallaxPad
                        height: parent.height
                        path: wpCard.fileUrl
                    }
                }

                // Animated-source badge
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    anchors.margins: Theming.spacingSm
                    width: Math.round(Theming.iconCircleSize * 0.75)
                    height: width
                    radius: width / 2
                    color: wpCard.isBlockedByParallax ? Theming.errorContainer : Theming.withAlpha(Theming.surfaceContainerHighest, MatusConfig.appearance.layerTransparency)
                    visible: wpCard.isAnimated

                    MatusIcon {
                        anchors.centerIn: parent
                        text: wpCard.isBlockedByParallax ? "block" : (wpCard.isWE ? (wpCard.weItem && wpCard.weItem.type === "video" ? "movie" : "animation") : (wpCard.fileName.toLowerCase().endsWith(".gif") ? "animation" : "movie"))
                        color: wpCard.isBlockedByParallax ? Theming.errorContainerOn : Theming.surfaceOn
                        font.pixelSize: Theming.iconSizeSm
                    }
                }

                // Wallpaper Engine badge
                Rectangle {
                    id: weBadge

                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.margins: Theming.spacingSm
                    height: Math.round(Theming.iconCircleSize * 0.75)
                    width: weBadgeRow.implicitWidth + Theming.spacing
                    radius: height / 2
                    color: Theming.withAlpha(Theming.secondaryContainer, 0.90)
                    visible: wpCard.isWE
                    z: 2

                    Row {
                        id: weBadgeRow

                        anchors.centerIn: parent
                        spacing: Theming.spacingXs

                        MatusIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "toys"
                            font.pixelSize: Theming.iconSizeSm
                            color: Theming.secondaryContainerOn
                        }

                        MatusText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "WE"
                            size: Theming.fontSizeSmaller
                            weight: MatusText.Weight.Bold
                            color: Theming.secondaryContainerOn
                        }
                    }
                }

                Loader {
                    anchors.centerIn: parent
                    active: thumbImage.status !== Image.Ready
                    sourceComponent: MaterialLoadingIndicator {
                        implicitSize: Math.min(thumb.width, thumb.height) - Theming.spacingMd
                        loading: true
                    }
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: Theming.spacingSm
                    width: Math.round(Theming.iconCircleSize * 0.75)
                    height: width
                    radius: width / 2
                    color: Theming.primaryContainer
                    visible: wpCard.isApplied

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "check"
                        color: Theming.primaryContainerOn
                        font.pixelSize: Theming.iconSizeSm
                    }
                }

                // Filename pill
                Rectangle {
                    id: namePill

                    readonly property real leftOffset: (wpCard.isWE ? weBadge.width + Theming.spacingXs : 0) + Theming.spacingSm
                    readonly property real rightReserved: (wpCard.isApplied ? Math.round(Theming.iconCircleSize * 0.75) + Theming.spacingSm : 0) + Theming.spacingSm
                    readonly property real maxPillWidth: Math.max(0, wpCard.width - leftOffset - rightReserved)

                    anchors.top: parent.top
                    anchors.left: wpCard.isWE ? weBadge.right : parent.left
                    anchors.leftMargin: wpCard.isWE ? Theming.spacingXs : Theming.spacingSm
                    anchors.topMargin: Theming.spacingSm
                    width: Math.min(nameText.implicitWidth + 2 * Theming.spacing, maxPillWidth)
                    implicitHeight: nameText.implicitHeight + 2 * Theming.spacingSm
                    height: implicitHeight
                    radius: height / 2
                    color: Theming.withAlpha(Theming.surfaceContainerHighest, MatusConfig.appearance.layerTransparency)
                    opacity: wpCard.isCurrent ? 1.0 : 0.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }

                    MatusText {
                        id: nameText

                        anchors.fill: parent
                        anchors.leftMargin: Theming.spacing
                        anchors.rightMargin: Theming.spacing
                        text: wpCard.fileName
                        elide: Text.ElideMiddle
                        size: Theming.fontSizeSmaller
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: wpCard.isBlockedByParallax ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                    onClicked: {
                        if (wpCard.isBlockedByParallax)
                            return
                        if (wpCard.isCurrent) {
                            root.activateCurrent()
                        } else {
                            MatusSoundService.playUi("ui-nav")
                            carousel.currentIndex = wpCard.index
                        }
                    }
                }
            }
        }

        header: Item {
            width: root._edgePad
            height: 1
        }

        footer: Item {
            width: root._edgePad
            height: 1
        }

        // Map vertical wheel to horizontal carousel scroll
        WheelHandler {
            id: wheel

            property real accum: 0

            onWheel: event => {
                wheel.accum += event.angleDelta.y - event.angleDelta.x
                while (wheel.accum <= -120) {
                    carousel.incrementCurrentIndex()
                    wheel.accum += 120
                }
                while (wheel.accum >= 120) {
                    carousel.decrementCurrentIndex()
                    wheel.accum -= 120
                }
                event.accepted = true
            }
        }
    }

    // Source-colour swatch dock
    Rectangle {
        id: swatchDock

        anchors.bottom: carousel.bottom
        anchors.horizontalCenter: carousel.horizontalCenter
        anchors.bottomMargin: Theming.spacingSm
        z: 10
        implicitWidth: swatchRow.implicitWidth + 2 * Theming.spacing
        implicitHeight: swatchRow.implicitHeight + 2 * Theming.spacing
        radius: height / 2
        color: Theming.withAlpha(Theming.surfaceContainerHighest, MatusConfig.appearance.layerTransparency)
        opacity: root._sourceChooserActive ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        Row {
            id: swatchRow

            anchors.centerIn: parent
            spacing: Theming.spacing

            Repeater {
                model: MatusMatugenService.sourceColors.length

                delegate: Item {
                    id: swatchSlot

                    required property int index
                    readonly property bool active: (MatusMatugenService.previewSourceIndex >= 0 ? MatusMatugenService.previewSourceIndex : MatusMatugenService.sourceIndex) === swatchSlot.index
                    readonly property var colors: MatusMatugenService.sourceSwatchFor(swatchSlot.index)

                    width: Math.round(30 * Theming.paddingMultiplier)
                    height: width

                    MatusColorSwatch {
                        anchors.fill: parent
                        colors: swatchSlot.colors
                        opacity: swatchSlot.active ? 1.0 : Theming.opacityHint
                        scale: swatchSlot.active ? 1.15 : 1.0

                        Behavior on scale {
                            MatusAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            MatusSoundService.playUi("ui-click")
                            MatusMatugenService.previewSourceIndex = swatchSlot.index
                        }
                    }
                }
            }
        }
    }

    // Empty state
    Column {
        id: emptyState

        anchors.centerIn: parent
        spacing: Theming.spacingSm
        visible: carousel.count === 0

        MatusIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root._searchQuery !== "" ? "search_off" : "wallpaper"
            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
            font.pixelSize: Theming.iconSizeXXl
        }

        MatusText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: {
                if (!MatusConfig.wallpaper.enabled)
                    return "Wallpaper manager is disabled"
                if (root._searchQuery !== "")
                    return "No wallpapers match \"" + root._searchQuery + "\""
                return "No wallpapers found in\n" + MatusWallpaperService.effectiveDirectory
            }
            horizontalAlignment: Text.AlignHCenter
            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
            size: Theming.fontSizeSmall
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Overlays
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

Item {
    id: root

    property string searchQuery: ""
    property string wsSearchQuery: ""
    property int activeCategory: 0
    property int activeSort: 0
    property var tone: null
    property int weMode: WallpaperPickerTypes.WeMode.Installed
    property int wsSortIndex: 0
    property int wsCategory: 0
    readonly property bool canUnsubscribe: !MatusConfig.wallpaper.parallaxEnabled && root.weMode === WallpaperPickerTypes.WeMode.Installed && MatusWallpaperService.steamConnected && root._currentSelectedWeItem !== null
    readonly property var effTone: tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    property string _wsQuery: ""
    property string _selectedWeId: ""
    readonly property var _wsSortTypes: [3, 0, 1, 9, 21]
    readonly property var _wsCategoryTags: [[], ["Scene"], ["Video"]]
    readonly property var _currentSelectedWeItem: {
        if (root._selectedWeId.length > 0)
            return MatusWallpaperService.weItemFor(root._selectedWeId)
        if (MatusWallpaperService.isWallpaperEngine(MatusWallpaperService.currentPath))
            return MatusWallpaperService.weItemFor(MatusWallpaperService.currentPath)
        return root._filteredWeItems.length > 0 ? root._filteredWeItems[0] : null
    }
    readonly property var _filteredWeItems: {
        var list = MatusWallpaperService.weItems
        if (!list || list.length === 0)
            return []
        var q = root.searchQuery.toLowerCase().trim()
        var cat = root.activeCategory
        var filtered = []
        for (var i = 0; i < list.length; i++) {
            var item = list[i]
            if (!item)
                continue
            if (cat === 1 && item.type !== "scene")
                continue
            if (cat === 2 && item.type !== "video")
                continue
            if (q !== "") {
                var titleMatch = item.title && item.title.toLowerCase().indexOf(q) !== -1
                var idMatch = item.id && item.id.indexOf(q) !== -1
                if (!titleMatch && !idMatch)
                    continue
            }
            filtered.push(item)
        }
        filtered.sort(function (a, b) {
            var ta = (a.title || "").toLowerCase()
            var tb = (b.title || "").toLowerCase()
            if (root.activeSort === 1)
                return tb < ta ? -1 : (tb > ta ? 1 : 0)
            return ta < tb ? -1 : (ta > tb ? 1 : 0)
        })
        return filtered
    }

    function searchWorkshop(page, query): void {
        if (!MatusWallpaperService.steamAvailable)
            return
        var targetPage = page !== undefined ? page : MatusWallpaperService.weSearchPage
        if (targetPage < 1)
            targetPage = 1
        var rawQuery = query !== undefined ? query : root.wsSearchQuery
        root._wsQuery = (rawQuery || "").trim()
        MatusWallpaperService.searchWorkshop(root._wsQuery, root._wsSortTypes[root.wsSortIndex], targetPage, root._wsCategoryTags[root.wsCategory])
    }

    function applyRandom(): void {
        if (root.weMode === WallpaperPickerTypes.WeMode.Installed) {
            var list = root._filteredWeItems
            if (list.length === 0)
                return
            var r = Math.floor(Math.random() * list.length)
            if (list[r] && list[r].path)
                MatusWallpaperService.applyWallpaper(list[r].path, true)
        }
    }

    function requestUnsubscribe(): void {
        if (!root.canUnsubscribe)
            return
        var item = root._currentSelectedWeItem
        var title = item.title || item.id
        unsubConfirmPopup.show("Unsubscribe Wallpaper", title, "Are you sure you want to unsubscribe from \"" + title + "\"? This will remove it from your Steam Workshop subscriptions and delete it from your local library.", "Unsubscribe")
    }

    function refresh(): void {
        if (root.weMode === WallpaperPickerTypes.WeMode.Installed) {
            MatusWallpaperService.refreshWallpaperEngine()
            MatusWallpaperService.refreshWorkshopInventory()
        } else {
            MatusWallpaperService.refreshStatus()
            MatusWallpaperService.refreshWorkshopInventory()
            root.searchWorkshop()
        }
    }

    onSearchQueryChanged: {
        if (weGrid.visible)
            weGrid.restartCascade()
    }
    onActiveCategoryChanged: {
        if (weGrid.visible)
            weGrid.restartCascade()
    }
    onActiveSortChanged: {
        if (weGrid.visible)
            weGrid.restartCascade()
    }

    Connections {
        function onWeSearchingChanged() {
            if (!MatusWallpaperService.weSearching && wsGrid.visible && wsGrid.count > 0)
                wsGrid.restartCascade()
        }

        target: MatusWallpaperService
    }

    // Parallax blocker banner
    Item {
        anchors.fill: parent
        visible: MatusConfig.wallpaper.parallaxEnabled

        ColumnLayout {
            anchors.centerIn: parent
            spacing: Theming.spacingMd
            width: Math.min(parent.width - (Theming.spacingXl * 2), Math.round(480 * Theming.paddingMultiplier))

            MaterialShapeIcon {
                Layout.alignment: Qt.AlignHCenter
                shape: MaterialShape.Shape.Cookie7Sided
                restShape: MaterialShape.Shape.Cookie7Sided
                iconName: "layers_clear"
                iconSize: Math.round(44 * Theming.fontMultiplier)
                padding: Math.round(24 * Theming.paddingMultiplier)
                containerColor: root.effTone.acc
                iconColor: root.effTone.accOn
            }

            MatusText {
                Layout.alignment: Qt.AlignHCenter
                text: "Wallpaper Engine Disabled"
                color: root.effTone.on
                size: Theming.fontSizeLarge
                weight: MatusText.Weight.Bold
                horizontalAlignment: Text.AlignHCenter
            }

            MatusText {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                text: "Wallpaper Engine rendering requires external delegation via skwd, which is disabled while Parallax is turned on."
                color: root.effTone.onVariant
                size: Theming.fontSizeSmall
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }

            MatusButton {
                Layout.alignment: Qt.AlignHCenter
                iconName: "check"
                text: "Disable Parallax"
                customColor: root.effTone.acc
                customTextColor: root.effTone.accOn
                onClicked: {
                    MatusConfig.wallpaper.parallaxEnabled = false
                    MatusLogger.log("Wp", "Disabled parallax to enable Wallpaper Engine")
                }
            }
        }
    }

    // Main Wallpaper Engine content — active only when parallax is off
    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        visible: !MatusConfig.wallpaper.parallaxEnabled

        // Download status pill (Workshop mode)
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Theming.spacingMd
            implicitWidth: statusStripRow.implicitWidth + (Theming.spacingLg * 2)
            implicitHeight: Math.round(36 * Theming.paddingMultiplier)
            radius: height / 2
            visible: root.weMode === WallpaperPickerTypes.WeMode.Workshop && (MatusWallpaperService.weDownloadActiveCount > 0 || MatusWallpaperService.weDownloadErrorCount > 0)
            color: MatusWallpaperService.weDownloadErrorCount > 0 ? Theming.errorContainer : root.effTone.well

            RowLayout {
                id: statusStripRow

                anchors.centerIn: parent
                spacing: Theming.spacingSm

                MatusSpinner {
                    running: MatusWallpaperService.weDownloadActiveCount > 0
                    visible: running
                    font.pixelSize: Theming.iconSizeSm
                    color: MatusWallpaperService.weDownloadErrorCount > 0 ? Theming.errorContainerOn : root.effTone.acc
                }

                MatusText {
                    text: {
                        var errs = MatusWallpaperService.weDownloadErrorCount
                        var act = MatusWallpaperService.weDownloadActiveCount
                        var parts = []
                        if (act > 0)
                            parts.push(act === 1 ? "Downloading 1 wallpaper..." : "Downloading " + act + " wallpapers...")
                        if (errs > 0)
                            parts.push(errs === 1 ? "1 failed" : errs + " failed")
                        return parts.join(" \u00b7 ")
                    }
                    color: MatusWallpaperService.weDownloadErrorCount > 0 ? Theming.errorContainerOn : root.effTone.on
                    size: Theming.fontSizeSmaller
                    weight: MatusText.Weight.Medium
                }
            }
        }

        // Content Stack: Installed Grid vs Workshop Grid
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: root.weMode

            // 0: Installed Grid
            Item {
                WallpaperGrid {
                    id: weGrid

                    property int _lastCount: 0

                    anchors.fill: parent
                    onCountChanged: {
                        if (_lastCount === 0 && count > 0 && visible)
                            restartCascade()
                        _lastCount = count
                    }

                    model: ScriptModel {
                        objectProp: "id"
                        values: root._filteredWeItems
                    }

                    delegate: WallpaperMediaCard {
                        required property int index
                        required property var modelData

                        readonly property string _itemPath: (modelData && modelData.path) || ""
                        readonly property string _itemTitle: (modelData && (modelData.title || modelData.id)) || ""
                        readonly property string _itemId: (modelData && modelData.id) ? String(modelData.id) : ""
                        readonly property string _itemType: (modelData && modelData.type) || "scene"

                        width: weGrid.itemWidth
                        height: weGrid.itemHeight
                        cascadeT: weGrid.cascadeTFor(index)
                        mediaPath: _itemPath
                        titleText: _itemTitle
                        isCurrent: MatusWallpaperService.isCurrentWallpaper(_itemPath)
                        isSelected: root._selectedWeId === _itemId
                        showTypeBadge: true
                        typeBadgeIcon: _itemType === "video" ? "movie" : "animation"
                        showBrokenIcon: true
                        tone: root.effTone
                        onActivated: {
                            root._selectedWeId = _itemId
                            MatusWallpaperService.applyWallpaper(_itemPath, true)
                        }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    visible: weGrid.count === 0 && !MatusConfig.wallpaper.parallaxEnabled
                    width: Math.min(parent.width - (Theming.spacingXl * 2), Math.round(460 * Theming.paddingMultiplier))
                    spacing: Theming.spacingMd

                    MaterialWatermark {
                        Layout.alignment: Qt.AlignHCenter
                    }

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        text: {
                            if (MatusWallpaperService.weError && MatusWallpaperService.weError.length > 0)
                                return "Wallpaper Engine Error"
                            if (root.searchQuery.trim() !== "")
                                return "No matches found"
                            if (MatusWallpaperService.weItems.length === 0)
                                return "No Wallpaper Engine items"
                            return "Nothing in this category"
                        }
                        color: root.effTone.on
                        size: Theming.fontSizeLarge
                        weight: MatusText.Weight.DemiBold
                        horizontalAlignment: Text.AlignHCenter
                    }

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillWidth: true
                        text: {
                            if (MatusWallpaperService.weError && MatusWallpaperService.weError.length > 0)
                                return MatusWallpaperService.weError
                            if (root.searchQuery.trim() !== "")
                                return "No Wallpaper Engine items match \"" + root.searchQuery + "\""
                            if (MatusWallpaperService.weItems.length === 0)
                                return "Checked " + (MatusWallpaperService.weWorkshopDir || MatusConfig.wallpaper.weWorkshopDir || "~/.steam/steam/steamapps/workshop/content/431960")
                            return "Try switching to All or another category"
                        }
                        color: root.effTone.onVariant
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        size: Theming.fontSizeSmall
                    }
                }
            }

            // 1: Workshop Grid
            Item {
                WallpaperGrid {
                    id: wsGrid

                    anchors.fill: parent

                    model: ScriptModel {
                        objectProp: "id"
                        values: MatusWallpaperService.weSearchResults
                    }

                    delegate: WallpaperWorkshopCard {
                        width: wsGrid.itemWidth
                        height: wsGrid.itemHeight
                        cascadeT: wsGrid.cascadeTFor(index)
                        tone: root.effTone
                    }
                }

                // Searching indicator
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: MatusWallpaperService.weSearching && wsGrid.count === 0
                    spacing: Theming.spacingMd

                    MatusSpinner {
                        Layout.alignment: Qt.AlignHCenter
                        running: MatusWallpaperService.weSearching
                        font.pixelSize: Theming.iconSizeXl
                        color: root.effTone.acc
                    }

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Searching Steam Workshop..."
                        color: root.effTone.onVariant
                        size: Theming.fontSizeSmall
                    }
                }

                // Empty / error state
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: !MatusWallpaperService.weSearching && wsGrid.count === 0
                    width: Math.min(parent.width - (Theming.spacingXl * 2), Math.round(460 * Theming.paddingMultiplier))
                    spacing: Theming.spacingMd

                    MaterialShapeIcon {
                        Layout.alignment: Qt.AlignHCenter
                        shape: MaterialShape.Shape.Cookie6Sided
                        restShape: MaterialShape.Shape.Cookie6Sided
                        iconName: {
                            if (!MatusWallpaperService.steamAvailable || !MatusWallpaperService.steamConnected)
                                return "cloud_off"
                            if (MatusWallpaperService.weSearchError.length > 0)
                                return "error_outline"
                            return "search_off"
                        }
                        iconSize: Math.round(36 * Theming.fontMultiplier)
                        padding: Math.round(20 * Theming.paddingMultiplier)
                        containerColor: MatusWallpaperService.weSearchError.length > 0 ? Theming.errorContainer : root.effTone.well
                        iconColor: MatusWallpaperService.weSearchError.length > 0 ? Theming.errorContainerOn : root.effTone.acc
                    }

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        text: {
                            if (!MatusWallpaperService.steamAvailable)
                                return "Steam client unavailable"
                            if (!MatusWallpaperService.steamConnected)
                                return "Steam not connected"
                            if (MatusWallpaperService.weSearchError.length > 0)
                                return "Workshop search failed"
                            if (root._wsQuery.trim() !== "")
                                return "No wallpapers found"
                            return "No Workshop results"
                        }
                        color: root.effTone.on
                        size: Theming.fontSizeLarge
                        weight: MatusText.Weight.DemiBold
                        horizontalAlignment: Text.AlignHCenter
                    }

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillWidth: true
                        text: {
                            if (!MatusWallpaperService.steamAvailable)
                                return "Steam must be installed to browse Wallpaper Engine Workshop items."
                            if (!MatusWallpaperService.steamConnected)
                                return MatusWallpaperService.steamOfflineMessage
                            if (MatusWallpaperService.weSearchError.length > 0)
                                return MatusWallpaperService.weSearchError
                            if (root._wsQuery.trim() !== "")
                                return "No wallpapers match \"" + root._wsQuery + "\""
                            return "Try a different sort or category filter"
                        }
                        color: root.effTone.onVariant
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        size: Theming.fontSizeSmall
                    }

                    MatusButton {
                        Layout.alignment: Qt.AlignHCenter
                        visible: MatusWallpaperService.steamConnected && MatusWallpaperService.weSearchError.length > 0
                        iconName: "refresh"
                        text: "Retry"
                        customColor: root.effTone.acc
                        customTextColor: root.effTone.accOn
                        onClicked: root.searchWorkshop()
                    }
                }
            }
        }
    }

    // Confirmation popup for unsubscribing workshop item
    MatusConfirmPopup {
        id: unsubConfirmPopup

        bar: ({
                "screen": (QsWindow.window && QsWindow.window.screen) ? QsWindow.window.screen : Quickshell.screens[0]
            })
        confirmColor: Theming.error
        confirmTextColor: Theming.errorOn
        onConfirmed: {
            if (root._currentSelectedWeItem) {
                MatusLogger.log("Wp", "Confirmed unsubscribe for workshop item " + root._currentSelectedWeItem.id)
                MatusWallpaperService.unsubscribeWorkshop(root._currentSelectedWeItem.id)
                root._selectedWeId = ""
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Modules.Hub

Item {
    id: root

    required property HubState hubState
    property var tone: null
    readonly property var effTone: tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    property int _activeProvider: WallpaperPickerTypes.Provider.Local
    property int _weMode: WallpaperPickerTypes.WeMode.Installed
    property string _localTypedQuery: ""
    property string _localSearchQuery: ""
    property string _weInstalledTypedQuery: ""
    property string _weInstalledSearchQuery: ""
    property string _wsTypedQuery: ""
    property string _wsSearchQuery: ""
    property int _localSort: 0 // Default: Date added (newest first)
    property int _localCategory: 0
    property int _weInstalledSort: 0 // 0: A to Z, 1: Z to A
    property int _weInstalledCategory: 0 // 0: All, 1: Scenes, 2: Videos
    property int _wsSortIndex: 0 // 0: Trending, 1: Top Rated, 2: Newest, 3: Most Subscribed, 4: Recently Updated
    property int _wsCategory: 0 // 0: All, 1: Scenes, 2: Videos
    property bool _weEverOpened: false
    property bool _wallhavenEverOpened: false

    readonly property bool _isLocal: _activeProvider === WallpaperPickerTypes.Provider.Local
    readonly property bool _isWe: _activeProvider === WallpaperPickerTypes.Provider.WallpaperEngine
    readonly property bool _isWallhaven: _activeProvider === WallpaperPickerTypes.Provider.Wallhaven
    readonly property bool _isWeWorkshop: _isWe && _weMode === WallpaperPickerTypes.WeMode.Workshop
    readonly property bool _searchEnabled: !_isWallhaven && !(_isWe && MatusConfig.wallpaper.parallaxEnabled) && (!_isWeWorkshop || MatusWallpaperService.steamAvailable)
    readonly property string _currentTypedQuery: _isWeWorkshop ? _wsTypedQuery : (_isWe ? _weInstalledTypedQuery : _localTypedQuery)
    readonly property int _currentSort: _isWe ? (_isWeWorkshop ? _wsSortIndex : _weInstalledSort) : _localSort
    readonly property int _currentCategory: _isWe ? (_isWeWorkshop ? _wsCategory : _weInstalledCategory) : _localCategory

    function _closePopups(): void {
        floatingBar.sortPopupOpen = false
        floatingBar.folderPopupOpen = false
    }

    function _flushSearchBeforeSwitch(): void {
        localSearchDebounce.stop()
        if (wsSearchDebounce.running || root._wsTypedQuery !== root._wsSearchQuery)
            root._wsSearchQuery = root._wsTypedQuery
        wsSearchDebounce.stop()
        root._localSearchQuery = root._localTypedQuery
        root._weInstalledSearchQuery = root._weInstalledTypedQuery
    }

    function _setTypedQuery(q: string): void {
        if (root._isWeWorkshop) {
            root._wsTypedQuery = q
            if (MatusWallpaperService.steamAvailable)
                wsSearchDebounce.schedule()
        } else if (root._isWe) {
            root._weInstalledTypedQuery = q
            localSearchDebounce.schedule()
        } else {
            root._localTypedQuery = q
            localSearchDebounce.schedule()
        }
    }

    function _commitQuery(q: string): void {
        localSearchDebounce.stop()
        wsSearchDebounce.stop()
        if (root._isWeWorkshop) {
            root._wsTypedQuery = q
            root._wsSearchQuery = q
            if (MatusWallpaperService.steamAvailable && weLoader.item)
                weLoader.item.searchWorkshop(1, q)
        } else if (root._isWe) {
            root._weInstalledTypedQuery = q
            root._weInstalledSearchQuery = q
        } else {
            root._localTypedQuery = q
            root._localSearchQuery = q
        }
    }

    focus: true

    onVisibleChanged: {
        if (visible)
            root.forceActiveFocus()
    }

    Component.onCompleted: {
        if (MatusConfig.wallpaper.parallaxEnabled && root._localCategory >= 2)
            root._localCategory = 0
        if (visible)
            root.forceActiveFocus()
    }

    Keys.onEscapePressed: function (event) {
        if (floatingBar.sortPopupOpen || floatingBar.folderPopupOpen) {
            root._closePopups()
            event.accepted = true
        }
    }

    // Debounced local / installed WE filter update
    MatusDebounce {
        id: localSearchDebounce

        interval: 150
        onTriggered: {
            root._localSearchQuery = root._localTypedQuery
            root._weInstalledSearchQuery = root._weInstalledTypedQuery
        }
    }

    // Debounced Steam Workshop query
    MatusDebounce {
        id: wsSearchDebounce

        interval: 400
        onTriggered: {
            root._wsSearchQuery = root._wsTypedQuery
            if (MatusWallpaperService.steamAvailable && weLoader.item)
                weLoader.item.searchWorkshop(1, root._wsSearchQuery)
        }
    }

    Connections {
        function onParallaxEnabledChanged() {
            // GIF and video categories vanish under parallax — clamp off them.
            if (MatusConfig.wallpaper.parallaxEnabled && root._localCategory >= 2)
                root._localCategory = 0
        }

        target: MatusConfig.wallpaper
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(16 * Theming.spacingMultiplier)

        // Header matching HubChapterHeader position & margins
        WallpaperPickerHeader {
            id: pickerHeader

            Layout.fillWidth: true
            Layout.topMargin: Math.round(8 * Theming.paddingMultiplier)
            Layout.leftMargin: Math.round(8 * Theming.paddingMultiplier)
            Layout.rightMargin: Math.round(8 * Theming.paddingMultiplier)

            hubState: root.hubState
            activeProvider: root._activeProvider
            weMode: root._weMode
            hasOpenPopup: floatingBar.sortPopupOpen || floatingBar.folderPopupOpen
            tone: root.effTone
            onDismissPopupsRequested: root._closePopups()
            onProviderSelected: function (index) {
                root._closePopups()
                root._flushSearchBeforeSwitch()
                root._activeProvider = index
                if (index === WallpaperPickerTypes.Provider.WallpaperEngine) {
                    MatusWallpaperService.refreshStatus()
                    MatusWallpaperService.refreshWorkshopInventory()
                    if (MatusWallpaperService.weItems.length === 0)
                        MatusWallpaperService.refreshWallpaperEngine()
                    if (root._weEverOpened && weLoader.item && root._weMode === WallpaperPickerTypes.WeMode.Workshop && MatusWallpaperService.steamAvailable && MatusWallpaperService.weSearchResults.length === 0 && !MatusWallpaperService.weSearching)
                        weLoader.item.searchWorkshop(1, root._wsSearchQuery)
                    root._weEverOpened = true
                } else if (index === WallpaperPickerTypes.Provider.Wallhaven) {
                    root._wallhavenEverOpened = true
                }
            }
            onWeModeSelected: function (mode) {
                root._closePopups()
                root._flushSearchBeforeSwitch()
                root._weMode = mode
                if (mode === WallpaperPickerTypes.WeMode.Workshop) {
                    MatusWallpaperService.refreshStatus()
                    MatusWallpaperService.refreshWorkshopInventory()
                    if (weLoader.item && MatusWallpaperService.steamAvailable && MatusWallpaperService.weSearchResults.length === 0 && !MatusWallpaperService.weSearching)
                        weLoader.item.searchWorkshop(1, root._wsSearchQuery)
                }
            }
        }

        // Main rounded content container card (matches HubChapterView card geometry)
        ClippingRectangle {
            id: contentCard

            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Math.round(36 * Theming.radiusMultiplier)
            color: root.effTone.bg

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.DefaultEffects
                }
            }

            // Base hover sink keeps delivery agent's hoveredLeafItemFound true (gotchas §14)
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
            }

            // Provider views (keep bottom padding so contentCard's inner outline stays visible)
            Item {
                anchors.fill: parent
                anchors.bottomMargin: Theming.spacingLg

                TapHandler {
                    onTapped: root.forceActiveFocus()
                }

                StackLayout {
                    id: providerStack

                    anchors.fill: parent
                    currentIndex: root._activeProvider

                    // 0: Local Wallpapers
                    WallpaperLocalView {
                        id: localView

                        searchQuery: root._localSearchQuery
                        activeCategory: root._localCategory
                        activeSort: root._localSort
                        tone: root.effTone
                    }

                    // 1: Wallpaper Engine
                    Loader {
                        id: weLoader

                        active: root._weEverOpened
                        onLoaded: {
                            if (root._isWeWorkshop && MatusWallpaperService.steamAvailable && MatusWallpaperService.weSearchResults.length === 0 && !MatusWallpaperService.weSearching)
                                item.searchWorkshop(1, root._wsSearchQuery)
                        }

                        sourceComponent: WallpaperEngineView {
                            weMode: root._weMode
                            searchQuery: root._weInstalledSearchQuery
                            wsSearchQuery: root._wsSearchQuery
                            activeCategory: root._weInstalledCategory
                            activeSort: root._weInstalledSort
                            wsSortIndex: root._wsSortIndex
                            wsCategory: root._wsCategory
                            tone: root.effTone
                        }
                    }

                    // 2: Wallhaven
                    Loader {
                        id: wallhavenLoader

                        active: root._wallhavenEverOpened

                        sourceComponent: WallpaperWallhavenView {
                            tone: root.effTone
                        }
                    }
                }
            }

            // Dismiss popups on click anywhere in contentCard outside the floating bar/popups
            MouseArea {
                anchors.fill: parent
                z: 15
                visible: floatingBar.sortPopupOpen || floatingBar.folderPopupOpen
                onClicked: root._closePopups()
            }

            // Connected bar dock sitting right above contentCard's bottom padding
            WallpaperFloatingBar {
                id: floatingBar

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                z: 20
                opacity: !root._isWallhaven ? 1.0 : 0.0
                visible: opacity > 0.01
                enabled: !root._isWallhaven
                activeProvider: root._activeProvider
                weMode: root._weMode
                typedQuery: root._currentTypedQuery
                searchEnabled: root._searchEnabled
                activeSort: root._currentSort
                activeCategory: root._currentCategory
                canUnsubscribe: Boolean(weLoader.item?.canUnsubscribe)
                tone: root.effTone

                onRandomRequested: {
                    if (root._isLocal) {
                        localView.applyRandom()
                    } else if (root._isWe && !MatusConfig.wallpaper.parallaxEnabled && weLoader.item) {
                        weLoader.item.applyRandom()
                    }
                }

                onRefreshRequested: {
                    if (root._isWe && weLoader.item) {
                        weLoader.item.refresh()
                    } else {
                        MatusWallpaperService.refreshStatus()
                    }
                }

                onFolderPickRequested: {
                    MatusYadService.pick({
                        "title": "Pick wallpaper folder",
                        "directory": true
                    }, function (path) {
                        MatusWallpaperService.addDirectory(path)
                    })
                }

                onQueryChanged: function (newQuery) {
                    root._setTypedQuery(newQuery)
                }

                onQuerySubmitted: root._commitQuery(root._currentTypedQuery)
                onQueryCleared: root._commitQuery("")

                onPageRequested: function (page) {
                    if (root._isWeWorkshop && weLoader.item)
                        weLoader.item.searchWorkshop(page, root._wsSearchQuery)
                }

                onUnsubscribeRequested: {
                    if (root._isWe && weLoader.item)
                        weLoader.item.requestUnsubscribe()
                }

                onSortSelected: function (sortIdx) {
                    if (root._isWe) {
                        if (root._isWeWorkshop) {
                            root._wsSortIndex = sortIdx
                            if (weLoader.item)
                                weLoader.item.searchWorkshop(1, root._wsSearchQuery)
                        } else {
                            root._weInstalledSort = sortIdx
                        }
                    } else {
                        root._localSort = sortIdx
                    }
                }

                onCategorySelected: function (catIdx) {
                    if (root._isWe) {
                        if (root._isWeWorkshop) {
                            root._wsCategory = catIdx
                            if (weLoader.item)
                                weLoader.item.searchWorkshop(1, root._wsSearchQuery)
                        } else {
                            root._weInstalledCategory = catIdx
                        }
                    } else {
                        root._localCategory = catIdx
                    }
                }

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }
    }
}

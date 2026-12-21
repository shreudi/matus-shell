pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Overlays
import qs.Modules.Hub
import qs.Modules.Hub.Components
import qs.Modules.Hub.WallpaperPicker

// Desktop Settings Hub window backed by MatusFloatingWindow
MatusFloatingWindow {
    id: root

    readonly property HubState hubState: HubState {}
    readonly property var currentTone: hubState.viewMode === HubState.ViewMode.Chapter ? HubRegistry.cardTone(hubState.currentChapterSlug) : (hubState.viewMode === HubState.ViewMode.WallpaperPicker ? HubRegistry.cardTone("style") : null)

    property int _presentedViewMode: HubState.ViewMode.Home
    property int _navDirection: 1

    function _viewRank(mode: int): int {
        if (mode === HubState.ViewMode.Chapter)
            return 1
        if (mode === HubState.ViewMode.WallpaperPicker)
            return 2
        return 0
    }

    function _commitViewMode(nextMode: int): void {
        const prevRank = root._viewRank(root._presentedViewMode)
        const nextRank = root._viewRank(nextMode)
        if (prevRank !== nextRank)
            root._navDirection = nextRank > prevRank ? 1 : -1
        root._presentedViewMode = nextMode
    }

    function toggleWallpaperPicker(): void {
        const onWallpaperPicker = root.hubState.viewMode === HubState.ViewMode.WallpaperPicker
        if (root.isOpen && onWallpaperPicker) {
            root.close()
        } else {
            root.hubState.openWallpaperPicker()
            if (!root.isOpen)
                root.open()
        }
    }

    function openRoute(route: string): void {
        root.hubState.openRoute(route)
        if (!root.isOpen)
            root.open()
    }

    function toggleWidgetSettings(route: var): void {
        const targetRoute = typeof route === "string" && route !== "" ? route : "widgets"
        const onWidgetsOverview = root.hubState.viewMode === HubState.ViewMode.Chapter && root.hubState.currentChapterSlug === "widgets"
        if (root.isOpen && onWidgetsOverview && targetRoute === "widgets") {
            root.close()
        } else {
            root.hubState.openRoute(targetRoute)
            if (!root.isOpen)
                root.open()
        }
    }

    title: "matushell:hub"
    visible: false
    implicitWidth: 1240
    implicitHeight: 800
    enableShadow: false
    minimumSize: Qt.size(960, 640)

    onIsOpenChanged: MatusSoundService.playPanel(isOpen)
    onCloseFinished: {
        const page = chapterView.currentItem?.currentItem
        if (page && typeof page.resetDropdowns === "function")
            page.resetDropdowns()
        root.hubState.openHome()
    }

    // Coordinate standardized view-mode transitions (waiting on async WallpaperPicker incubation when visible)
    Connections {
        function onViewModeChanged() {
            const nextMode = root.hubState.viewMode
            if (!root.visible) {
                root._commitViewMode(nextMode)
                return
            }
            if (nextMode === HubState.ViewMode.WallpaperPicker && wallpaperPickerLoader.status !== Loader.Ready)
                return
            root._commitViewMode(nextMode)
        }

        target: root.hubState
    }

    // Main window viewport
    Item {
        anchors.fill: parent
        anchors.leftMargin: Math.round(40 * Theming.paddingMultiplier)
        anchors.rightMargin: Math.round(40 * Theming.paddingMultiplier)
        anchors.topMargin: Math.round(34 * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round(34 * Theming.paddingMultiplier)
        clip: true

        // 1. Home & Search View (shared HubHeader at top)
        HubViewContainer {
            id: homeView

            active: root._presentedViewMode === HubState.ViewMode.Home || root._presentedViewMode === HubState.ViewMode.Search
            navDirection: root._navDirection
            animateTransitions: root.visible

            ColumnLayout {
                anchors.fill: parent
                spacing: Math.round(18 * Theming.spacingMultiplier)

                HubHeader {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    hubState: root.hubState
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // Bento Grid (Home mode)
                    Item {
                        id: bentoGridContainer

                        readonly property bool isHome: root.hubState.viewMode === HubState.ViewMode.Home

                        anchors.fill: parent
                        visible: opacity > 0.001
                        enabled: isHome
                        opacity: isHome ? 1.0 : 0.0

                        transform: Translate {
                            y: bentoGridContainer.isHome ? 0 : Math.round(16 * Theming.paddingMultiplier)

                            Behavior on y {
                                MatusAnim {
                                    type: MatusAnim.Standard
                                }
                            }
                        }

                        Behavior on opacity {
                            MatusAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        HubBentoGrid {
                            id: bentoGrid

                            anchors.fill: parent
                            hubState: root.hubState
                        }
                    }

                    // Search Results (Search mode)
                    Item {
                        id: searchResultsContainer

                        readonly property bool isSearch: root.hubState.viewMode === HubState.ViewMode.Search

                        anchors.fill: parent
                        visible: opacity > 0.001
                        enabled: isSearch
                        opacity: isSearch ? 1.0 : 0.0

                        transform: Translate {
                            y: searchResultsContainer.isSearch ? 0 : Math.round(16 * Theming.paddingMultiplier)

                            Behavior on y {
                                MatusAnim {
                                    type: MatusAnim.Standard
                                }
                            }
                        }

                        Behavior on opacity {
                            MatusAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        Loader {
                            id: searchResultsLoader

                            readonly property bool _wantActive: root.hubState.viewMode === HubState.ViewMode.Search || searchResultsContainer.visible

                            anchors.fill: parent
                            active: false
                            on_WantActiveChanged: if (_wantActive && !active)
                                active = true
                            Component.onCompleted: if (_wantActive)
                                active = true

                            sourceComponent: HubSearchResultsView {
                                hubState: root.hubState
                            }
                        }
                    }
                }

                HubFooter {
                    Layout.fillWidth: true
                    visible: root.hubState.viewMode === HubState.ViewMode.Home
                }
            }
        }

        // 2. Chapter View: Navigation Header + 2-Column Hero & Content
        HubViewContainer {
            id: chapterViewContainer

            active: root._presentedViewMode === HubState.ViewMode.Chapter
            navDirection: root._navDirection
            animateTransitions: root.visible

            HubChapterView {
                id: chapterView

                anchors.fill: parent
                hubState: root.hubState
            }
        }

        // 3. Dedicated Wallpaper Picker View
        HubViewContainer {
            id: wallpaperPickerViewContainer

            active: root._presentedViewMode === HubState.ViewMode.WallpaperPicker
            navDirection: root._navDirection
            animateTransitions: root.visible

            Loader {
                id: wallpaperPickerLoader

                anchors.fill: parent
                asynchronous: root.visible
                active: root.hubState.viewMode === HubState.ViewMode.WallpaperPicker || wallpaperPickerViewContainer.active || wallpaperPickerViewContainer.visible
                onStatusChanged: {
                    if (status === Loader.Ready && root.hubState.viewMode === HubState.ViewMode.WallpaperPicker && root._presentedViewMode !== HubState.ViewMode.WallpaperPicker) {
                        Qt.callLater(() => {
                            if (root.hubState.viewMode === HubState.ViewMode.WallpaperPicker)
                                root._commitViewMode(HubState.ViewMode.WallpaperPicker)
                        })
                    }
                }

                sourceComponent: WallpaperPickerView {
                    hubState: root.hubState
                }
            }
        }
    }

    // Shared viewport container managing M3 shared-axis entry/exit transitions for top-level Hub views
    component HubViewContainer: Item {
        id: viewRoot

        required property bool active
        property int navDirection: 1
        property bool animateTransitions: true
        readonly property real _rightOffset: Math.round(32 * Theming.paddingMultiplier)
        readonly property real _leftOffset: Math.round(24 * Theming.paddingMultiplier)

        function _syncImmediate(): void {
            enterAnim.stop()
            exitAnim.stop()
            opacity = active ? 1.0 : 0.0
            slideTranslate.x = 0
        }

        anchors.fill: parent
        visible: opacity > 0.001 || enterAnim.running || exitAnim.running
        enabled: active
        opacity: 0.0
        Component.onCompleted: _syncImmediate()
        onActiveChanged: {
            if (!animateTransitions) {
                _syncImmediate()
                return
            }
            if (active) {
                exitAnim.stop()
                if (opacity <= 0.001)
                    slideTranslate.x = navDirection >= 0 ? _rightOffset : -_leftOffset
                enterAnim.restart()
            } else {
                enterAnim.stop()
                if (opacity > 0.001) {
                    exitXAnim.to = navDirection >= 0 ? -_leftOffset : _rightOffset
                    exitAnim.restart()
                } else {
                    slideTranslate.x = 0
                }
            }
        }

        transform: Translate {
            id: slideTranslate
        }

        ParallelAnimation {
            id: enterAnim

            MatusAnim {
                target: viewRoot
                property: "opacity"
                to: 1.0
                type: MatusAnim.Emphasized
            }

            MatusAnim {
                target: slideTranslate
                property: "x"
                to: 0
                type: MatusAnim.Emphasized
            }
        }

        ParallelAnimation {
            id: exitAnim

            MatusAnim {
                target: viewRoot
                property: "opacity"
                to: 0.0
                type: MatusAnim.FastEffects
            }

            MatusAnim {
                id: exitXAnim

                target: slideTranslate
                property: "x"
                to: 0
                type: MatusAnim.FastSpatial
            }
        }
    }
}

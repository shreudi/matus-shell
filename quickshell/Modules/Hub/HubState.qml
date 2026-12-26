pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Hub

// Navigation state machine, route tracking, and search query owner
QtObject {
    id: root

    enum ViewMode {
        Home,
        Chapter,
        Search,
        WallpaperPicker
    }

    property int viewMode: HubState.ViewMode.Home
    property string currentChapterSlug: "style"
    property string currentSubPageSlug: "" // "" is Overview
    property string searchQuery: ""
    // Optional parameter extracted from parameterized routes (e.g. "widgets/category/<name>")
    property string routeParam: ""

    property list<string> subPageStack
    property bool pageTransitioning: false

    property int _previousViewMode: HubState.ViewMode.Home

    signal subPageOpened(slug: string)
    signal subPageClosed
    signal subPagesReset
    signal homeRequested

    function openHome(): void {
        viewMode = HubState.ViewMode.Home
        searchQuery = ""
        currentSubPageSlug = ""
        routeParam = ""
        resetSubPages()
        homeRequested()
    }

    function openWallpaperPicker(): void {
        if (viewMode !== HubState.ViewMode.WallpaperPicker)
            _previousViewMode = viewMode
        viewMode = HubState.ViewMode.WallpaperPicker
        searchQuery = ""
    }

    function closeWallpaperPicker(): void {
        if (_previousViewMode === HubState.ViewMode.Chapter) {
            viewMode = HubState.ViewMode.Chapter
        } else {
            openHome()
        }
    }

    function openRoute(route: string): void {
        const resolved = HubRegistry.resolveRoute(route)
        if (!resolved) {
            MatusLogger.warn("Hub", "HubState: unknown route '" + route + "'")
            return
        }
        if (resolved.isHome) {
            openHome()
            return
        }
        if (resolved.action === "wallpaper-picker") {
            openWallpaperPicker()
            return
        }

        const isChapterChange = currentChapterSlug !== resolved.chapterSlug
        currentChapterSlug = resolved.chapterSlug
        viewMode = HubState.ViewMode.Chapter
        searchQuery = ""
        routeParam = resolved.param

        if (resolved.subPageSlug !== "") {
            currentSubPageSlug = resolved.subPageSlug
            if (isChapterChange) {
                subPageStack.length = 0
                subPageStack.push(resolved.subPageSlug)
            } else {
                if (subPageStack.length === 1 && subPageStack[0] === resolved.subPageSlug)
                    return
                subPageStack.length = 0
                subPageStack.push(resolved.subPageSlug)
                subPageOpened(resolved.subPageSlug)
            }
        } else {
            // Overview: clear subpage stack to show chapter overview
            currentSubPageSlug = ""
            if (subPageStack.length > 0) {
                subPageStack.length = 0
                subPagesReset()
            }
        }
    }

    function openSearch(query): void {
        searchQuery = typeof query === "string" ? query : ""
        viewMode = HubState.ViewMode.Search
    }

    function openUserAccount(): void {
        openRoute("about")
    }

    // Stack Navigation API
    function openSubPage(route: string): void {
        const resolved = HubRegistry.resolveRoute(route)
        const slug = resolved && resolved.subPageSlug !== "" ? resolved.subPageSlug : route
        if (resolved && resolved.param !== "")
            routeParam = resolved.param
        subPageStack.push(slug)
        if (viewMode === HubState.ViewMode.Chapter)
            currentSubPageSlug = slug
        subPageOpened(slug)
    }

    function closeSubPage(): void {
        const ch = HubRegistry.chapterBySlug(currentChapterSlug)
        if (viewMode === HubState.ViewMode.Chapter && ch && ch.hasOverview === false && subPageStack.length <= 1)
            return
        subPageClosed()
        subPageStack.pop()
        if (viewMode === HubState.ViewMode.Chapter) {
            if (subPageStack.length === 0)
                currentSubPageSlug = ""
            else
                currentSubPageSlug = subPageStack[subPageStack.length - 1]
        }
    }

    function resetSubPages(): void {
        subPageStack.length = 0
        currentSubPageSlug = ""
        subPagesReset()
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import "../Core/MatusEqual.js" as MatusEqual
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Core

Item {
    id: root

    property var pinnedApps: MatusConfig.dock.pinnedApps
    property var apps: []
    property int entriesRevision: 0
    // Launch feedback: appId -> wall-clock start, read by isLaunching().
    property var _launching: ({})
    // Cache of TaskbarAppEntry objects keyed by appId to keep delegate identity.
    property var _appCache: ({})
    property var _previousKeys: []

    function isPinned(appId) {
        const pinnedList = root.pinnedApps || []
        return pinnedList.some(id => id.toLowerCase() === appId.toLowerCase())
    }

    function togglePin(appId) {
        let pinnedList = root.pinnedApps || []
        const normalizedAppId = appId.toLowerCase()

        let newPinnedList
        if (isPinned(appId)) {
            newPinnedList = pinnedList.filter(id => id.toLowerCase() !== normalizedAppId)
        } else {
            newPinnedList = pinnedList.concat([appId])
        }

        MatusConfig.dock.pinnedApps = newPinnedList
    }

    function getDesktopEntry(appId) {
        if (!appId)
            return null
        return DesktopEntries.heuristicLookup(appId) || null
    }

    function isLaunching(appId) {
        if (!appId)
            return false
        return root._launching[appId.toLowerCase()] !== undefined
    }

    function markLaunching(appId) {
        if (!appId)
            return
        // Dock icons bounce until the window appears (or the sweep drops it).
        const key = appId.toLowerCase()
        const next = Object.assign({}, root._launching)
        next[key] = Date.now()
        root._launching = next
        root._updateApps()
    }

    function launchApp(appId) {
        const entry = getDesktopEntry(appId)
        if (entry) {
            // Pass $HOME explicitly so entries without Path= don't inherit quickshell's CWD.
            Quickshell.execDetached({
                command: entry.command,
                workingDirectory: entry.workingDirectory || Quickshell.env("HOME")
            })
            MatusLogger.log("Taskbar", "Launched app: " + appId)
        } else {
            Quickshell.execDetached({
                command: [appId],
                workingDirectory: Quickshell.env("HOME")
            })
            MatusLogger.log("Taskbar", "Executed detached fallback: " + appId)
        }

        root.markLaunching(appId)
    }

    function _updateApps() {
        var map = new Map()
        const pinnedList = root.pinnedApps ?? []

        for (const appId of pinnedList) {
            const key = appId.toLowerCase()
            if (!map.has(key)) {
                map.set(key, {
                    appId: appId,
                    pinned: true,
                    toplevels: []
                })
            }
        }

        var unpinnedRunningApps = []
        const toplevels = ToplevelManager.toplevels.values
        for (let i = 0; i < toplevels.length; i++) {
            const toplevel = toplevels[i]
            if (!toplevel || !toplevel.appId)
                continue
            const key = toplevel.appId.toLowerCase()

            if (map.has(key)) {
                map.get(key).toplevels.push(toplevel)
            } else {
                const existing = unpinnedRunningApps.find(app => app.key === key)
                if (!existing) {
                    unpinnedRunningApps.push({
                        key: key,
                        appId: toplevel.appId,
                        toplevels: [toplevel]
                    })
                } else {
                    existing.toplevels.push(toplevel)
                }
            }
        }

        const hasLaunching = Object.keys(root._launching).length > 0
        let appearedKeys = null
        if (hasLaunching) {
            // Collect all keys (including resolved .desktop IDs, startupClass, and
            // reverse-DNS leaf names like "com.example" -> "example")
            appearedKeys = new Set()
            const addAppeared = (entryKey, appId) => {
                appearedKeys.add(entryKey)
                if (entryKey.includes("."))
                    appearedKeys.add(entryKey.split(".").pop())
                const desktop = getDesktopEntry(appId)
                if (desktop?.id)
                    appearedKeys.add(desktop.id.toLowerCase())
                if (desktop?.startupClass)
                    appearedKeys.add(desktop.startupClass.toLowerCase())
            }
            for (const [entryKey, entry] of map) {
                if (entry.toplevels.length > 0)
                    addAppeared(entryKey, entry.appId)
            }
            for (const app of unpinnedRunningApps) {
                addAppeared(app.key, app.appId)
            }

            // Include unpinned apps that are currently launching (no toplevel yet)
            // so they appear in the dock and bounce immediately on launch.
            for (const key in root._launching) {
                if (!appearedKeys.has(key) && !map.has(key) && !unpinnedRunningApps.some(app => app.key === key)) {
                    unpinnedRunningApps.push({
                        key: key,
                        appId: key,
                        toplevels: []
                    })
                }
            }
        }

        if (pinnedList.length > 0 && unpinnedRunningApps.length > 0) {
            map.set("SEPARATOR", {
                appId: "SEPARATOR",
                pinned: false,
                toplevels: []
            })
        }

        for (const app of unpinnedRunningApps) {
            map.set(app.key, {
                appId: app.appId,
                pinned: false,
                toplevels: app.toplevels
            })
        }

        var newKeys = Array.from(map.keys())
        var keysChanged = newKeys.length !== _previousKeys.length || newKeys.some((k, i) => k !== _previousKeys[i])

        for (const oldKey of _previousKeys) {
            if (!map.has(oldKey) && _appCache[oldKey]) {
                _appCache[oldKey].destroy()
                delete _appCache[oldKey]
            }
        }

        for (const [key, value] of map) {
            const cached = _appCache[key]
            if (cached) {
                // In-place property update — reactive delegate bindings pick this
                // up without needing a model reassignment.
                if (!MatusEqual.flatArrayEqual(cached.toplevels, value.toplevels))
                    cached.toplevels = value.toplevels
                if (cached.pinned !== value.pinned)
                    cached.pinned = value.pinned
            } else {
                const entry = appEntryComp.createObject(root, {
                    appId: value.appId,
                    toplevels: value.toplevels,
                    pinned: value.pinned
                })
                _appCache[key] = entry
            }
        }

        // Only rebuild the model when app set/order changed; other updates mutate cached entries in-place.
        if (keysChanged) {
            var values = []
            for (const key of newKeys) {
                values.push(_appCache[key])
            }
            apps = values
        }

        _previousKeys = newKeys

        // Clear launch feedback for apps whose window has appeared.
        if (appearedKeys)
            _pruneLaunching(key => appearedKeys.has(key))
    }

    function _pruneLaunching(shouldDrop) {
        if (Object.keys(root._launching).length === 0)
            return
        let next = null
        for (const key in root._launching) {
            if (shouldDrop(key, root._launching[key])) {
                if (!next)
                    next = Object.assign({}, root._launching)
                delete next[key]
            }
        }
        if (next)
            root._launching = next
    }

    Component.onCompleted: {
        _updateApps()
    }

    Timer {
        id: updateTimer

        interval: 100
        repeat: false
        onTriggered: root._updateApps()
    }

    // Backstop: drop launch markers that never produced a window (failed or
    // single-instance launch) so the dock doesn't bounce forever.
    Timer {
        interval: 2000
        repeat: true
        running: Object.keys(root._launching).length > 0
        onTriggered: {
            const now = Date.now()
            const prevCount = Object.keys(root._launching).length
            root._pruneLaunching((key, startedAt) => now - startedAt > 10000)
            if (Object.keys(root._launching).length !== prevCount)
                root._updateApps()
        }
    }

    Connections {
        function onObjectInsertedPost(obj) {
            updateTimer.restart()
        }
        function onObjectRemovedPost(obj) {
            updateTimer.restart()
        }

        target: ToplevelManager.toplevels
    }

    // Focus changes don't fire objectInserted/Removed — without this the dock's
    // active indicator stays stale when alt-tabbing between already-open windows.
    Connections {
        function onActiveToplevelChanged() {
            updateTimer.restart()
        }

        target: ToplevelManager
    }

    Connections {
        function onPinnedAppsChanged() {
            updateTimer.restart()
        }

        target: MatusConfig.dock
    }

    // Re-evaluate app entries and notify delegates when Quickshell finishes scanning
    // or rescanning desktop entries in the background.
    Connections {
        function onApplicationsChanged() {
            root.entriesRevision++
            updateTimer.restart()
        }

        target: DesktopEntries
    }

    Component {
        id: appEntryComp

        TaskbarAppEntry {}
    }

    component TaskbarAppEntry: QtObject {
        required property string appId
        property var toplevels: []
        property int toplevelCount: toplevels.length
        property bool pinned
    }
}

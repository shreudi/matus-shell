pragma Singleton

import QtQuick
import Quickshell
import qs.Services

// Cross-module registry, toggle signals, and warm overlay lifecycle.
Singleton {
    id: root

    enum AreaTool {
        Screenshot,
        Record,
        ColorPicker,
        CaptureText
    }

    property int activePopups: 0
    property int pendingBarReveals: 0
    property var barContent: null
    property var drawersContent: null
    property var dynamicIsland: null
    property var systemTrayPopup: null
    property var taskbarPreviewPopup: null
    property bool powerMenuActive: false
    property bool overviewActive: false
    property var activeOverlay: null
    // Overlays currently visible or animating closed (rendered by background feeders).
    property var visibleOverlays: []
    property int evictionInterval: 300000

    readonly property bool shellReady: MatusConfig.configLoaded === true && barContent !== null && drawersContent !== null

    property var _prevActiveOverlay: null
    property var _registry: ({})
    property var _lastUsed: ({})
    property int _warmCount: 0

    signal confirmUnpinTaskbarApp(string appId)
    signal pickColor
    signal snipRequested(int mode)
    signal ocrRequested(int mode)
    signal recordRequested(int mode)
    signal recordFullscreenNow
    signal showTextOsd(string icon, string text)
    signal flushOverlays
    signal toggleOverview
    signal openOverview
    signal closeOverview

    function registerOverlay(key, loader, warm, interval) {
        const entries = _registry
        const wasWarm = entries[key] && entries[key].warm
        if (warm && !wasWarm)
            _warmCount++
        else if (!warm && wasWarm)
            _warmCount--
        entries[key] = {
            "loader": loader,
            "warm": warm,
            "interval": interval > 0 ? interval : evictionInterval,
            "pendingMethod": "",
            "pendingArgs": null
        }
        _registry = entries
        touchOverlay(key)
    }

    function unregisterOverlay(key) {
        const entries = _registry
        if (entries[key] && entries[key].warm)
            _warmCount--
        delete entries[key]
        _registry = entries
    }

    function touchOverlay(key) {
        const stamps = _lastUsed
        stamps[key] = Date.now()
        _lastUsed = stamps
    }

    function addVisibleOverlay(overlay: var): void {
        if (!overlay)
            return
        if (visibleOverlays.indexOf(overlay) !== -1)
            return
        const next = visibleOverlays.slice()
        next.push(overlay)
        visibleOverlays = next
    }

    function removeVisibleOverlay(overlay: var): void {
        const idx = visibleOverlays.indexOf(overlay)
        if (idx === -1)
            return
        const next = visibleOverlays.slice()
        next.splice(idx, 1)
        visibleOverlays = next
    }

    function visibleOverlaysWhere(predicate: var): var {
        const all = visibleOverlays
        const out = []
        for (let i = 0; i < all.length; i++) {
            const o = all[i]
            if (o && predicate(o))
                out.push(o)
        }
        return out
    }

    function focusOverlay(overlays: var): var {
        if (!overlays || overlays.length === 0)
            return null
        if (activeOverlay && overlays.indexOf(activeOverlay) !== -1)
            return activeOverlay
        return overlays[overlays.length - 1]
    }

    function collectOverlayDents(overlays: var): var {
        if (!overlays || overlays.length === 0)
            return []
        const out = []
        for (let i = 0; i < overlays.length; i++) {
            const d = overlays[i].dent
            if (d)
                out.push(d)
        }
        return out
    }

    function flushOverlay(key) {
        const entry = _registry[key]
        if (entry && entry.loader) {
            if (entry.loader.active && (!entry.loader.item || !entry.loader.item.isOpen)) {
                entry.loader.active = false
                // Drop queued toggle on mid-load flush so stale args don't replay.
                entry.pendingMethod = ""
                entry.pendingArgs = null
            }
        }
    }

    function flushWarmOverlays() {
        for (const key in _registry)
            if (_registry[key].warm)
                flushOverlay(key)
    }

    function requestOverlay(key, methodName, args) {
        if (key === "controlCenter") {
            if (MatusConfig.bar.widgets.controlCenter.clickAction === "dashboard")
                requestOverlay("dashboard", "toggleWithView", ["controlcenter", null])
            else
                requestOverlay("sidebar", "toggleToPage", [0])
            return
        }
        if (key === "notifications") {
            if (MatusConfig.bar.widgets.notifications.clickAction === "dashboard")
                requestOverlay("dashboard", "toggleWithView", ["notifications", null])
            else
                requestOverlay("sidebar", "toggleToPage", [1])
            return
        }
        if (key === "dashboard" && barContent && barContent.geometry.isDynamicIslandActive) {
            if (dynamicIsland)
                dynamicIsland.toggleWithView((args && args[0]) || "home")
            return
        }
        if (key === "powerMenu" && barContent && barContent.geometry.isDynamicIslandActive && MatusConfig.bar.island.power) {
            if (dynamicIsland) {
                if (dynamicIsland.powerActive)
                    dynamicIsland.closePower()
                else
                    dynamicIsland.openPower()
            }
            return
        }

        const entry = _registry[key]
        if (!entry || !entry.loader)
            return
        touchOverlay(key)
        if (entry.loader.item) {
            const method = methodName || "toggle"
            if (typeof entry.loader.item[method] === "function")
                entry.loader.item[method].apply(entry.loader.item, args || [])
        } else {
            entry.pendingMethod = methodName || "toggle"
            entry.pendingArgs = args || null
            entry.loader.active = true
            notifyLoaded(key)
        }
    }

    function notifyLoaded(key) {
        const entry = _registry[key]
        if (!entry || !entry.loader || !entry.loader.item)
            return
        if (entry.pendingMethod !== "") {
            const method = entry.pendingMethod
            const args = entry.pendingArgs
            entry.pendingMethod = ""
            entry.pendingArgs = null
            if (typeof entry.loader.item[method] === "function")
                entry.loader.item[method].apply(entry.loader.item, args || [])
        }
    }

    function requestToolSwitch(tool) {
        toolSwitchTimer.targetTool = tool
        toolSwitchTimer.restart()
    }

    function evictStaleOverlays() {
        const now = Date.now()
        for (const key in _registry) {
            const entry = _registry[key]
            if (!entry.warm || !entry.loader || !entry.loader.active)
                continue
            const item = entry.loader.item
            if (item && item.isOpen) {
                touchOverlay(key)
                continue
            }
            if (now - (_lastUsed[key] || 0) >= entry.interval) {
                MatusLogger.log("Ovl", "Evicting idle warm overlay: " + key)
                flushOverlay(key)
            }
        }
    }

    onActiveOverlayChanged: {
        if (root.activeOverlay !== null && root._prevActiveOverlay !== root.activeOverlay)
            MatusSoundService.playPanel(true)
        root._prevActiveOverlay = root.activeOverlay
    }

    onFlushOverlays: {
        flushWarmOverlays()
        gc()
    }

    Connections {
        function onSleepRequested() {
            root.flushWarmOverlays()
            gc()
        }

        function onLockRequested() {
            root.flushWarmOverlays()
            gc()
        }

        function onScreenIsOffChanged() {
            if (MatusIdleService.screenIsOff) {
                root.flushWarmOverlays()
                gc()
            }
        }

        target: MatusIdleService
    }

    Connections {
        function onPositionChanged() {
            if (root.activeOverlay)
                root.activeOverlay.close()
            root.flushWarmOverlays()
        }

        target: MatusConfig.bar
    }

    Timer {
        id: evictionTimer

        interval: 60000
        repeat: true
        running: root._warmCount > 0
        onTriggered: root.evictStaleOverlays()
    }

    Timer {
        id: toolSwitchTimer

        property int targetTool: MatusOverlays.AreaTool.Screenshot

        interval: 50
        onTriggered: {
            if (targetTool === MatusOverlays.AreaTool.Record)
                root.recordRequested(0)
            else if (targetTool === MatusOverlays.AreaTool.ColorPicker)
                root.pickColor()
            else if (targetTool === MatusOverlays.AreaTool.CaptureText)
                root.ocrRequested(0)
            else
                root.snipRequested(0)
        }
    }
}

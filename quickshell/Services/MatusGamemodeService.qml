pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell.Hyprland
import Quickshell.Io
import qs.Core
import qs.Services

// Game Mode service coordinating shell states and Hyprland overrides.
Item {
    id: root

    property bool active: false

    property bool _prevDnd: false
    property bool _prevKeepAwake: false
    property bool _prevCava: true
    property bool _prevWallpaper: true
    // True during startup restore so pre-gamemode state isn't overwritten.
    property bool _restoring: false

    function enable(): void {
        if (root.active)
            return
        root.active = true
    }

    function disable(): void {
        if (!root.active)
            return
        root.active = false
    }

    function toggle(): void {
        if (root.active)
            root.disable()
        else
            root.enable()
    }

    function setEnabled(enabled: bool): void {
        if (enabled)
            root.enable()
        else
            root.disable()
    }

    function isLocked(feature: string): bool {
        if (!root.active)
            return false
        switch (feature) {
        case "dnd":
            return MatusConfig.services.gamemode.dnd
        case "keepawake":
            return MatusConfig.services.gamemode.keepAwake
        case "cava":
            return MatusConfig.services.gamemode.cavaDisable
        case "wallpaper":
            return MatusConfig.services.gamemode.wallpaperDisable
        case "nightlight":
            return MatusConfig.services.gamemode.nightLightDisable
        case "fullscreen":
            return MatusConfig.services.gamemode.disableShellOnFullscreen
        default:
            return false
        }
    }

    function checkIpcLock(feature: string, label: string): string {
        if (!isLocked(feature))
            return ""
        var msg = label + " change blocked: locked by Game Mode"
        MatusLogger.warn("Ipc", msg)
        return msg
    }

    function checkOsdLock(feature: string): bool {
        if (!isLocked(feature))
            return false
        MatusOverlays.showTextOsd("sports_esports", "Locked by Game Mode")
        return true
    }

    // Sidecar sync keeps Game Mode restart-safe.
    function persistState(): void {
        adapter.active = root.active
        if (root.active) {
            adapter.prevDnd = root._prevDnd
            adapter.prevKeepAwake = root._prevKeepAwake
            adapter.prevCava = root._prevCava
            adapter.prevWallpaper = root._prevWallpaper
        }
    }

    function applyHyprlandOverrides(): void {
        var parts = []

        if (MatusConfig.services.gamemode.hyprAnimations)
            parts.push("animations = { enabled = false }")

        var dec = []
        if (MatusConfig.services.gamemode.hyprBlur)
            dec.push("blur = { enabled = false }")
        if (MatusConfig.services.gamemode.hyprShadows)
            dec.push("shadow = { enabled = false }")
        if (MatusConfig.services.gamemode.hyprOpaque)
            dec.push("active_opacity = 1, inactive_opacity = 1, fullscreen_opacity = 1")
        if (MatusConfig.services.gamemode.hyprGapsRounding)
            dec.push("rounding = 0")
        if (dec.length > 0)
            parts.push("decoration = { " + dec.join(", ") + " }")

        var gen = []
        if (MatusConfig.services.gamemode.hyprTearing)
            gen.push("allow_tearing = true")
        if (MatusConfig.services.gamemode.hyprGapsRounding)
            gen.push("gaps_in = 0, gaps_out = 0")
        if (gen.length > 0)
            parts.push("general = { " + gen.join(", ") + " }")

        // Hardware Cursor is independent
        // Direct Scanout needs Hardware Cursor and Disable Shell on Fullscreen.
        if (MatusConfig.services.gamemode.hyprHwCursor)
            parts.push("cursor = { no_hardware_cursors = false }")
        if (MatusConfig.gamemodeEffectiveDirectScanout)
            parts.push("render = { direct_scanout = true }")

        if (parts.length > 0) {
            var luaScript = "hl.config({ " + parts.join(", ") + " })"
            MatusDaemonService.send("hypr_eval", {
                "script": luaScript
            })
        }
    }

    function restoreHyprlandOverrides(): void {
        MatusDaemonService.send("hypr_reload", {})
    }

    onActiveChanged: {
        if (root.active) {
            if (!root._restoring) {
                root._prevDnd = MatusConfig.appearance.dndEnabled
                root._prevKeepAwake = MatusState.idleInhibited
                root._prevCava = MatusCavaService.enabled
                root._prevWallpaper = MatusWallpaperService.enabled
            }

            if (MatusConfig.services.gamemode.dnd)
                MatusNotificationService.setDnd(true)
            if (MatusConfig.services.gamemode.keepAwake)
                MatusState.idleInhibited = true
            if (MatusConfig.services.gamemode.disableShellOnFullscreen)
                MatusState.disableShellOnFullscreen = true
            if (MatusConfig.services.gamemode.cavaDisable)
                MatusCavaService.enabled = false
            if (MatusConfig.services.gamemode.wallpaperDisable)
                MatusWallpaperService.enabled = false

            root.applyHyprlandOverrides()
            if (!root._restoring)
                MatusOverlays.showTextOsd("sports_esports", "Game Mode ON")
            MatusLogger.log("Game", "Game Mode enabled (shell + Hyprland overrides applied)")
        } else {
            if (MatusConfig.services.gamemode.dnd)
                MatusNotificationService.setDnd(root._prevDnd)
            if (MatusConfig.services.gamemode.keepAwake)
                MatusState.idleInhibited = root._prevKeepAwake
            MatusState.disableShellOnFullscreen = false
            if (MatusConfig.services.gamemode.cavaDisable)
                MatusCavaService.enabled = root._prevCava
            if (MatusConfig.services.gamemode.wallpaperDisable)
                MatusWallpaperService.enabled = root._prevWallpaper

            root.restoreHyprlandOverrides()
            MatusOverlays.showTextOsd("sports_esports", "Game Mode OFF")
            MatusLogger.log("Game", "Game Mode disabled (shell + Hyprland states restored)")
        }
        root.persistState()
    }

    // Re-apply eval'd overrides after hyprctl reload wipes them.
    Connections {
        function onRawEvent(event) {
            if (event.name === "configreloaded" && root.active)
                root.applyHyprlandOverrides()
        }

        target: Hyprland
    }

    FileView {
        id: stateFile

        property bool fileLoaded: false

        preload: false
        blockLoading: true
        path: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/matushell/gamemode-state.json"
        onLoaded: {
            fileLoaded = true
            if (adapter.active && !root.active) {
                root._prevDnd = adapter.prevDnd
                root._prevKeepAwake = adapter.prevKeepAwake
                root._prevCava = adapter.prevCava
                root._prevWallpaper = adapter.prevWallpaper
                root._restoring = true
                root.enable()
                root._restoring = false
                MatusLogger.log("Game", "Game Mode restored after shell restart")
            }
        }
        onAdapterUpdated: {
            if (fileLoaded)
                writeAdapter()
        }
        onLoadFailed: function (error) {
            if (error === FileViewError.FileNotFound) {
                fileLoaded = true
                writeAdapter()
            }
        }

        JsonAdapter {
            id: adapter

            property bool active: false
            property bool prevDnd: false
            property bool prevKeepAwake: false
            property bool prevCava: true
            property bool prevWallpaper: true
        }
    }
}

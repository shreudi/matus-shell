pragma ComponentBehavior: Bound

import Quickshell.Io
import qs.Core
import qs.Services

IpcHandler {
    id: root

    function disable(): string {
        const err = MatusGamemodeService.checkIpcLock("wallpaper", "Wallpaper")
        if (err !== "")
            return err
        MatusWallpaperService.enabled = false
        MatusLogger.log("Ipc", "Wallpaper disabled via IPC")
        return "disabled"
    }

    function enable(): string {
        const err = MatusGamemodeService.checkIpcLock("wallpaper", "Wallpaper")
        if (err !== "")
            return err
        MatusWallpaperService.enabled = true
        MatusLogger.log("Ipc", "Wallpaper enabled via IPC")
        return "enabled"
    }

    function toggle(): string {
        const err = MatusGamemodeService.checkIpcLock("wallpaper", "Wallpaper")
        if (err !== "")
            return err
        MatusWallpaperService.enabled = !MatusWallpaperService.enabled
        MatusLogger.log("Ipc", "Wallpaper toggled to " + MatusWallpaperService.enabled + " via IPC")
        return status()
    }

    function setEnabled(enabled: bool): string {
        const err = MatusGamemodeService.checkIpcLock("wallpaper", "Wallpaper")
        if (err !== "")
            return err
        MatusWallpaperService.enabled = enabled
        MatusLogger.log("Ipc", "Wallpaper set to " + enabled + " via IPC")
        return status()
    }

    function current(): string {
        return MatusWallpaperService.resolvedPath()
    }

    function apply(path: string): string {
        const err = MatusGamemodeService.checkIpcLock("wallpaper", "Wallpaper")
        if (err !== "")
            return err
        MatusWallpaperService.applyWallpaper(path)
        MatusLogger.log("Ipc", "Applied wallpaper via IPC: " + path)
        return MatusWallpaperService.resolvedPath()
    }

    function set(path: string): string {
        return apply(path)
    }

    function random(): string {
        const err = MatusGamemodeService.checkIpcLock("wallpaper", "Wallpaper")
        if (err !== "")
            return err
        const applied = MatusWallpaperService.applyRandomWallpaper()
        if (applied === "")
            return "no wallpapers found"
        MatusLogger.log("Ipc", "Applied random wallpaper via IPC: " + applied)
        return applied
    }

    function preview(path: string): string {
        const err = MatusGamemodeService.checkIpcLock("wallpaper", "Wallpaper")
        if (err !== "")
            return err
        MatusWallpaperService.startPreview(path)
        MatusLogger.log("Ipc", "Started wallpaper preview via IPC: " + path)
        return "previewing"
    }

    function stopPreview(): string {
        MatusWallpaperService.stopPreview()
        MatusLogger.log("Ipc", "Stopped wallpaper preview via IPC")
        return "preview_stopped"
    }

    function pause(): string {
        const err = MatusGamemodeService.checkIpcLock("wallpaper", "Wallpaper")
        if (err !== "")
            return err
        MatusWallpaperService.setPaused(true)
        MatusLogger.log("Ipc", "Wallpaper playback paused via IPC")
        return "paused"
    }

    function resume(): string {
        const err = MatusGamemodeService.checkIpcLock("wallpaper", "Wallpaper")
        if (err !== "")
            return err
        MatusWallpaperService.setPaused(false)
        const state = MatusWallpaperService.walldPlaybackPaused ? "paused" : "playing"
        MatusLogger.log("Ipc", "Wallpaper playback resumed via IPC (effective state: " + state + ")")
        return state
    }

    function togglePause(): string {
        const err = MatusGamemodeService.checkIpcLock("wallpaper", "Wallpaper")
        if (err !== "")
            return err
        MatusWallpaperService.togglePause()
        const state = MatusWallpaperService.walldPlaybackPaused ? "paused" : "playing"
        MatusLogger.log("Ipc", "Wallpaper playback pause toggled to " + state + " via IPC")
        return state
    }

    function status(): string {
        return MatusWallpaperService.enabled ? "enabled" : "disabled"
    }

    target: "wallpaper"
}

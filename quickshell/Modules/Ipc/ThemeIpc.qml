pragma ComponentBehavior: Bound

import Quickshell.Io
import qs.Core
import qs.Services

IpcHandler {
    id: root

    function getMode(): string {
        return Theming.currentTheme
    }

    function setMode(mode: string): string {
        const clean = mode.toLowerCase().trim()
        if (clean !== "dark" && clean !== "light" && clean !== "smart")
            return "error: invalid mode '" + mode + "'. Expected 'dark', 'light', or 'smart'"
        const blocked = Theming.setThemeMode(clean)
        if (blocked.length > 0)
            return "error: " + blocked
        MatusLogger.log("Ipc", "Theme mode set to " + clean + " via IPC")
        return Theming.currentTheme
    }

    function toggle(): string {
        const blocked = Theming.toggleTheme()
        if (blocked.length > 0)
            return "error: " + blocked
        MatusLogger.log("Ipc", "Theme toggled to " + Theming.currentTheme + " via IPC")
        return Theming.currentTheme
    }

    function getColorSource(): string {
        return MatusConfig.theme.source
    }

    function setColorSource(source: string): string {
        let clean = source.toLowerCase().trim()
        if (clean === "dynamic")
            clean = "wallpaper"
        if (clean !== "wallpaper" && clean !== "custom")
            return "error: invalid color source '" + source + "'. Expected 'wallpaper' (or 'dynamic') or 'custom'"
        if (clean === "wallpaper") {
            if (!MatusMatugenService.selectDynamicSource())
                return "error: dynamic colours require wallpaper manager to be enabled"
            MatusLogger.log("Ipc", "Color source set to wallpaper via IPC")
            return "wallpaper"
        }
        if (!MatusMatugenService.selectCustomScheme(MatusConfig.theme.customScheme))
            return "error: current custom palette is incompatible with OLED mode"
        MatusLogger.log("Ipc", "Color source set to custom via IPC")
        return "custom"
    }

    function getCustomScheme(): string {
        return MatusConfig.theme.customScheme
    }

    function setCustomScheme(id: string): string {
        const entry = MatusMatugenService.customSchemeById(id.trim())
        if (!entry)
            return "error: unknown custom scheme '" + id + "'"
        if (!MatusMatugenService.selectCustomScheme(entry.id))
            return "error: custom scheme '" + entry.id + "' is not available in OLED mode"
        MatusLogger.log("Ipc", "Custom scheme set to " + entry.id + " via IPC")
        return entry.id
    }

    function getCustomSchemes(): string {
        return MatusMatugenService.customSchemes.map(function (s) {
            return s.id
        }).join("\n")
    }

    function getSchemeType(): string {
        return MatusConfig.theme.matugenType
    }

    function setSchemeType(type: string): string {
        if (Theming.isCustomSource)
            return "error: scheme type is only available in dynamic (wallpaper) colour mode"

        let clean = type.toLowerCase().trim()
        if (!clean.startsWith("scheme-"))
            clean = "scheme-" + clean

        const validTypes = MatusMatugenService.schemeTypes
        if (validTypes.indexOf(clean) < 0)
            return "error: invalid scheme type '" + type + "'. Valid types: " + validTypes.join(", ")

        MatusConfig.theme.matugenType = clean
        MatusLogger.log("Ipc", "Scheme type set to " + clean + " via IPC")
        Theming.recolorRequested()
        return clean
    }

    function getSchemeTypes(): string {
        return MatusMatugenService.schemeTypes.join("\n")
    }

    function recolor(): string {
        Theming.recolorRequested()
        MatusLogger.log("Ipc", "Recolor requested via IPC")
        return "recoloring"
    }

    function status(): string {
        return "source=" + MatusConfig.theme.source + " mode=" + Theming.currentTheme + " effectiveMode=" + Theming.effectiveMode + " scheme=" + MatusConfig.theme.matugenType + " custom=" + MatusConfig.theme.customScheme
    }

    target: "theme"
}

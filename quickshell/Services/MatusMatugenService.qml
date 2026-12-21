pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services

// Color generation facade delegating recolors, previews, and palette caches to the Go daemon.
Item {
    id: root

    readonly property var schemeTypes: ["scheme-tonal-spot", "scheme-content", "scheme-expressive", "scheme-fidelity", "scheme-fruit-salad", "scheme-monochrome", "scheme-neutral", "scheme-rainbow", "scheme-vibrant", "scheme-smart"]
    property var schemePreviews: ({})
    property var sourceColors: []
    property var customSchemes: []
    property bool customSchemesSettled: false
    readonly property bool isCustomMode: Theming.isCustomSource
    readonly property int sourceIndex: root.indexFor(root.wallpaperKey)
    property bool indexesSettled: false
    property bool sourceColorsSettled: false
    property bool schemeCacheSettled: false

    readonly property string wallpaperKey: MatusWallpaperService.hashPath(MatusWallpaperService.resolvedPath())
    readonly property string schemeCacheKey: root.wallpaperKey + "-" + root.sourceIndex
    readonly property string trioKey: MatusConfig.theme.matugenType
    readonly property string palettePath: MatusWallpaperService.cacheDir + "/colors.json"
    readonly property string previewKey: {
        if (root.isCustomMode || !MatusConfig.wallpaper.enabled)
            return ""
        var resolved = MatusWallpaperService.resolvedPath()
        var wp = MatusWallpaperService.previewPath
        var clean = wp.length > 0 ? MatusWallpaperService.cleanPath(wp) : ""
        if (clean.length === 0 || clean === resolved) {
            if (root.previewSourceIndex < 0 || root.previewSourceIndex === root.sourceIndex)
                return ""
            return resolved + "|" + Theming.effectiveMode + "|" + MatusConfig.theme.matugenType + "|" + root.previewSourceIndex
        }
        return clean + "|" + Theming.effectiveMode + "|" + MatusConfig.theme.matugenType + "|" + root.indexFor(MatusWallpaperService.hashPath(clean))
    }

    // Live source-colour dry-run override for the APPLIED wallpaper.
    property int previewSourceIndex: -1

    // Key whose palette is currently live on Theming.
    property string previewDoneKey: ""

    // Set by applyWallpaper (holdPreview): keeps the preview palette on the shell.
    property bool previewHold: false

    // True once matugen has run (startup or apply).
    property bool startupRecolorDone: false

    property var indexes: ({})

    // Queued when recolor is requested before persisted source indexes arrive or daemon connects.
    property bool _recolorQueued: false
    property var sourceTrios: ({}) // index string -> {"c": {dark, light}, "s": {dark, light}}
    property string sourceTriosType: ""

    function indexFor(key) {
        var idx = root.indexes[key]
        return typeof idx === "number" ? Math.max(0, Math.min(idx, 4)) : 0
    }

    // Requests daemon to ensure scheme previews for the current wallpaper and source index.
    function ensureSchemePreviews() {
        if (root.isCustomMode || !MatusConfig.wallpaper.enabled)
            return
        MatusDaemonService.send("ensure_scheme_previews", {
            "path": MatusWallpaperService.resolvedPath(),
            "sourceIndex": root.sourceIndex
        })
    }

    // Requests daemon to ensure source colors and trios for the current wallpaper.
    function ensureSourceColors() {
        if (root.isCustomMode || !MatusConfig.wallpaper.enabled)
            return
        MatusDaemonService.send("ensure_source_colors", {
            "path": MatusWallpaperService.resolvedPath(),
            "type": MatusConfig.theme.matugenType
        })
    }

    // Requests daemon to re-scan built-in + user drop-in custom colour palettes.
    function refreshCustomSchemes() {
        MatusDaemonService.send("get_custom_schemes")
    }

    function customSchemeById(id: string): var {
        const clean = id.trim()
        if (clean.length === 0)
            return null
        const list = root.customSchemes
        const lower = clean.toLowerCase()
        let caseInsensitiveMatch = null
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === clean)
                return list[i]
            if (!caseInsensitiveMatch && list[i].id.toLowerCase() === lower)
                caseInsensitiveMatch = list[i]
        }
        return caseInsensitiveMatch
    }

    function customSwatchFor(id: string): var {
        const entry = root.customSchemeById(id)
        if (entry && entry.swatch) {
            const m = Theming.currentTheme
            const preferred = entry.swatch[m]
            if (preferred && preferred.length === 3)
                return preferred
            const fallback = m === "dark" ? entry.swatch.light : entry.swatch.dark
            if (fallback && fallback.length === 3)
                return fallback
        }
        return [Theming.primary, Theming.primaryContainer, Theming.surfaceContainer]
    }

    function _syncCustomMetadata() {
        const entry = root.customSchemeById(MatusConfig.theme.customScheme)
        if (entry) {
            Theming.customSupportsDark = entry.hasDark === true
            Theming.customSupportsLight = entry.hasLight === true
            Theming.customSchemeLabel = entry.name || entry.id
        } else {
            Theming.customSupportsDark = true
            Theming.customSupportsLight = true
            Theming.customSchemeLabel = MatusConfig.theme.customScheme || ""
        }
    }

    function selectCustomScheme(id: string): bool {
        const entry = root.customSchemeById(id)
        if (entry && Theming.oledMode && !entry.hasDark) {
            const reason = "Light-only palettes are not available in OLED mode"
            MatusLogger.warn("Mat", reason)
            Theming.themeChangeBlocked(reason)
            return false
        }
        const resolvedId = entry ? entry.id : id
        MatusConfig.theme.source = "custom"
        MatusConfig.theme.customScheme = resolvedId
        Theming.clearModeOverride()
        root._syncCustomMetadata()
        MatusLogger.log("Mat", "Custom colour palette: " + resolvedId)
        Theming.recolorRequested()
        return true
    }

    function selectDynamicSource(): bool {
        if (!MatusConfig.wallpaper.enabled) {
            MatusLogger.warn("Mat", "Dynamic colours require wallpaper manager to be enabled")
            return false
        }
        MatusConfig.theme.source = "wallpaper"
        Theming.clearModeOverride()
        root._syncCustomMetadata()
        MatusLogger.log("Mat", "Colour source: dynamic (wallpaper)")
        Theming.recolorRequested()
        return true
    }

    function schemeSwatchFor(schemeType) {
        var entry = root.schemePreviews[schemeType]
        if (!entry || !entry.p || !entry.c || !entry.s)
            return []
        var m = Theming.currentTheme
        var swatch = [entry.p[m], entry.c[m], entry.s[m]]
        return swatch[0] && swatch[1] && swatch[2] ? swatch : []
    }

    function sourceSwatchFor(index) {
        var src = root.sourceColors[index]
        if (!src)
            return []
        var trio = root.sourceTrios[String(index)]
        if (!trio || !trio.c || !trio.s)
            return [src]
        var m = Theming.currentTheme
        return trio.c[m] && trio.s[m] ? [src, trio.c[m], trio.s[m]] : [src]
    }

    // Persists the override and recolors through the daemon.
    function setSourceIndex(index) {
        if (index === root.sourceIndex)
            return
        var next = Object.assign({}, root.indexes)
        if (index <= 0)
            delete next[root.wallpaperKey]
        else
            next[root.wallpaperKey] = index
        root.indexes = next
        MatusDaemonService.send("set_source_index", {
            "wallpaperKey": root.wallpaperKey,
            "index": index
        })
        MatusLogger.log("Src", "Source color index " + index + " (key " + root.wallpaperKey + ")")
        Theming.recolorRequested()
    }

    // Triggers full recolor via Go daemon; returns false when the send was dropped.
    function recolor() {
        if (root.isCustomMode) {
            const schemeId = MatusConfig.theme.customScheme || "tokyo-night"
            MatusLogger.log("Mat", "Recoloring custom palette " + schemeId + " (mode " + Theming.effectiveMode + ")")
            var okCustom = MatusDaemonService.send("recolor", {
                "source": "custom",
                "customScheme": schemeId,
                "path": MatusConfig.wallpaper.enabled ? MatusWallpaperService.resolvedPath() : "",
                "mode": Theming.effectiveMode,
                "oled": Theming.oledMatugenScope
            })
            if (!okCustom)
                root._recolorQueued = true
            return okCustom
        }
        if (!MatusConfig.wallpaper.enabled)
            return false
        // The persisted index map arrives async after boot/reload — reading
        // sourceIndex before it lands would recolor with index 0.
        if (!root.indexesSettled) {
            root._recolorQueued = true
            return true
        }
        var p = MatusWallpaperService.resolvedPath()
        MatusLogger.log("Mat", "Recoloring mode " + Theming.effectiveMode + ": " + p)
        var ok = MatusDaemonService.send("recolor", {
            "source": "wallpaper",
            "path": p,
            "mode": Theming.effectiveMode,
            "type": MatusConfig.theme.matugenType,
            "sourceIndex": root.sourceIndex,
            "oled": Theming.oledMatugenScope
        })
        // Keep the request alive across a daemon reconnect instead of dropping it
        if (!ok)
            root._recolorQueued = true
        return ok
    }

    // Boot recolor waits for config, the daemon, and persisted catalog/indexes
    // so custom palettes reconcile OLED/mode locks and dynamic palettes apply
    // the user's source-color override before the first recolor runs.
    function maybeStartupRecolor() {
        if (root.startupRecolorDone || !MatusConfig.configLoaded || !MatusDaemonService.isConnected)
            return
        if (root.isCustomMode && !root.customSchemesSettled)
            return
        if (!root.isCustomMode && !root.indexesSettled)
            return
        if (root.recolor())
            root.startupRecolorDone = true
    }

    // Keeps Theming's preview palette in sync with previewKey.
    function updatePreviewRun() {
        if (root.previewKey === "") {
            if (root.previewHold)
                return
            root.previewDoneKey = ""
            Theming.setPreviewPalette(null)
            MatusDaemonService.send("clear_preview_recolor")
            return
        }
        if (root.previewKey === root.previewDoneKey)
            return
        var resolved = MatusWallpaperService.resolvedPath()
        var wp = MatusWallpaperService.cleanPath(MatusWallpaperService.previewPath)
        var onApplied = wp.length === 0 || wp === resolved
        var path = onApplied ? resolved : wp
        var idx = onApplied ? root.previewSourceIndex : root.indexFor(MatusWallpaperService.hashPath(wp))

        MatusDaemonService.send("preview_recolor", {
            "path": path,
            "mode": Theming.effectiveMode,
            "type": MatusConfig.theme.matugenType,
            "sourceIndex": idx,
            "oled": Theming.oledMatugenScope
        })
    }

    // Apply-time palette continuity.
    function holdPreview() {
        if (Theming.previewPalette === null)
            return
        root.previewHold = true
        previewHoldTimer.restart()
    }

    function releasePreviewHold() {
        if (!root.previewHold)
            return
        root.previewHold = false
        previewHoldTimer.stop()
        root.updatePreviewRun()
    }

    onPreviewKeyChanged: root.updatePreviewRun()

    onWallpaperKeyChanged: {
        root.previewSourceIndex = -1
        root.sourceColors = []
        root.sourceTrios = ({})
        root.sourceTriosType = ""
        root.sourceColorsSettled = false
        root.schemePreviews = ({})
        root.schemeCacheSettled = false
        root.ensureSourceColors()
        root.ensureSchemePreviews()
    }

    onSchemeCacheKeyChanged: {
        root.schemePreviews = ({})
        root.schemeCacheSettled = false
        root.ensureSchemePreviews()
    }

    onTrioKeyChanged: {
        root.sourceTrios = ({})
        root.sourceTriosType = ""
        root.ensureSourceColors()
    }

    Component.onCompleted: {
        root._syncCustomMetadata()
        root.maybeStartupRecolor()
        if (MatusDaemonService.isConnected) {
            MatusDaemonService.send("get_source_indexes")
            root.refreshCustomSchemes()
            root.ensureSchemePreviews()
            root.ensureSourceColors()
        }
    }

    Connections {
        function onMessageReceived(type, data) {
            if (!data)
                return
            if (type === "preview_palette") {
                // The daemon outlives shell reloads — an in-flight preview from
                // the previous session must not become this session's palette.
                if (root.previewKey === "")
                    return
                Theming.setPreviewPalette(data)
                root.previewDoneKey = root.previewKey
                return
            }

            if (type === "scheme_previews") {
                if (data.wallpaper === MatusWallpaperService.resolvedPath()) {
                    root.schemePreviews = data.schemes || ({})
                    root.schemeCacheSettled = true
                }
                return
            }

            if (type === "source_colors") {
                if (data.wallpaper === MatusWallpaperService.resolvedPath()) {
                    root.sourceColors = data.colors || []
                    root.sourceTrios = data.trios || ({})
                    root.sourceTriosType = data.type || ""
                    root.sourceColorsSettled = true
                }
                return
            }

            if (type === "source_indexes") {
                root.indexes = data.indexes || ({})
                root.indexesSettled = true
                var queued = root._recolorQueued
                root._recolorQueued = false
                root.maybeStartupRecolor()
                // Unconditional: an applyWallpaper in the boot window sets
                // startupRecolorDone, so this must not key off it
                if (queued)
                    root.recolor()
                return
            }

            if (type === "custom_schemes") {
                root.customSchemes = data.schemes || []
                root.customSchemesSettled = true
                root._syncCustomMetadata()
                root.maybeStartupRecolor()
                return
            }

            if (type === "recolor_done") {
                if (data.source !== "custom") {
                    root.ensureSchemePreviews()
                    root.ensureSourceColors()
                }
                return
            }
        }

        target: MatusDaemonService
    }

    Connections {
        function onIsConnectedChanged() {
            if (MatusDaemonService.isConnected) {
                MatusDaemonService.send("get_source_indexes")
                root.refreshCustomSchemes()
                root.maybeStartupRecolor()
                root.ensureSchemePreviews()
                root.ensureSourceColors()
            }
        }

        target: MatusDaemonService
    }

    Connections {
        function onCustomSchemeChanged() {
            root._syncCustomMetadata()
        }

        function onSourceChanged() {
            root._syncCustomMetadata()
        }

        target: MatusConfig.theme
    }

    Connections {
        function onPreviewPathChanged() {
            root.previewSourceIndex = -1
        }

        target: MatusWallpaperService
    }

    Connections {
        function onConfigLoadedChanged() {
            root.maybeStartupRecolor()
        }

        target: MatusConfig
    }

    Connections {
        function onRecolorRequested() {
            if (root.recolor() && MatusConfig.configLoaded && MatusDaemonService.isConnected)
                root.startupRecolorDone = true
        }

        function onAppliedPaletteChanged() {
            root.releasePreviewHold()
        }

        target: Theming
    }

    Timer {
        id: previewHoldTimer

        interval: 5000
        onTriggered: root.releasePreviewHold()
    }
}

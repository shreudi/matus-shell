pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Qt.labs.folderlistmodel
import qs.Core
import qs.Services

Item {
    id: root

    property bool enabled: true

    // Live carousel preview
    property string previewPath: ""
    property int previewDirection: 0
    readonly property string currentPath: MatusConfig.wallpaper.path

    // Derived from persisted MatusConfig.wallpaper.activeDirectory (0 if unset/missing).
    readonly property int selectedDirectoryIndex: {
        var dirs = root.directories
        if (dirs.length === 0)
            return 0
        var active = cleanPath(MatusConfig.wallpaper.activeDirectory)
        if (!active)
            return 0
        for (var i = 0; i < dirs.length; i++) {
            if (cleanPath(dirs[i]) === active)
                return i
        }
        return 0
    }
    // Normalized user-added directories (file:// stripped for internal use).
    readonly property var directories: {
        var dirs = MatusConfig.wallpaper.directories
        if (!dirs || dirs.length === 0)
            return []
        return dirs.map(function (d) {
            return d.indexOf("file://") === 0 ? d.substring(7) : d
        })
    }

    // [{text, value}] for MatusSplitButton
    readonly property var directoryModel: {
        var dirs = root.directories
        if (dirs.length === 0)
            return []
        return dirs.map(function (d) {
            var parts = d.replace(/\/+$/, "").split("/")
            var label = parts.length >= 2 ? parts[parts.length - 2] + "/" + parts[parts.length - 1] : parts[parts.length - 1]
            return {
                "text": label,
                "value": d
            }
        })
    }

    // Selected user entry, else ~/Pictures/Wallpapers.
    readonly property string effectiveDirectory: {
        var dirs = root.directories
        if (dirs.length > 0) {
            var idx = Math.max(0, Math.min(root.selectedDirectoryIndex, dirs.length - 1))
            var d = dirs[idx]
            return d.indexOf("file://") === 0 ? d : "file://" + d
        }
        var pics = StandardPaths.standardLocations(StandardPaths.PicturesLocation)
        return (pics && pics.length > 0 ? pics[0] : "") + "/Wallpapers"
    }

    readonly property string cacheDir: cacheBase + "/matushell"
    readonly property string posterDir: cacheDir + "/wallposters"
    readonly property string skwdCacheDir: cacheBase + "/skwd-wall-v2"
    readonly property int thumbDecodeSize: 640

    // True for video/GIF sources walld renders them
    readonly property var animatedExtensions: ["mp4", "m4v", "mkv", "webm", "mov", "avi", "gif"]

    // True when eco gating should pause walld playback: power-saver profile or
    // a discharging laptop battery (when pauseOnBattery is enabled)
    readonly property bool ecoPauseActive: {
        if (MatusPowerProfileService.available && MatusPowerProfileService.activeProfile === "power-saver")
            return true
        if (MatusConfig.wallpaper.pauseOnBattery)
            return MatusBatteryService.isPresent && MatusBatteryService.status === "Discharging"
        return false
    }

    // Manual pause state (internal / CLI driven, not persisted to config)
    property bool paused: false

    // True when live wallpaper should pause because windows appear on the workspace
    readonly property bool windowPauseActive: MatusConfig.wallpaper.pauseOnWindow && MatusHyprlandState.hasVisibleWindows

    property bool walldAvailable: false
    property bool walldConnected: false
    property string walldAppliedPath: ""
    property bool walldRenderReady: false
    property bool walldApplyPending: false
    property string walldApplyPath: ""
    // Renderer failed after walld accepted the apply
    property bool walldDegraded: false

    readonly property bool walldPlaybackPaused: !enabled || !MatusConfig.wallpaper.enabled || root.paused || MatusLockService.locked || MatusIdleService.screenIsOff || ecoPauseActive || windowPauseActive || previewPath.length > 0

    // True while walld was fully unloaded at our request (parallax / disabled)
    property bool walldUnloaded: false

    property var skwdTransitionCatalog: []

    readonly property var skwdDefaultTransitionCatalog: [
        {
            "key": "random",
            "label": "Random",
            "description": "A different transition every time.",
            "shaders": [
                {
                    "id": "random",
                    "label": "Random"
                }
            ]
        },
        {
            "key": "fade",
            "label": "Fade",
            "description": "Dissolves and blends, no geometry.",
            "shaders": [
                {
                    "id": "fade",
                    "label": "Fade"
                },
                {
                    "id": "crossfade",
                    "label": "Crossfade"
                },
                {
                    "id": "colour-distance",
                    "label": "Colour Distance"
                },
                {
                    "id": "fadecolor",
                    "label": "Fadecolor"
                },
                {
                    "id": "perlin",
                    "label": "Perlin"
                },
                {
                    "id": "pixelfade-wave",
                    "label": "Pixelfade Wave"
                },
                {
                    "id": "soft-warp-fade",
                    "label": "Soft Warp Fade"
                }
            ]
        },
        {
            "key": "wipe",
            "label": "Wipe",
            "description": "A shape or edge sweeps across the screen.",
            "shaders": [
                {
                    "id": "circle-crop",
                    "label": "Circle Crop"
                },
                {
                    "id": "crosshatch",
                    "label": "Crosshatch"
                },
                {
                    "id": "directional",
                    "label": "Directional"
                },
                {
                    "id": "directional-scaled",
                    "label": "Directional Scaled"
                },
                {
                    "id": "directional-wipe",
                    "label": "Directional Wipe"
                },
                {
                    "id": "iris",
                    "label": "Iris"
                },
                {
                    "id": "polka-dots-curtain",
                    "label": "Polka Dots Curtain"
                },
                {
                    "id": "puzzle-right",
                    "label": "Puzzle Right"
                },
                {
                    "id": "randomsquares",
                    "label": "Randomsquares"
                }
            ]
        },
        {
            "key": "warp",
            "label": "Warp",
            "description": "The image bends, stretches or ripples.",
            "shaders": [
                {
                    "id": "crosswarp",
                    "label": "Crosswarp"
                },
                {
                    "id": "heat-melt",
                    "label": "Heat Melt"
                },
                {
                    "id": "morph",
                    "label": "Morph"
                },
                {
                    "id": "zoom-blur-pull",
                    "label": "Zoom Blur Pull"
                }
            ]
        },
        {
            "key": "break",
            "label": "Break up",
            "description": "The image shatters, pixelates or smears.",
            "shaders": [
                {
                    "id": "chromatic-bloom",
                    "label": "Chromatic Bloom"
                },
                {
                    "id": "glitch",
                    "label": "Glitch"
                },
                {
                    "id": "glitch-displace",
                    "label": "Glitch Displace"
                },
                {
                    "id": "ink-splash",
                    "label": "Ink Splash"
                },
                {
                    "id": "inkwell-drop",
                    "label": "Inkwell Drop"
                },
                {
                    "id": "mosaic-tumble",
                    "label": "Mosaic Tumble"
                },
                {
                    "id": "parametric-glitch",
                    "label": "Parametric Glitch"
                },
                {
                    "id": "pixelate",
                    "label": "Pixelate"
                },
                {
                    "id": "plasma-flow",
                    "label": "Plasma Flow"
                },
                {
                    "id": "smoke",
                    "label": "Smoke"
                },
                {
                    "id": "voronoi-shatter",
                    "label": "Voronoi Shatter"
                }
            ]
        },
        {
            "key": "sand",
            "label": "Sand",
            "description": "Every pixel becomes a grain and flies into a shape.",
            "shaders": [
                {
                    "id": "sand-bloom",
                    "label": "Sand Bloom"
                },
                {
                    "id": "sand-donut",
                    "label": "Sand Donut"
                },
                {
                    "id": "sand-galaxy",
                    "label": "Sand Galaxy"
                },
                {
                    "id": "sand-globe",
                    "label": "Sand Globe"
                },
                {
                    "id": "sand-helix",
                    "label": "Sand Helix"
                },
                {
                    "id": "sand-maelstrom",
                    "label": "Sand Maelstrom"
                },
                {
                    "id": "sand-mobius",
                    "label": "Sand Mobius"
                },
                {
                    "id": "sand-murmuration",
                    "label": "Sand Murmuration"
                },
                {
                    "id": "sand-tornado",
                    "label": "Sand Tornado"
                }
            ]
        },
        {
            "key": "studio",
            "label": "Studio",
            "description": "Cut, folded and staged transitions.",
            "shaders": [
                {
                    "id": "cloudburst",
                    "label": "Cloudburst"
                },
                {
                    "id": "crop-relay",
                    "label": "Crop Relay"
                },
                {
                    "id": "paper-heart",
                    "label": "Paper Heart"
                },
                {
                    "id": "photo-cutout",
                    "label": "Photo Cutout"
                },
                {
                    "id": "rain-window",
                    "label": "Rain Window"
                },
                {
                    "id": "slat-turn",
                    "label": "Slat Turn"
                },
                {
                    "id": "sunlit-arcade",
                    "label": "Sunlit Arcade"
                }
            ]
        }
    ]

    readonly property var effectiveSkwdTransitions: skwdTransitionCatalog && skwdTransitionCatalog.length > 0 ? skwdTransitionCatalog : skwdDefaultTransitionCatalog

    // The 9 colourable skwd transitions and their slot metadata (mirrors paper-control/src/transitions/colours.rs).
    readonly property var skwdColourableTransitions: ({
            "photo-cutout": {
                "defaultSource": "original",
                "slots": [
                    {
                        "key": "backdrop",
                        "label": "Backdrop",
                        "defaultHex": "#f1ebdc",
                        "role": "surface"
                    },
                    {
                        "key": "panel",
                        "label": "Panel",
                        "defaultHex": "#b9c8ff",
                        "role": "primary"
                    },
                    {
                        "key": "second-panel",
                        "label": "Second panel",
                        "defaultHex": "#ff542e",
                        "role": "tertiary"
                    }
                ]
            },
            "slat-turn": {
                "defaultSource": "original",
                "slots": [
                    {
                        "key": "backdrop",
                        "label": "Backdrop",
                        "defaultHex": "#e9e5dd",
                        "role": "surface"
                    }
                ]
            },
            "sunlit-arcade": {
                "defaultSource": "palette",
                "slots": [
                    {
                        "key": "backdrop",
                        "label": "Backdrop",
                        "defaultHex": "#0c1015",
                        "role": "surface"
                    },
                    {
                        "key": "floor",
                        "label": "Floor",
                        "defaultHex": "#1f252c",
                        "role": "surfaceVariant"
                    },
                    {
                        "key": "columns",
                        "label": "Columns",
                        "defaultHex": "#b5bfcb",
                        "role": "primaryContainer"
                    }
                ]
            },
            "paper-heart": {
                "defaultSource": "original",
                "slots": [
                    {
                        "key": "backdrop",
                        "label": "Backdrop",
                        "defaultHex": "#1b1824",
                        "role": "surface"
                    },
                    {
                        "key": "heart",
                        "label": "Heart",
                        "defaultHex": "#e94b42",
                        "role": "primary"
                    }
                ]
            },
            "circle-crop": {
                "defaultSource": "original",
                "slots": [
                    {
                        "key": "backdrop",
                        "label": "Backdrop",
                        "defaultHex": "#000000",
                        "role": "primaryContainer"
                    }
                ]
            },
            "fadecolor": {
                "defaultSource": "original",
                "slots": [
                    {
                        "key": "colour",
                        "label": "Fade colour",
                        "defaultHex": "#000000",
                        "role": "primaryContainer"
                    }
                ]
            },
            "ink-splash": {
                "defaultSource": "original",
                "slots": [
                    {
                        "key": "ink",
                        "label": "Ink",
                        "defaultHex": "#08030f",
                        "role": "primaryContainer"
                    }
                ]
            },
            "directional-scaled": {
                "defaultSource": "original",
                "slots": [
                    {
                        "key": "backdrop",
                        "label": "Backdrop",
                        "defaultHex": "#000000",
                        "role": "primaryContainer"
                    }
                ]
            },
            "puzzle-right": {
                "defaultSource": "original",
                "slots": [
                    {
                        "key": "backdrop",
                        "label": "Backdrop",
                        "defaultHex": "#000000",
                        "role": "primaryContainer"
                    }
                ]
            }
        })

    property var weItems: []
    property var weItemMap: ({})
    property bool weAvailable: false
    property bool weLoaded: false
    property string weWorkshopDir: ""
    property string weError: ""

    property bool steamAvailable: false
    // when Steam is closed or the account does not own Wallpaper Engine
    property bool steamConnected: false
    // helper message for the Steam-unreachable state
    readonly property string steamOfflineMessage: "Steam is not running, or the account does not own Wallpaper Engine"
    // Workshop id -> subscribed flag (from the helper inventory probe)
    property var weSubscribed: ({})
    // Last search reply state
    property var weSearchResults: []
    property int weSearchPage: 1
    property bool weSearching: false
    property string weSearchError: ""
    // Workshop id -> { status, progress (0-1), message } for live downloads
    property var weDownloads: ({})

    // Aggregate strip counters (whole-percent throttled by the download handler)
    readonly property int weDownloadActiveCount: {
        var n = 0
        for (var k in weDownloads) {
            var s = weDownloads[k] && weDownloads[k].status
            if (s === "downloading" || s === "unsubscribing")
                n++
        }
        return n
    }
    readonly property int weDownloadErrorCount: {
        var n = 0
        for (var k in weDownloads) {
            if (weDownloads[k] && weDownloads[k].status === "error")
                n++
        }
        return n
    }

    // Walld owns the desktop while this hold, WallpaperContent unmaps its
    // surface and walld's renderer presents beneath.
    readonly property bool walldRendering: walldConnected && !walldDegraded && !walldUnloaded && delegated(currentPath) && previewPath.length === 0 && (walldRenderReady || walldApplyPending)

    // Deferred walld apply while waiting for matugen to produce the incoming
    // wallpaper's palette (only for colourable transitions in "palette" mode).
    property string _pendingWalldApplyPath: ""
    property bool _pendingWalldApplyTransition: false

    // Whether the current apply may use the configured transition
    property bool applyUsesTransition: true

    // Poster cache (~/.cache/matushell/wallposters): keyed by djb2 hash
    readonly property string cacheBase: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation).toString().replace(/^file:\/\//, "")

    // Resolved still image of the applied wallpaper
    property string stillImageUrl: ""

    // Waits for MatusConfig's debounced write to flush before daemon re-reads battery scene policy.
    property bool _pendingBatteryRefresh: false
    // wall.list thumbnail index: cleanPath -> thumbPath (authoritative for extra folders)
    property var _skwdThumbMap: ({})
    // Deduplicates in-flight ensure_thumb requests across cards
    property var _pendingThumbs: ({})

    signal thumbReady(string path)
    signal thumbIndexUpdated

    function _syncLibraryFolders(dirs) {
        if (!MatusDaemonService.isConnected)
            return
        MatusDaemonService.send("skwd_sync_folders", {
            "folders": dirs
        })
    }

    function requestThumbIndex() {
        if (!MatusDaemonService.isConnected)
            return
        MatusDaemonService.send("skwd_thumb_index", {})
    }

    // Dedupes by normalised path.
    function addDirectory(path) {
        var clean = cleanPath(path)
        if (!clean)
            return
        var dirs = MatusConfig.wallpaper.directories.slice()
        for (var i = 0; i < dirs.length; i++) {
            if (cleanPath(dirs[i]) === clean)
                return
        }
        dirs.push(clean)
        MatusConfig.wallpaper.directories = dirs
        MatusConfig.wallpaper.activeDirectory = clean
        root._syncLibraryFolders(dirs)
        MatusLogger.log("Wp", "Added wallpaper dir: " + clean)
    }

    // Clamps activeDirectory to the nearest remaining entry, or clears it when empty.
    function removeDirectory(index) {
        var dirs = MatusConfig.wallpaper.directories.slice()
        if (index < 0 || index >= dirs.length)
            return
        var currentIndex = root.selectedDirectoryIndex
        dirs.splice(index, 1)
        MatusConfig.wallpaper.directories = dirs
        if (dirs.length === 0) {
            MatusConfig.wallpaper.activeDirectory = ""
        } else {
            var nextIndex = Math.max(0, Math.min(currentIndex, dirs.length - 1))
            MatusConfig.wallpaper.activeDirectory = cleanPath(dirs[nextIndex])
        }
        root._syncLibraryFolders(dirs)
        MatusLogger.log("Wp", "Removed wallpaper dir at index " + index)
    }

    function selectDirectory(index) {
        var dirs = root.directories
        if (dirs.length === 0) {
            MatusConfig.wallpaper.activeDirectory = ""
            return
        }
        var nextIndex = Math.max(0, Math.min(index, dirs.length - 1))
        MatusConfig.wallpaper.activeDirectory = cleanPath(dirs[nextIndex])
    }

    // Persists path, refreshes the current-wallpaper symlink, and regenerates
    // the color scheme
    function applyWallpaper(path, useTransition) {
        var clean = cleanPath(path)
        if (!clean || clean.length === 0) {
            MatusLogger.warn("Wp", "applyWallpaper called with empty path")
            return
        }
        applyUsesTransition = useTransition === true
        const dynamicTheme = !Theming.isCustomSource
        if (dynamicTheme) {
            // Hold the live preview palette first the hold releases when the new
            // palette lands, without it the shell would flash back to the old
            // applied colors for the whole recolor
            MatusMatugenService.holdPreview()
        }
        MatusConfig.wallpaper.path = "file://" + clean
        if (dynamicTheme) {
            MatusMatugenService.startupRecolorDone = true
            // an apply counts as the startup recolor
            Theming.clearModeOverride()
            // clear session override so persisted preference applies
            MatusLogger.log("Wp", "Running matugen on \"" + clean + "\"")
            MatusMatugenService.recolor()
        }

        previewDirection = 0
        previewPath = ""
        if (delegated(clean)) {
            if (dynamicTheme && useTransition === true && _shouldWaitForPalette()) {
                _pendingWalldApplyPath = clean
                _pendingWalldApplyTransition = true
                _pendingApplyTimer.restart()
            } else {
                _cancelPendingWalldApply()
                applyToWalld(clean, useTransition === true)
            }
        }
    }

    // Picks a random supported wallpaper (local folder + Wallpaper Engine
    // items) and applies it. Returns the applied path, or "" when nothing is
    // available.
    function applyRandomWallpaper() {
        var localCount = _randomSourceModel.status === FolderListModel.Ready ? _randomSourceModel.count : 0
        // WE renders via walld; excluded in parallax mode like the pickers.
        var weCount = (!MatusConfig.wallpaper.parallaxEnabled && weAvailable) ? weItems.length : 0
        var total = localCount + weCount
        if (total === 0)
            return ""
        var r = Math.floor(Math.random() * total)
        var path = r < localCount ? _randomSourceModel.get(r, "fileUrl") : (weItems[r - localCount] || {}).path
        if (!path)
            return ""
        applyWallpaper(path, true)
        return cleanPath(path)
    }

    // Shows a wallpaper on the background for preview
    function startPreview(path, direction) {
        var clean = cleanPath(path)
        if (!clean || clean.length === 0)
            return
        previewDirection = direction !== undefined ? direction : 0
        if (clean === cleanPath(previewPath))
            return
        previewPath = clean
        MatusLogger.log("Wp", "Previewing wallpaper: " + clean)
    }

    // Reverts the background to the applied wallpaper (Escape / launcher close).
    function stopPreview() {
        if (previewPath.length === 0)
            return
        previewPath = ""
        previewDirection = 0
        MatusLogger.log("Wp", "Stopped wallpaper preview")
        if (delegated(currentPath) && !walldApplyPending && (!walldRenderReady || cleanPath(walldAppliedPath) !== cleanPath(currentPath)))
            applyToWalld(currentPath, false)
    }

    // Case-insensitive, protocol-agnostic.
    function isCurrentWallpaper(path) {
        var a = cleanPath(root.currentPath)
        var b = cleanPath(path)
        if (!a || !b)
            return false
        if (a.toLowerCase() === b.toLowerCase())
            return true
        if (isWallpaperEngine(a) && isWallpaperEngine(b)) {
            var idA = extractWeId(a)
            var idB = extractWeId(b)
            return idA.length > 0 && idA === idB
        }
        return false
    }

    function isWallpaperEngine(path) {
        var s = cleanPath(path)
        if (!s || s.length === 0)
            return false
        var id = extractWeId(s)
        if (id.length > 0)
            return true
        if (s.indexOf("/431960/") !== -1)
            return true
        if (s.endsWith("project.json"))
            return true
        return Boolean(root.weItemMap[s])
    }

    function extractWeId(path) {
        var s = cleanPath(path)
        if (!s || s.length === 0)
            return ""
        if (s.indexOf("we:") === 0) {
            var candId = s.substring(3)
            return /^\d+$/.test(candId) ? candId : ""
        }
        var m = s.match(/\/431960\/(\d+)/)
        if (m)
            return m[1]
        if (s.endsWith("/project.json"))
            s = s.substring(0, s.length - 13)
        var lastSlash = s.lastIndexOf("/")
        var cand = lastSlash >= 0 ? s.substring(lastSlash + 1) : s
        return /^\d+$/.test(cand) ? cand : ""
    }

    function weItemFor(path) {
        var s = cleanPath(path)
        if (!s)
            return null
        if (root.weItemMap[s])
            return root.weItemMap[s]
        var id = extractWeId(s)
        if (id && root.weItemMap[id])
            return root.weItemMap[id]
        return null
    }

    function wePreviewPathFor(path) {
        var clean = cleanPath(path)
        var item = weItemFor(clean)
        if (item) {
            if (item.thumb && item.thumb.length > 0)
                return item.thumb
            if (item.preview && item.preview.length > 0)
                return item.preview
        }
        var id = extractWeId(clean)
        if (id && id.length > 0) {
            var cachedThumb = cacheBase + "/skwd-wall-v2/we-thumbs/" + id + ".webp"
            return cachedThumb
        }
        return clean
    }

    function refreshStatus() {
        if (!MatusDaemonService.isConnected)
            return
        MatusDaemonService.send("skwd_status", {})
    }

    function skwdFamilyFor(shader) {
        var s = shader || MatusConfig.wallpaper.skwdTransition || "random"
        var cat = root.effectiveSkwdTransitions
        for (var i = 0; i < cat.length; i++) {
            var fam = cat[i]
            if (!fam || !fam.shaders)
                continue
            if (fam.key === s)
                return fam.key
            for (var j = 0; j < fam.shaders.length; j++) {
                if (fam.shaders[j].id === s)
                    return fam.key
            }
        }
        if (s.indexOf("sand-") === 0)
            return "sand"
        return cat.length > 0 ? (cat[0].key || "random") : "random"
    }

    function skwdFamilyItem(familyKey) {
        var cat = root.effectiveSkwdTransitions
        for (var i = 0; i < cat.length; i++) {
            if (cat[i] && cat[i].key === familyKey)
                return cat[i]
        }
        return null
    }

    function skwdShadersInFamily(familyKey) {
        var fam = skwdFamilyItem(familyKey)
        if (!fam || !fam.shaders || fam.shaders.length === 0)
            return []
        return fam.shaders.map(function (item) {
            return {
                "text": item.label || item.id,
                "value": item.id,
                "desc": item.desc || (item.duration_ms ? (item.duration_ms + " ms preset timing") : "")
            }
        })
    }

    function skwdFamilyDefault(familyKey) {
        if (familyKey === "random")
            return "random"
        var fam = skwdFamilyItem(familyKey)
        if (fam && fam.shaders && fam.shaders.length > 0)
            return fam.shaders[0].id
        return "random"
    }

    function setSkwdFamily(familyKey) {
        var current = MatusConfig.wallpaper.skwdTransition || "random"
        if (familyKey === "random") {
            MatusConfig.wallpaper.skwdTransition = "random"
            return
        }
        if (skwdFamilyFor(current) === familyKey)
            return
        var def = skwdFamilyDefault(familyKey)
        MatusConfig.wallpaper.skwdTransition = def
    }

    function _colorToHex(c) {
        if (!c)
            return "#000000"
        var s = Qt.color(c).toString()
        if (s.length === 9 && s.charAt(0) === "#")
            return "#" + s.substring(3)
        return s
    }

    function skwdTransitionColorSpec(shaderId) {
        return skwdColourableTransitions[shaderId] || null
    }

    function skwdTransitionColorSource(shaderId) {
        var spec = skwdColourableTransitions[shaderId]
        if (!spec)
            return "original"
        var all = MatusConfig.wallpaper.skwdTransitionColors
        var entry = all && all[shaderId]
        if (entry && (entry.source === "original" || entry.source === "palette"))
            return entry.source
        return spec.defaultSource
    }

    function skwdTransitionSlotPaletteColor(role) {
        if (role === "tertiary")
            return Theming.primary
        if (role === "primary" || role === "primaryContainer")
            return Theming.primaryContainer
        // "surface" and "surfaceVariant" both map to surfaceVariant
        return Theming.surfaceVariant
    }

    function setSkwdTransitionColorSource(shaderId, source) {
        if (!skwdColourableTransitions[shaderId])
            return
        var next = Object.assign({}, MatusConfig.wallpaper.skwdTransitionColors || {})
        next[shaderId] = {
            "source": source === "palette" ? "palette" : "original"
        }
        MatusConfig.wallpaper.skwdTransitionColors = next
        syncSkwdTransitionColors()
    }

    function buildSkwdPalette() {
        // Ordered surfaceVariant -> primaryContainer -> primary:
        // backdrop (surface) -> surfaceVariant,
        // sunlit-arcade floor (surfaceVariant) -> surfaceContainer (distinct from backdrop),
        // panel/heart/columns (primary/primaryContainer) -> primaryContainer,
        // second-panel (tertiary) -> primary.
        return {
            "primary": _colorToHex(Theming.primaryContainer),
            "primaryText": _colorToHex(Theming.primaryContainerOn),
            "primaryContainer": _colorToHex(Theming.primaryContainer),
            "tertiary": _colorToHex(Theming.primary),
            "surface": _colorToHex(Theming.surfaceVariant),
            "surfaceText": _colorToHex(Theming.surfaceVariantOn),
            "surfaceVariant": _colorToHex(Theming.surfaceContainer),
            "surfaceContainer": _colorToHex(Theming.surfaceContainer),
            "background": _colorToHex(Theming.background),
            "outline": _colorToHex(Theming.outline)
        }
    }

    function syncSkwdTransitionColors() {
        if (!MatusDaemonService.isConnected)
            return
        MatusDaemonService.send("skwd_sync_transition_colors", {
            "colors": MatusConfig.wallpaper.skwdTransitionColors || ({}),
            "palette": buildSkwdPalette()
        })
    }

    function refreshWallpaperEngine(customDir) {
        if (!MatusDaemonService.isConnected)
            return
        refreshStatus()
        var dir = customDir !== undefined ? customDir : (MatusConfig.wallpaper.weWorkshopDir || "")
        MatusDaemonService.send("skwd_we_list", dir.length > 0 ? {
            "dir": dir
        } : {})
    }

    // Queries the skwd-steam helper for the account's subscribed ids.
    function refreshWorkshopInventory() {
        if (!MatusDaemonService.isConnected)
            return
        refreshStatus()
        MatusDaemonService.send("skwd_we_inventory", {})
    }

    // Searches the Steam Workshop. queryType follows the helper contract:
    // 3 trending (default), 0 top rated, 1 newest, 9 most subscribed, 21 updated.
    function searchWorkshop(query, queryType, page, tags) {
        if (!MatusDaemonService.isConnected)
            return
        refreshStatus()
        root.weSearching = true
        root.weSearchPage = page > 0 ? page : 1
        var payload = {
            "query": query || "",
            "query_type": queryType !== undefined ? queryType : 3,
            "page": root.weSearchPage
        }
        if (tags && tags.length > 0)
            payload["tags"] = tags
        MatusDaemonService.send("skwd_we_search", payload)
    }

    // Subscribes to and downloads one workshop item (async; progress lands
    // in weDownloads via skwd_we_download broadcasts).
    function subscribeWorkshop(id) {
        if (!id)
            return
        if (weDownloads[id] && (weDownloads[id].status === "downloading" || weDownloads[id].status === "unsubscribing")) {
            MatusLogger.warn("Wp", "Workshop item " + id + " is already busy (" + weDownloads[id].status + ")")
            return
        }
        MatusLogger.log("Wp", "Subscribing to workshop item: " + id)
        var downloads = Object.assign({}, weDownloads)
        downloads[id] = {
            "status": "downloading",
            "progress": 0,
            "message": "Queued..."
        }
        weDownloads = downloads
        MatusDaemonService.send("skwd_we_subscribe", {
            "id": String(id)
        })
    }

    // Unsubscribes one workshop item.
    function unsubscribeWorkshop(id) {
        if (!id)
            return
        MatusLogger.log("Wp", "Unsubscribing from workshop item: " + id)
        var downloads = Object.assign({}, weDownloads)
        downloads[id] = {
            "status": "unsubscribing",
            "progress": 1,
            "message": "Unsubscribing..."
        }
        weDownloads = downloads
        MatusDaemonService.send("skwd_we_unsubscribe", {
            "id": String(id)
        })
    }

    // Human-readable byte size for workshop cards.
    function formatFileSize(bytes) {
        var n = Number(bytes)
        if (!isFinite(n) || n <= 0)
            return ""
        if (n < 1024)
            return n + " B"
        var kb = n / 1024
        if (kb < 1024)
            return Math.round(kb) + " KB"
        var mb = kb / 1024
        if (mb < 1024)
            return mb.toFixed(1) + " MB"
        return (mb / 1024).toFixed(1) + " GB"
    }

    // Compact subscription counts: 812345 -> "812.3k".
    function formatSubCount(count) {
        var n = Number(count)
        if (!isFinite(n) || n <= 0)
            return ""
        if (n < 1000)
            return String(n)
        if (n < 1000000)
            return (n / 1000).toFixed(1) + "k"
        return (n / 1000000).toFixed(1) + "M"
    }

    // Strips redundant parenthetical error details from skwd-steam helper errors
    function cleanSteamError(err) {
        if (!err)
            return ""
        if (typeof err === "string" && err.indexOf(steamOfflineMessage) === 0)
            return steamOfflineMessage
        return err
    }

    function isAnimated(path) {
        var s = asString(path)
        if (isWallpaperEngine(s))
            return true
        var dot = s.lastIndexOf(".")
        if (dot < 0)
            return false
        return animatedExtensions.indexOf(s.substring(dot + 1).toLowerCase()) !== -1
    }

    // Delegated wallpaper: skwd renders EVERYTHING (stills, GIFs, videos)
    function delegated(path) {
        return enabled && MatusConfig.wallpaper.enabled && !MatusConfig.wallpaper.parallaxEnabled
    }

    // Pauses/resumes walld playback via the shell's gating (lock, screen-off,
    // eco, window appearance, manual pause, previewing)
    function syncWalldPause() {
        if (!walldConnected)
            return
        MatusDaemonService.send("skwd_set_paused", {
            "paused": walldPlaybackPaused,
            "output": "*"
        })
    }

    // Syncs walld battery scene-policy env; refresh=true forces a restart after config flush.
    function syncWalldBattery(refresh) {
        if (!walldConnected)
            return
        MatusDaemonService.send("skwd_battery", {
            "on_battery": MatusBatteryService.isPresent && MatusBatteryService.status === "Discharging",
            "paused": walldPlaybackPaused,
            "refresh": Boolean(refresh)
        })
    }

    // Battery refresh deferred until MatusConfig's debounced write lands on
    // disk (configSaved), so the daemon reads the new scene policy, not the old
    function syncWalldBatteryAfterConfigWrite() {
        root._pendingBatteryRefresh = true
    }

    function togglePause() {
        root.paused = !root.paused
    }

    function setPaused(pausedState) {
        root.paused = Boolean(pausedState)
    }

    function _shouldWaitForPalette() {
        var shader = MatusConfig.wallpaper.skwdTransition || ""
        if (!skwdColourableTransitions[shader])
            return false
        return skwdTransitionColorSource(shader) === "palette"
    }

    function _cancelPendingWalldApply() {
        _pendingApplyTimer.stop()
        _pendingApplySettleTimer.stop()
        _pendingWalldApplyPath = ""
        _pendingWalldApplyTransition = false
    }

    function _flushPendingWalldApply() {
        if (_pendingWalldApplyPath.length === 0)
            return
        var path = _pendingWalldApplyPath
        var useTransition = _pendingWalldApplyTransition
        _cancelPendingWalldApply()
        if (cleanPath(currentPath) === path && delegated(path))
            applyToWalld(path, useTransition)
    }

    function applyToWalld(path, useTransition) {
        var clean = cleanPath(path)
        if (!clean || clean !== cleanPath(currentPath) || !delegated(clean))
            return
        _cancelPendingWalldApply()
        walldUnloaded = false
        walldApplyPending = true
        walldApplyPath = clean
        walldRenderReady = false
        var params = {
            "path": clean,
            "output": "*",
            "mute": true,
            // only hub wallpaper picker use transitions
            "no_transition": useTransition !== true,
            "notify": false
        }
        if (isWallpaperEngine(clean)) {
            var weId = extractWeId(clean)
            if (weId.length > 0)
                params.we_id = weId
        }
        // transition:true FORCES the transition regardless of walld's own config
        if (useTransition === true) {
            params.transition = true
            params.transition_shader = MatusConfig.wallpaper.skwdTransition
            // Ensure colors.json reflects the active palette before wall.apply runs
            params.palette = buildSkwdPalette()
        }
        MatusDaemonService.send("skwd_apply", params)
    }

    // Fully unloads walld
    function shutdownWalld() {
        walldUnloaded = true
        walldApplyPending = false
        walldApplyPath = ""
        walldRenderReady = false
        if (!walldConnected && !walldAvailable)
            return
        MatusLogger.log("Wp", "Unloading walld (VRAM reclaim)")
        MatusDaemonService.send("skwd_shutdown", {})
    }

    // Undoes shutdownWalld, the daemon respawns walld
    function resumeWalld() {
        if (!walldUnloaded)
            return
        walldUnloaded = false
        MatusLogger.log("Wp", "Resuming walld")
        MatusDaemonService.send("skwd_resume", {})
    }

    // Walld is wanted whenever delegation holds
    function syncWalldUnload() {
        if (delegated(currentPath)) {
            resumeWalld()
            if (!walldRenderReady && !walldApplyPending)
                applyToWalld(currentPath, false)
        } else if (walldConnected || !walldUnloaded) {
            shutdownWalld()
        }
    }

    // Path of the still image representing a wallpaper
    function posterPathFor(path) {
        var clean = cleanPath(path)
        if (isWallpaperEngine(clean))
            return wePreviewPathFor(clean)
        if (!isAnimated(clean))
            return clean
        return posterDir + "/" + posterKey(clean) + "_poster.jpg"
    }

    function posterUrlFor(path) {
        return "file://" + posterPathFor(path)
    }

    function wallpaperUrlForScreen(screen) {
        if (root.enabled && MatusConfig.wallpaper.enabled && MatusConfig.wallpaper.livePreview && root.previewPath.length > 0)
            return root.posterUrlFor(root.previewPath)
        return root.stillImageUrl
    }

    // Recomputes stillImageUrl
    function refreshStillImageUrl(force) {
        var p = resolvedPath()
        var url = enabled && MatusConfig.wallpaper.enabled && p.length > 0 ? posterUrlFor(p) : ""
        if (!force && url === stillImageUrl)
            return
        stillImageUrl = ""
        stillImageUrl = url
    }

    function posterKey(path) {
        return hashPath(cleanPath(path))
    }

    function thumbNameFor(rel) {
        var stem = rel
        var dot = rel.lastIndexOf(".")
        if (dot !== -1)
            stem = rel.substring(0, dot)
        return stem.split("/").join("--")
    }

    function libRelFor(clean) {
        var best = ""
        var defaultDir = cleanPath(root.effectiveDirectory)
        var dirs = root.directories.concat(defaultDir ? [defaultDir] : [])
        for (var i = 0; i < dirs.length; i++) {
            var dir = dirs[i]
            if (clean === dir)
                return ""
            if (clean.indexOf(dir + "/") === 0 && dir.length > best.length)
                best = dir
        }
        if (!best)
            return null
        return clean.substring(best.length + 1)
    }

    function skwdThumbPathFor(path) {
        var clean = cleanPath(path)
        var indexed = root._skwdThumbMap[clean]
        if (indexed && indexed.length > 0)
            return indexed
        if (isWallpaperEngine(clean)) {
            var id = extractWeId(clean)
            if (id.length > 0)
                return skwdCacheDir + "/we-thumbs/" + id + ".webp"
            return wePreviewPathFor(clean)
        }
        var rel = libRelFor(clean)
        if (!rel) {
            var wePrev = wePreviewPathFor(clean)
            return wePrev && wePrev !== clean ? wePrev : clean
        }
        var name = thumbNameFor(rel)
        if (!name)
            return clean
        // GIFs scan as images upstream (not video-thumbs), even when animated.
        var ext = clean.substring(clean.lastIndexOf(".") + 1).toLowerCase()
        var videoExts = ["mp4", "m4v", "mkv", "webm", "mov", "avi"]
        if (videoExts.indexOf(ext) !== -1)
            return skwdCacheDir + "/video-thumbs/" + name + ".webp"
        return skwdCacheDir + "/thumbs/" + name + ".webp"
    }

    function thumbUrl(path) {
        var clean = cleanPath(path)
        if (isWallpaperEngine(clean))
            return posterUrlFor(clean)
        return "file://" + skwdThumbPathFor(clean)
    }

    // Fire-and-forget thumbnail generation via daemon (deduplicated per path)
    function ensureThumb(sourcePath) {
        var clean = cleanPath(sourcePath)
        if (!clean || isWallpaperEngine(clean))
            return
        if (root._pendingThumbs[clean])
            return
        if (!MatusDaemonService.isConnected)
            return
        root._pendingThumbs[clean] = true
        MatusDaemonService.send("ensure_thumb", {
            "path": clean
        })
    }

    function ensurePoster(sourcePath, cap) {
        var clean = cleanPath(sourcePath)
        if (!clean || isWallpaperEngine(clean) || !isAnimated(clean))
            return
        if (MatusDaemonService.isConnected)
            MatusDaemonService.send("ensure_poster", {
                "path": clean,
                "cap": cap > 0 ? Math.round(cap) : 1920
            })
    }

    // djb2 hash → unsigned base36. Pure JS, zero process spawns.
    function hashPath(s) {
        var h = 5381
        for (var i = 0; i < s.length; i++)
            h = ((h << 5) + h + s.charCodeAt(i)) | 0
        return (h >>> 0).toString(36)
    }

    function defaultPath() {
        return Qt.resolvedUrl("../assets/wallpaper/matushell.png").toString().replace(/^file:\/\//, "")
    }

    function resolvedPath() {
        var p = cleanPath(currentPath)
        if (p)
            return p
        return defaultPath()
    }

    // Strip file://, URL-decode, and strip trailing slashes — must mirror backend CleanPath
    // (matugen/hash.go) or thumb cache keys diverge between the sides.
    function cleanPath(p) {
        var s = asString(p)
        if (s.indexOf("file://") === 0)
            s = s.substring(7)
        try {
            s = decodeURIComponent(s)
        } catch (e) {}
        while (s.endsWith("/"))
            s = s.slice(0, -1)
        return s
    }

    function asString(p) {
        if (typeof p === "string")
            return p
        return p && p.toString ? p.toString() : ""
    }

    Component.onCompleted: {
        refreshStillImageUrl(false)
        if (MatusDaemonService.isConnected) {
            MatusDaemonService.send("skwd_status", {})
            requestThumbIndex()
            refreshWallpaperEngine()
            refreshWorkshopInventory()
        }
        syncWalldUnload()
    }

    onCurrentPathChanged: {
        refreshStillImageUrl(false)
        syncWalldUnload()
    }

    onEnabledChanged: {
        refreshStillImageUrl(false)
        syncWalldUnload()
    }

    onWalldPlaybackPausedChanged: {
        syncWalldPause()
        syncWalldBattery()
    }

    // When wallpaper is disabled unload walld
    Connections {
        function onEnabledChanged() {
            refreshStillImageUrl(false)
            syncWalldUnload()
        }

        // When parallax is enabled unload walld
        function onParallaxEnabledChanged() {
            syncWalldUnload()
        }

        function onWeWorkshopDirChanged() {
            root.refreshWallpaperEngine()
        }

        target: MatusConfig.wallpaper
    }

    // Power flips swap walld's scene-policy environment (battery clamps),
    // so every battery transition re-syncs the daemon
    Connections {
        function onStatusChanged() {
            root.syncWalldBattery()
        }

        function onIsPresentChanged() {
            root.syncWalldBattery()
        }

        target: MatusBatteryService
    }

    // Flushes a deferred battery refresh once the config write is on disk
    Connections {
        function onConfigSaved() {
            if (!root._pendingBatteryRefresh)
                return
            root._pendingBatteryRefresh = false
            root.syncWalldBattery(true)
        }

        target: MatusConfig
    }

    Timer {
        id: _paletteSyncTimer

        interval: 150
        repeat: false
        onTriggered: root.syncSkwdTransitionColors()
    }

    // Safety cap so a slow/failed matugen pass never stalls a wallpaper apply.
    Timer {
        id: _pendingApplyTimer

        interval: 1500
        repeat: false
        onTriggered: root._flushPendingWalldApply()
    }

    // Fallback settle after recolor_done (must exceed Theming's 100ms
    // colorReloadTimer) in case the incoming wallpaper keeps the same primary hex.
    Timer {
        id: _pendingApplySettleTimer

        interval: 250
        repeat: false
        onTriggered: root._flushPendingWalldApply()
    }

    Connections {
        function onPrimaryChanged() {
            _paletteSyncTimer.restart()
            if (root._pendingWalldApplyPath.length > 0)
                Qt.callLater(root._flushPendingWalldApply)
        }

        function onSurfaceVariantChanged() {
            _paletteSyncTimer.restart()
        }

        function onPrimaryContainerChanged() {
            _paletteSyncTimer.restart()
        }

        target: Theming
    }

    Connections {
        function onIsConnectedChanged() {
            if (MatusDaemonService.isConnected) {
                MatusDaemonService.send("skwd_status", {})
                root.syncSkwdTransitionColors()
                root.requestThumbIndex()
                root.refreshWallpaperEngine()
                root.refreshWorkshopInventory()
                return
            }
            root.walldConnected = false
            root.walldAvailable = false
            root.walldAppliedPath = ""
            root.walldRenderReady = false
            root.walldApplyPending = false
            root.weAvailable = false
            root.weLoaded = false
            root.weError = ""
            root.weItems = []
            root.weItemMap = ({})
            root.steamAvailable = false
            root.steamConnected = false
            root.skwdTransitionCatalog = []
            root.weSearchResults = []
            root.weSearching = false
            root.weSearchError = ""
            root.weDownloads = ({})
            root._skwdThumbMap = ({})
            root._pendingThumbs = ({})
        }

        function onMessageReceived(type, data) {
            if ((type === "skwd_thumb_index" || type === "skwd_thumb_index_reply") && data && data.thumbs) {
                var merged = Object.assign({}, root._skwdThumbMap)
                var changed = false
                for (var k in data.thumbs) {
                    var tp = data.thumbs[k]
                    if (tp) {
                        delete root._pendingThumbs[cleanPath(k)]
                        if (merged[k] !== tp) {
                            merged[k] = tp
                            changed = true
                        }
                    }
                }
                if (changed) {
                    root._skwdThumbMap = merged
                    root.thumbIndexUpdated()
                }
            } else if (type === "thumb_scan_done" && data && data.paths) {
                for (var pi = 0; pi < data.paths.length; pi++) {
                    var doneClean = cleanPath(data.paths[pi])
                    if (doneClean)
                        delete root._pendingThumbs[doneClean]
                }
            } else if (type === "thumb_ready" && data && data.path) {
                var readyClean = cleanPath(data.path)
                delete root._pendingThumbs[readyClean]
                if (data.thumb && root._skwdThumbMap[readyClean] !== data.thumb) {
                    var updated = Object.assign({}, root._skwdThumbMap)
                    updated[readyClean] = data.thumb
                    root._skwdThumbMap = updated
                }
                root.thumbReady(data.path)
                if (readyClean === cleanPath(resolvedPath()))
                    root.refreshStillImageUrl(true)
            } else if (type === "skwd_we_list_reply" && data) {
                if (!data.ok) {
                    root.weError = data.error || "Invalid workshop directory: must contain steamapps/workshop/content/431960"
                    root.weItems = []
                    root.weItemMap = ({})
                    root.weAvailable = false
                    root.weLoaded = true
                    MatusLogger.warn("Wp", "Failed to load Wallpaper Engine items: " + root.weError)
                    return
                }
                root.weError = ""
                root.weItems = data.items || []
                root.weWorkshopDir = data.dir || ""
                var map = {}
                for (var i = 0; i < root.weItems.length; i++) {
                    var itm = root.weItems[i]
                    if (!itm)
                        continue
                    if (itm.id) {
                        map[itm.id] = itm
                        map["we:" + itm.id] = itm
                    }
                    if (itm.path)
                        map[itm.path] = itm
                }
                root.weItemMap = map
                root.weAvailable = Boolean(data.ok && root.weItems && root.weItems.length > 0)
                root.weLoaded = true
                MatusLogger.log("Wp", "Loaded " + root.weItems.length + " Wallpaper Engine items from " + root.weWorkshopDir)
                if (root.isWallpaperEngine(root.currentPath)) {
                    root.refreshStillImageUrl(true)
                    root.thumbReady(root.currentPath)
                }
            } else if (type === "skwd_we_search_reply" && data) {
                root.weSearching = false
                if (!data.ok) {
                    var searchError = root.cleanSteamError(data.error || "Workshop search failed")
                    // Only a Steam-connection failure flips the connectivity state —
                    // transient helper errors leave the last known state untouched
                    if (searchError === root.steamOfflineMessage)
                        root.steamConnected = false
                    root.weSearchError = searchError
                    root.weSearchResults = []
                    MatusLogger.warn("Wp", "Workshop search failed: " + searchError)
                    return
                }
                root.steamConnected = true
                root.weSearchError = ""
                root.weSearchResults = data.items || []
                root.weSearchPage = data.page > 0 ? data.page : root.weSearchPage
                var flags = {}
                for (var s = 0; s < root.weSearchResults.length; s++) {
                    var res = root.weSearchResults[s]
                    if (!res || !res.id)
                        continue
                    if (res.subscribed)
                        flags[res.id] = true
                }
                if (Object.keys(flags).length > 0)
                    root.weSubscribed = Object.assign({}, root.weSubscribed, flags)
            } else if (type === "skwd_we_inventory_reply" && data) {
                if (!data.ok) {
                    root.steamConnected = false
                    MatusLogger.warn("Wp", "Workshop inventory failed: " + (data.error || "unknown error"))
                    return
                }
                root.steamConnected = true
                var subMap = {}
                var subs = data.subscribed || []
                for (var w = 0; w < subs.length; w++) {
                    if (subs[w])
                        subMap[String(subs[w])] = true
                }
                root.weSubscribed = subMap
            } else if (type === "skwd_we_subscribe_reply" && data) {
                if (!data.ok && data.status !== "in_flight") {
                    var failMap = Object.assign({}, root.weDownloads)
                    failMap[data.id] = {
                        "status": "error",
                        "progress": 0,
                        "message": root.cleanSteamError(data.error || "Subscribe failed")
                    }
                    root.weDownloads = failMap
                }
            } else if (type === "skwd_we_unsubscribe_reply" && data) {
                var doneMap = Object.assign({}, root.weDownloads)
                if (data.ok) {
                    delete doneMap[data.id]
                    var subCopy = Object.assign({}, root.weSubscribed)
                    delete subCopy[String(data.id)]
                    root.weSubscribed = subCopy
                    root.refreshWallpaperEngine()
                } else {
                    doneMap[data.id] = {
                        "status": "error",
                        "progress": 0,
                        "message": data.error || "Unsubscribe failed"
                    }
                }
                root.weDownloads = doneMap
            } else if (type === "skwd_we_download" && data && data.id) {
                // Progress events arrive every ~200ms per item; only reassign
                // the map on meaningful changes (status/message/whole percent).
                var prev = root.weDownloads[data.id]
                var pct = Math.round((data.progress || 0) * 100)
                var prevPct = prev ? Math.round((prev.progress || 0) * 100) : -1
                if (prev && prev.status === data.status && prev.message === (data.message || "") && prevPct === pct)
                    return
                var dlMap = Object.assign({}, root.weDownloads)
                if (data.status === "done" || data.status === "unsubscribed" || data.status === "error") {
                    dlMap[data.id] = {
                        "status": data.status,
                        "progress": data.progress || 0,
                        "message": root.cleanSteamError(data.message || "")
                    }
                    root.weDownloads = dlMap
                    if (data.status === "done") {
                        var subAdd = Object.assign({}, root.weSubscribed)
                        subAdd[String(data.id)] = true
                        root.weSubscribed = subAdd
                        root.refreshWallpaperEngine()
                        MatusLogger.log("Wp", "Workshop item " + data.id + " installed")
                    } else if (data.status === "unsubscribed") {
                        delete dlMap[data.id]
                        var subDel = Object.assign({}, root.weSubscribed)
                        delete subDel[String(data.id)]
                        root.weSubscribed = subDel
                        root.refreshWallpaperEngine()
                    } else if (data.status === "error") {
                        MatusLogger.warn("Wp", "Workshop download " + data.id + " failed: " + (data.message || "unknown error"))
                    }
                    return
                }
                dlMap[data.id] = {
                    "status": data.status,
                    "progress": data.progress || 0,
                    "message": data.message || ""
                }
                root.weDownloads = dlMap
            } else if (type === "skwd_status" && data) {
                root.walldAvailable = Boolean(data.available)
                root.walldConnected = Boolean(data.connected)
                if (data.steam_helper !== undefined)
                    root.steamAvailable = Boolean(data.steam_helper)
                if (data.transitions && Array.isArray(data.transitions) && data.transitions.length > 0)
                    root.skwdTransitionCatalog = data.transitions
                if (!root.walldConnected) {
                    root.walldRenderReady = false
                    root.walldApplyPending = false
                }
                var outList = Array.isArray(data.outputs) ? data.outputs : (data.outputs && Array.isArray(data.outputs.outputs) ? data.outputs.outputs : null)
                if (outList && outList.length > 0) {
                    var outPath = outList[0].current || outList[0].path || ""
                    if (outPath.length > 0 && cleanPath(outPath) === cleanPath(root.currentPath)) {
                        root.walldAppliedPath = cleanPath(outPath)
                        // Outputs report walld's active render assignment.
                        root.walldRenderReady = true
                        root.walldDegraded = false
                    } else if (outPath.length > 0) {
                        root.walldRenderReady = false
                    }
                }
                if (root.walldConnected && root.delegated(root.currentPath))
                    root.syncWalldPause()
                root.syncWalldBattery()
                root.syncWalldUnload()
            } else if (type === "recolor_done") {
                if (root._pendingWalldApplyPath.length > 0)
                    _pendingApplySettleTimer.restart()
            } else if (type === "skwd_transitions_reply" && data && data.ok) {
                if (data.transitions && Array.isArray(data.transitions) && data.transitions.length > 0)
                    root.skwdTransitionCatalog = data.transitions
            } else if (type === "skwd_apply_reply" && data) {
                root.walldApplyPending = false
                if (cleanPath(root.currentPath) !== root.walldApplyPath) {
                    root.walldApplyPath = ""
                    return
                }
                root.walldApplyPath = ""
                if (data.ok) {
                    root.walldAppliedPath = cleanPath(root.currentPath)
                    // Preview handoff: walld now presents the new wall beneath
                    // the held preview
                    if (root.previewPath.length > 0)
                        root.previewPath = ""
                    // Walld may auto-play a freshly applied wall
                    if (root.walldPlaybackPaused)
                        root.syncWalldPause()
                } else {
                    MatusLogger.warn("Wp", "Walld apply failed: " + (data.error || "unknown error"))
                    if (root.previewPath.length > 0)
                        root.previewPath = ""
                }
            } else if (type === "skwd_wall_applied" && data) {
                var appliedP = data.path || root.currentPath
                if (appliedP && cleanPath(appliedP) === cleanPath(root.currentPath)) {
                    root.walldAppliedPath = cleanPath(appliedP)
                    root.walldRenderReady = true
                    root.walldDegraded = false
                    if (root.walldPlaybackPaused)
                        root.syncWalldPause()
                }
            } else if (type === "skwd_wall_apply_result" && data) {
                if (data.ok) {
                    root.walldAppliedPath = cleanPath(root.currentPath)
                } else {
                    // Async renderer failure AFTER walld accepted the apply
                    root.walldDegraded = true
                    root.walldRenderReady = false
                }
            }
        }

        target: MatusDaemonService
    }

    // Warm listing of the active wallpaper directory for random picks (IPC).
    FolderListModel {
        id: _randomSourceModel

        folder: root.effectiveDirectory
        nameFilters: {
            // Parallax renders stills only in QML — animated sources (GIF +
            // video) delegate to skwd and are excluded, matching the pickers.
            const stillExts = ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.avif"]
            const animatedExts = ["*.gif", "*.mp4", "*.m4v", "*.mkv", "*.webm", "*.mov", "*.avi"]
            return MatusConfig.wallpaper.parallaxEnabled ? stillExts : stillExts.concat(animatedExts)
        }
        showDirs: false
        showDotAndDotDot: false
        caseSensitive: false
        sortCaseSensitive: false
    }
}

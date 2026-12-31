pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell.Hyprland
import Quickshell.Io
import qs.Services

Item {
    id: root

    readonly property string configPath: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/matushell/config.json"
    readonly property bool gamemodeEffectiveDirectScanout: services.gamemode.hyprDirectScanout && services.gamemode.hyprHwCursor && services.gamemode.disableShellOnFullscreen
    readonly property bool configLoaded: configFile._fileLoaded

    // Default quick-toggle layout (outside JsonAdapter so it is never serialized).
    readonly property var defaultSidebarPages: [[
            {
                "id": "network",
                "sizeH": 1,
                "sizeW": 3,
                "type": "network"
            },
            {
                "id": "bluetooth",
                "sizeH": 1,
                "sizeW": 3,
                "type": "bluetooth"
            },
            {
                "id": "volumeSlider",
                "sizeH": 1,
                "sizeW": 5,
                "type": "volumeSlider"
            },
            {
                "id": "micSlider",
                "sizeH": 1,
                "sizeW": 5,
                "type": "micSlider"
            },
            {
                "id": "audio",
                "sizeH": 1,
                "sizeW": 3,
                "type": "audio"
            },
            {
                "id": "mic",
                "sizeH": 1,
                "sizeW": 3,
                "type": "mic"
            },
            {
                "id": "nightLight",
                "sizeH": 1,
                "sizeW": 2,
                "type": "nightLight"
            },
            {
                "id": "idleInhibitor",
                "sizeH": 1,
                "sizeW": 2,
                "type": "idleInhibitor"
            },
            {
                "id": "dnd",
                "sizeH": 1,
                "sizeW": 2,
                "type": "dnd"
            },
            {
                "id": "gameMode",
                "sizeH": 1,
                "sizeW": 2,
                "type": "gameMode"
            },
            {
                "id": "brightnessSlider",
                "sizeH": 1,
                "sizeW": 5,
                "type": "brightnessSlider"
            },
            {
                "id": "screenSnip",
                "sizeH": 1,
                "sizeW": 1,
                "type": "screenSnip"
            },
            {
                "id": "screenRecord",
                "sizeH": 1,
                "sizeW": 3,
                "type": "screenRecord"
            },
            {
                "id": "powerProfile",
                "sizeH": 1,
                "sizeW": 5,
                "type": "powerProfile"
            },
            {
                "id": "colorPicker",
                "sizeH": 1,
                "sizeW": 1,
                "type": "colorPicker"
            }
        ]]

    // Canonical default 8-column landscape dashboard quick-toggle layout.
    readonly property var defaultDashboardPages: [[
            {
                "id": "network",
                "sizeH": 1,
                "sizeW": 4,
                "type": "network"
            },
            {
                "id": "bluetooth",
                "sizeH": 1,
                "sizeW": 4,
                "type": "bluetooth"
            },
            {
                "id": "volumeSlider",
                "sizeH": 1,
                "sizeW": 4,
                "type": "volumeSlider"
            },
            {
                "id": "brightnessSlider",
                "sizeH": 1,
                "sizeW": 4,
                "type": "brightnessSlider"
            },
            {
                "id": "micSlider",
                "sizeH": 1,
                "sizeW": 4,
                "type": "micSlider"
            },
            {
                "id": "audio",
                "sizeH": 1,
                "sizeW": 2,
                "type": "audio"
            },
            {
                "id": "mic",
                "sizeH": 1,
                "sizeW": 2,
                "type": "mic"
            },
            {
                "id": "nightLight",
                "sizeH": 1,
                "sizeW": 2,
                "type": "nightLight"
            },
            {
                "id": "idleInhibitor",
                "sizeH": 1,
                "sizeW": 2,
                "type": "idleInhibitor"
            },
            {
                "id": "dnd",
                "sizeH": 1,
                "sizeW": 2,
                "type": "dnd"
            },
            {
                "id": "gameMode",
                "sizeH": 1,
                "sizeW": 2,
                "type": "gameMode"
            },
            {
                "id": "powerProfile",
                "sizeH": 1,
                "sizeW": 4,
                "type": "powerProfile"
            },
            {
                "id": "screenRecord",
                "sizeH": 1,
                "sizeW": 2,
                "type": "screenRecord"
            },
            {
                "id": "screenSnip",
                "sizeH": 1,
                "sizeW": 1,
                "type": "screenSnip"
            },
            {
                "id": "colorPicker",
                "sizeH": 1,
                "sizeW": 1,
                "type": "colorPicker"
            }
        ]]

    property JsonObject bar: adapter.bar
    property JsonObject dock: adapter.dock
    property JsonObject launcher: adapter.launcher
    property JsonObject sidebar: adapter.sidebar
    property JsonObject lockscreen: adapter.lockscreen
    property JsonObject appearance: adapter.appearance
    property JsonObject animation: adapter.animation
    property JsonObject theme: adapter.theme
    property JsonObject wallpaper: adapter.wallpaper
    property JsonObject visualiser: adapter.visualiser
    property JsonObject backgroundWidgets: adapter.backgroundWidgets
    property JsonObject services: adapter.services
    property int configRevision: 0
    // Paths already reported by _warnUnknownPath (warn-once guard)
    property var _warnedUnknownPaths: ({})
    // Re-apply layer rules once the daemon socket connects if an eval was queued early
    property bool _pendingHyprLayerRules: false

    signal configReloadedExternally
    // Emitted after the debounced config write has landed on disk (FileView saved)
    signal configSaved

    function dockPositionAllowed(pos: string): bool {
        if (pos !== "top" && pos !== "bottom" && pos !== "left" && pos !== "right")
            return false
        if (bar.position === pos)
            return false
        if (bar.island.enabled && (bar.position === "left" || bar.position === "right") && pos === "top")
            return false
        return true
    }

    function effectiveDockPosition(): string {
        const fallback = bar.position === "bottom" ? "top" : "bottom"
        if (launcher.mode !== "spotlight")
            return fallback
        if (dockPositionAllowed(dock.position))
            return dock.position
        if (dockPositionAllowed(fallback))
            return fallback
        const order = ["bottom", "top", "right", "left"]
        for (let i = 0; i < order.length; i++) {
            if (dockPositionAllowed(order[i]))
                return order[i]
        }
        return fallback
    }

    // Dot-path access into the config tree ("bar.widgets.clock.style").
    // Reading configRevision inside pathValue keeps function-based bindings
    // reactive to internal and external config changes.
    function pathValue(path: string): var {
        const rev = configRevision
        if (!path)
            return undefined
        const parts = path.split(".")
        let curr = root
        for (let i = 0; i < parts.length; i++) {
            if (!curr || curr[parts[i]] === undefined) {
                _warnUnknownPath(path)
                return undefined
            }
            curr = curr[parts[i]]
        }
        return curr
    }

    function setPathValue(path: string, value: var): void {
        if (!path)
            return
        const parts = path.split(".")
        let curr = root
        for (let i = 0; i < parts.length - 1; i++) {
            if (!curr) {
                _warnUnknownPath(path)
                return
            }
            curr = curr[parts[i]]
        }
        if (!curr || curr[parts[parts.length - 1]] === undefined) {
            _warnUnknownPath(path)
            return
        }
        curr[parts[parts.length - 1]] = value
    }

    // Writes the dot path and logs the "Set" line — the one call for
    // config-owned rows and search-result writes. reset=true marks resets.
    function commitPathValue(path: string, value: var, reset: bool): void {
        if (!path)
            return
        setPathValue(path, value)
        MatusLogger.log("Set", path + " = " + value + (reset ? " (reset)" : ""))
    }

    function _warnUnknownPath(path: string): void {
        // Once per path: pathValue runs inside per-frame bindings, so warning
        // on every evaluation would flood the log on a typo'd configKey.
        if (_warnedUnknownPaths[path])
            return
        _warnedUnknownPaths[path] = true
        MatusLogger.warn("Cfg", "Unknown config path: " + path)
    }

    // One-time migration for legacy wallpaper.colorScheme / wallpaper.matugenType keys.
    function _migrateLegacyThemeConfig(): bool {
        try {
            const rawText = configFile.text()
            if (!rawText)
                return false
            const parsed = JSON.parse(rawText)
            if (parsed.theme !== undefined || !parsed.wallpaper)
                return false
            let migrated = false
            if (typeof parsed.wallpaper.colorScheme === "string" && parsed.wallpaper.colorScheme.length > 0) {
                adapter.theme.mode = parsed.wallpaper.colorScheme
                migrated = true
            }
            if (typeof parsed.wallpaper.matugenType === "string" && parsed.wallpaper.matugenType.length > 0) {
                adapter.theme.matugenType = parsed.wallpaper.matugenType
                migrated = true
            }
            if (migrated)
                MatusLogger.log("Cfg", "Migrated legacy wallpaper theme settings to theme.*")
            return migrated
        } catch (e) {
            return false
        }
    }

    function updateHyprlandLayerRules() {
        // OLED mode and Liquid Glass render opaque surfaces (Liquid Glass refracts directly at alpha 1).
        var isTransparent = !appearance.oledMode && appearance.surfaceStyle !== "liquid" && appearance.baseTransparency > 0 && appearance.baseTransparency < 1.0
        var effectiveBlur = appearance.blurEnabled && isTransparent
        var ignoreVal = Math.max(0, appearance.baseTransparency - 0.03).toFixed(2)
        var luaScript = "hl.layer_rule({ name = 'matushell-blur', match = { namespace = '^matushell:.*' }, blur = " + (effectiveBlur ? "true" : "false") + " }); "
        if (effectiveBlur) {
            luaScript += "hl.layer_rule({ name = 'matushell-ignore-alpha', match = { namespace = '^matushell:.*' }, ignore_alpha = " + ignoreVal + " }); "
        }
        luaScript += MatusWindowFrost.hyprlandLayerRuleLua()
        luaScript += "hl.layer_rule({ name = 'matushell-nonblur', match = { namespace = '^matushell:(reservation|wallpaper|screencorners|bgwidgets|snip|colorpicker|notifimagecache|adaptiveshadow|overview)$' }, blur = false }); "
        luaScript += "hl.layer_rule({ name = 'matushell-overview-rules', match = { namespace = '^matushell:overview$' }, blur = false, no_anim = true, ignore_alpha = 0.0 }); "
        luaScript += "hl.layer_rule({ name = 'skwd-paper-noanim', match = { namespace = '^skwd-paper.*' }, no_anim = true }); "
        luaScript += "hl.layer_rule({ name = 'skwd-wall-noanim', match = { namespace = '^skwd-wall.*' }, no_anim = true });"
        if (!MatusDaemonService.send("hypr_eval", {
            "script": luaScript
        }))
            root._pendingHyprLayerRules = true
        else
            root._pendingHyprLayerRules = false
    }

    function iconWidgetStyle(id) {
        const map = bar.iconWidgetStyles
        return map && map[id] !== undefined ? map[id] : bar.iconStyle
    }

    function setIconWidgetStyle(id, style) {
        const map = Object.assign({}, bar.iconWidgetStyles)
        map[id] = style
        bar.iconWidgetStyles = map
    }

    onConfigLoadedChanged: if (configLoaded)
        updateHyprlandLayerRules()

    Connections {
        function onRawEvent(event) {
            if (event.name === "configreloaded" && root.configLoaded) {
                root.updateHyprlandLayerRules()
            }
        }

        target: Hyprland
    }

    Connections {
        function onIsConnectedChanged() {
            if (MatusDaemonService.isConnected && root._pendingHyprLayerRules && root.configLoaded) {
                root._pendingHyprLayerRules = false
                root.updateHyprlandLayerRules()
            }
        }

        target: MatusDaemonService
    }

    Connections {
        function onBaseTransparencyChanged() {
            if (root.configLoaded)
                frostRuleDebounce.schedule()
        }

        function onOledModeChanged() {
            if (root.configLoaded)
                root.updateHyprlandLayerRules()
        }

        function onBlurEnabledChanged() {
            if (root.configLoaded)
                root.updateHyprlandLayerRules()
        }

        function onSurfaceStyleChanged() {
            if (root.configLoaded)
                root.updateHyprlandLayerRules()
        }

        target: adapter.appearance
    }

    Connections {
        function onDimStrengthChanged() {
            if (root.configLoaded)
                frostRuleDebounce.schedule()
        }

        function onEnabledChanged() {
            if (root.configLoaded)
                root.updateHyprlandLayerRules()
        }

        target: wallpaper.windowBlur
    }

    // One hyprctl eval per dim-strength slider drag, not per step
    MatusDebounce {
        id: frostRuleDebounce

        onTriggered: root.updateHyprlandLayerRules()
    }

    Timer {
        id: blockReloadTimer

        interval: 500
        repeat: false
    }

    Timer {
        id: manualReloadTimer

        interval: 100
        repeat: false
        onTriggered: {
            configFile.reload()
            root.configRevision++
            root.configReloadedExternally()
        }
    }

    Timer {
        id: writeDebounceTimer

        interval: 100
        repeat: false
        onTriggered: configFile.writeAdapter()
    }

    FileView {
        id: configFile

        property bool _fileLoaded: false

        path: root.configPath
        watchChanges: true
        blockLoading: true

        Component.onDestruction: {
            if (writeDebounceTimer.running) {
                configFile.writeAdapter()
            }
        }

        onFileChanged: {
            if (!blockReloadTimer.running) {
                manualReloadTimer.restart()
            }
        }
        onLoaded: {
            const migrated = root._migrateLegacyThemeConfig()
            _fileLoaded = true
            if (migrated) {
                blockReloadTimer.restart()
                writeDebounceTimer.restart()
            }
        }
        onAdapterUpdated: {
            if (_fileLoaded) {
                root.configRevision++
                blockReloadTimer.restart()
                writeDebounceTimer.restart()
            }
        }
        onSaved: root.configSaved()
        onLoadFailed: function (error) {
            if (error === FileViewError.FileNotFound) {
                if (!_fileLoaded) {
                    _fileLoaded = true
                    writeAdapter()
                }
            }
        }

        JsonAdapter {
            id: adapter

            property JsonObject bar: JsonObject {
                property int height: 40
                property int pillHeight: 32
                property int iconButtonSize: 30
                property string iconStyle: "material"
                property var iconWidgetStyles: ({})
                property int groupPillSpacing: 6
                property int groupNoneSpacing: 4
                property string position: "top"
                property string mode: "float"
                property string floatStyle: "isolated"
                property string islandStyle: "pill"
                property string connectedShape: "waterdrop"
                property int connectedFrameThickness: 10
                property string autoHide: "off"
                property bool adaptiveShadow: false
                property int shadowStrength: 85
                property string groupStyle: "pills"
                property bool unifyGroupStyle: true
                property string leftGroupStyle: "pills"
                property string middleGroupStyle: "pills"
                property string rightGroupStyle: "pills"
                property string groupColor: "primaryContainer"
                property bool unifyGroupColors: false
                property string leftGroupColor: "surfaceContainer"
                property string middleGroupColor: "primaryContainer"
                property string rightGroupColor: "surfaceContainer"
                property int width: 88
                property int floatEdgeMargin: 12
                property int floatSideMargin: 12
                property int floatRadius: 30
                property int roundCornerSize: 22
                property var leftLayout: ["osIcon", "activeWindow", "mediaPlayer", "wallpaperToggle", "colorPicker", "notes"]
                property var middleLayout: ["powerMenuToggle", "clock", "weather", "workspaces"]
                property string middleCenteredWidget: ""
                property var rightLayout: ["systemTray", "settingsToggle", "systemMonitor", "controlCenterToggle", "powerProfileToggle", "notificationToggle"]

                property JsonObject widgets: JsonObject {
                    property JsonObject clock: JsonObject {
                        property bool showDate: true
                        property string style: "material"
                        property string pillSide: "left"
                    }

                    property JsonObject weather: JsonObject {
                        property string iconSide: "right"
                        property string style: "material"
                    }

                    property JsonObject monitors: JsonObject {
                        property bool showCpu: true
                        property bool showMemory: false
                        property bool showTemp: true
                        property bool showGpu: true
                        property bool showGpuTemp: true
                        property int gpuSelection: 0
                        property bool showValue: false
                        property bool animateValue: true
                        property bool percentageOnly: false
                        property string style: "outline"
                        property int cpuWarningThreshold: 90
                        property int memoryWarningThreshold: 95
                        property int tempWarningThreshold: 80
                        property int gpuWarningThreshold: 90
                        property int gpuTempWarningThreshold: 80
                    }

                    property JsonObject mediaPlayer: JsonObject {
                        property string style: "material"
                        property string clickAction: "popout"
                    }

                    property JsonObject tray: JsonObject {
                        property bool compact: true
                        property bool clickExpand: false
                        property int iconStyle: 0
                    }

                    property JsonObject audioVisualiser: JsonObject {
                        property int pillWidth: 104
                        property real pillGain: 2.0
                    }

                    property JsonObject activeWindow: JsonObject {
                        property string showMode: "both"
                        property string alignment: "left"
                        property int iconStyle: 0
                    }

                    property JsonObject powerProfile: JsonObject {
                        property string style: "material"
                        property bool batteryOnly: true
                        property bool showPercentage: true
                        property string clickAction: "popout"
                    }

                    property JsonObject controlCenter: JsonObject {
                        property string style: "material"
                        property string clickAction: "sidebar"
                    }

                    property JsonObject notifications: JsonObject {
                        property string clickAction: "sidebar"
                    }

                    property JsonObject workspaces: JsonObject {
                        property int minCount: 6
                        property string style: "material"
                        property int activeOpacity: 100
                        property var numberMap: []
                    }

                    property JsonObject osIcon: JsonObject {
                        property string mode: "auto"
                        property string path: ""
                        property bool tint: true
                        property string style: "material"
                    }

                    property JsonObject powerMenu: JsonObject {
                        property string style: "material"
                    }

                    property JsonObject clockTools: JsonObject {
                        property bool showIcon: true
                        property bool useGreeting: true
                        property string idleText: ""
                    }

                    property JsonObject taskbar: JsonObject {
                        property string style: "simple"
                        property bool previewEnabled: true
                        property int iconStyle: 0
                        property int iconTint: 90
                        property int iconSaturation: 0
                        property int iconContrast: 0
                        property int iconBrightness: 15
                        property int monoSaturation: -100
                        property int monoContrast: 25
                        property int monoBrightness: -25
                    }
                }

                property JsonObject island: JsonObject {
                    property bool enabled: false
                    property string autoHide: "off"
                    property int height: 40
                    property int edgeMargin: 12
                    property var layout: ["weather", "clock", "network", "battery", "notifications"]
                    property string centeredWidget: ""
                    property bool transparent: false
                    property string groupStyle: "none"
                    property bool media: true
                    property bool mediaLyrics: true
                    property bool osd: true
                    property bool power: true
                    property bool polkit: true
                    property bool notificationsPopup: true
                    property bool workspaces: true
                    property int roundCornerSize: 22
                    property bool bubblesEnabled: false
                    property var bubbleStyles: ({})
                    property var leftBubbles: ["media"]
                    property var rightBubbles: ["controlcenter"]

                    property JsonObject clock: JsonObject {
                        property bool showDate: true
                        property string style: "simple"
                        property string pillSide: "left"
                    }

                    property JsonObject weather: JsonObject {
                        property string iconSide: "left"
                        property bool showIcon: true
                        property string style: "simple"
                    }

                    property JsonObject network: JsonObject {
                        property int bars: 5
                    }

                    property JsonObject battery: JsonObject {
                        property string style: "material"
                        property bool showPercentage: false
                    }

                    onRoundCornerSizeChanged: {
                        const clamped = Math.max(0, Math.min(40, roundCornerSize))
                        if (clamped !== roundCornerSize) {
                            MatusLogger.error("Cfg", "bar.island.roundCornerSize " + roundCornerSize + " out of range (0-40), clamped to " + clamped)
                            roundCornerSize = clamped
                        }
                    }

                    onHeightChanged: {
                        const clamped = Math.max(20, Math.min(60, height))
                        if (clamped !== height) {
                            MatusLogger.error("Cfg", "bar.island.height " + height + " out of range (20-60), clamped to " + clamped)
                            height = clamped
                        }
                    }

                    // Gate island edge margin to (0-100) range with logging if out of range
                    onEdgeMarginChanged: {
                        const clamped = Math.max(0, Math.min(100, edgeMargin))
                        if (clamped !== edgeMargin) {
                            MatusLogger.error("Cfg", "bar.island.edgeMargin " + edgeMargin + " out of range (0-100), clamped to " + clamped)
                            edgeMargin = clamped
                        }
                    }
                }

                property JsonObject dashboard: JsonObject {
                    property string mode: "connected"
                    property string headerStyle: "banner"
                    property JsonObject quickToggles: JsonObject {
                        property int columns: 8
                        property var pages: root.defaultDashboardPages
                    }
                }

                // Gate connected frame thickness to (2-12) range with logging if out of range
                onConnectedFrameThicknessChanged: {
                    const clamped = Math.max(2, Math.min(12, connectedFrameThickness))
                    if (clamped !== connectedFrameThickness) {
                        MatusLogger.error("Cfg", "bar.connectedFrameThickness " + connectedFrameThickness + " out of range (2-12), clamped to " + clamped)
                        connectedFrameThickness = clamped
                    }
                }

                onRoundCornerSizeChanged: {
                    const clamped = Math.max(0, Math.min(40, roundCornerSize))
                    if (clamped !== roundCornerSize) {
                        MatusLogger.error("Cfg", "bar.roundCornerSize " + roundCornerSize + " out of range (0-40), clamped to " + clamped)
                        roundCornerSize = clamped
                    }
                }

                onPositionChanged: {
                    if (position !== "top" && position !== "bottom" && position !== "left" && position !== "right") {
                        MatusLogger.error("Cfg", "bar.position '" + position + "' invalid, reset to top")
                        position = "top"
                    }
                }
            }

            property JsonObject dock: JsonObject {
                property bool pinned: false
                property var pinnedApps: ["firefox", "kitty", "thunar"]
                property bool enabled: true
                property string position: "bottom"
                property string style: "simple"
                property int iconStyle: 0
                property bool showPinButton: true
                property bool showLauncherButton: true
                property bool previewEnabled: true
                property int iconSize: 40
                property int iconTint: 90
                property int iconSaturation: 0
                property int iconContrast: 0
                property int iconBrightness: 25
                property int iconSpacing: 12
                property string mode: "float"
                property int floatEdgeMargin: 18
                property int floatRadius: 30
                property int roundCornerRadius: 22

                // Clamp hand-edited values to the Hub stepper ranges with logging if out of range
                onPositionChanged: {
                    if (position !== "top" && position !== "bottom" && position !== "left" && position !== "right") {
                        MatusLogger.error("Cfg", "dock.position '" + position + "' invalid, reset to bottom")
                        position = "bottom"
                    }
                }

                onStyleChanged: {
                    if (style !== "simple" && style !== "material") {
                        MatusLogger.error("Cfg", "dock.style '" + style + "' invalid, reset to simple")
                        style = "simple"
                    }
                }

                onIconStyleChanged: {
                    const clamped = Math.max(0, Math.min(1, iconStyle))
                    if (clamped !== iconStyle) {
                        MatusLogger.error("Cfg", "dock.iconStyle " + iconStyle + " out of range (0-1), clamped to " + clamped)
                        iconStyle = clamped
                    }
                }

                onIconSizeChanged: {
                    const clamped = Math.max(20, Math.min(60, iconSize))
                    if (clamped !== iconSize) {
                        MatusLogger.error("Cfg", "dock.iconSize " + iconSize + " out of range (20-60), clamped to " + clamped)
                        iconSize = clamped
                    }
                }

                onIconTintChanged: {
                    const clamped = Math.max(0, Math.min(100, iconTint))
                    if (clamped !== iconTint) {
                        MatusLogger.error("Cfg", "dock.iconTint " + iconTint + " out of range (0-100), clamped to " + clamped)
                        iconTint = clamped
                    }
                }

                onIconSaturationChanged: {
                    const clamped = Math.max(-100, Math.min(100, iconSaturation))
                    if (clamped !== iconSaturation) {
                        MatusLogger.error("Cfg", "dock.iconSaturation " + iconSaturation + " out of range (-100-100), clamped to " + clamped)
                        iconSaturation = clamped
                    }
                }

                onIconContrastChanged: {
                    const clamped = Math.max(-100, Math.min(100, iconContrast))
                    if (clamped !== iconContrast) {
                        MatusLogger.error("Cfg", "dock.iconContrast " + iconContrast + " out of range (-100-100), clamped to " + clamped)
                        iconContrast = clamped
                    }
                }

                onIconBrightnessChanged: {
                    const clamped = Math.max(-100, Math.min(100, iconBrightness))
                    if (clamped !== iconBrightness) {
                        MatusLogger.error("Cfg", "dock.iconBrightness " + iconBrightness + " out of range (-100-100), clamped to " + clamped)
                        iconBrightness = clamped
                    }
                }

                onIconSpacingChanged: {
                    const clamped = Math.max(0, Math.min(24, iconSpacing))
                    if (clamped !== iconSpacing) {
                        MatusLogger.error("Cfg", "dock.iconSpacing " + iconSpacing + " out of range (0-24), clamped to " + clamped)
                        iconSpacing = clamped
                    }
                }

                onFloatEdgeMarginChanged: {
                    const clamped = Math.max(0, Math.min(30, floatEdgeMargin))
                    if (clamped !== floatEdgeMargin) {
                        MatusLogger.error("Cfg", "dock.floatEdgeMargin " + floatEdgeMargin + " out of range (0-30), clamped to " + clamped)
                        floatEdgeMargin = clamped
                    }
                }

                onFloatRadiusChanged: {
                    const clamped = Math.max(0, Math.min(30, floatRadius))
                    if (clamped !== floatRadius) {
                        MatusLogger.error("Cfg", "dock.floatRadius " + floatRadius + " out of range (0-30), clamped to " + clamped)
                        floatRadius = clamped
                    }
                }

                onRoundCornerRadiusChanged: {
                    const clamped = Math.max(0, Math.min(40, roundCornerRadius))
                    if (clamped !== roundCornerRadius) {
                        MatusLogger.error("Cfg", "dock.roundCornerRadius " + roundCornerRadius + " out of range (0-40), clamped to " + clamped)
                        roundCornerRadius = clamped
                    }
                }
            }

            property JsonObject launcher: JsonObject {
                property string mode: "merge"
                property string style: "material"

                onModeChanged: {
                    if (mode === "morph") {
                        mode = "merge"
                        return
                    }
                    if (mode !== "merge" && mode !== "spotlight") {
                        MatusLogger.error("Cfg", "launcher.mode '" + mode + "' invalid, reset to merge")
                        mode = "merge"
                    }
                }

                onStyleChanged: {
                    if (style !== "material" && style !== "simple") {
                        MatusLogger.error("Cfg", "launcher.style '" + style + "' invalid, reset to material")
                        style = "material"
                    }
                }
            }

            property JsonObject sidebar: JsonObject {
                property int width: 450
                property string headerStyle: "banner"
                property JsonObject quickToggles: JsonObject {
                    property int columns: 5
                    property var pages: root.defaultSidebarPages
                }
            }

            property JsonObject lockscreen: JsonObject {
                property bool showClock: true
                property bool showAtAGlance: true
                property bool showNotifications: true
                property bool showAvatar: true
                property bool showQuickTools: true
                property bool showPowerMenu: true
                property bool parallaxEnabled: true
                property int blurStrength: 100
                property int tintStrength: 0
                property string blurColor: "surface"
                property int vignetteStrength: 65
                property string vignetteColor: "surface"
                property string buttonStyle: "material"

                onButtonStyleChanged: {
                    if (buttonStyle !== "material" && buttonStyle !== "simple") {
                        MatusLogger.error("Cfg", "lockscreen.buttonStyle '" + buttonStyle + "' invalid, reset to material")
                        buttonStyle = "material"
                    }
                }
            }

            property JsonObject appearance: JsonObject {
                property string iconTheme: ""
                property int fontScale: 5
                property string fontStyle: "round"
                property int paddingScale: 5
                property int spacingScale: 5
                property int radiusScale: 5
                property bool dndEnabled: false
                property bool blurEnabled: false
                property bool shadowsEnabled: true
                property real shellShadowOpacity: 0.75
                property int shellShadowBlur: 20
                property bool oledMode: false
                // Where the OLED surface override applies: "shell" patches the
                // shell tokens only; "matugen" also bakes it into the daemon's
                // palette generation.
                property string oledScope: "matugen"
                property bool notifFullscreenPopups: true
                property string notifPosition: "bottom-right"
                property bool osdFullscreenPopups: true
                property bool showCriticalAlways: true
                property int screenCornerMode: 2
                property int screenCornerRadius: 23
                property real baseTransparency: 1.0
                property real layerTransparency: 1.0
                property string surfaceStyle: "material"
                property string liquidGlassPreset: "liquid"
                property bool liquidGlassRimEnabled: true
                property string liquidGlassRimStyle: "specular"
                property int liquidGlassRimWidth: 1
                property real liquidGlassRimStrength: 1.0
                property string liquidGlassRimColor: "white"
                property bool shellBorderEnabled: false
                property int shellBorderWidth: 2
                property string shellBorderColor: "primary"
                property real shellBorderOpacity: 0.3
                property string popoutMode: "connected"
                property int popoutRoundCornerSize: 24

                onSurfaceStyleChanged: {
                    if (surfaceStyle !== "material" && surfaceStyle !== "liquid") {
                        MatusLogger.error("Cfg", "appearance.surfaceStyle '" + surfaceStyle + "' invalid, reset to material")
                        surfaceStyle = "material"
                    }
                }

                onLiquidGlassPresetChanged: {
                    const valid = ["liquid", "clear", "soft", "frosted", "drop"]
                    if (valid.indexOf(liquidGlassPreset) === -1) {
                        MatusLogger.error("Cfg", "appearance.liquidGlassPreset '" + liquidGlassPreset + "' invalid, reset to liquid")
                        liquidGlassPreset = "liquid"
                    }
                }

                onLiquidGlassRimStyleChanged: {
                    const valid = ["specular", "hairline", "soft", "prism", "frosted"]
                    if (valid.indexOf(liquidGlassRimStyle) === -1) {
                        MatusLogger.error("Cfg", "appearance.liquidGlassRimStyle '" + liquidGlassRimStyle + "' invalid, reset to specular")
                        liquidGlassRimStyle = "specular"
                    }
                }

                onLiquidGlassRimWidthChanged: {
                    const clamped = Math.max(1, Math.min(3, Math.round(liquidGlassRimWidth)))
                    if (clamped !== liquidGlassRimWidth) {
                        MatusLogger.error("Cfg", "appearance.liquidGlassRimWidth " + liquidGlassRimWidth + " out of range (1-3), clamped to " + clamped)
                        liquidGlassRimWidth = clamped
                    }
                }

                onLiquidGlassRimStrengthChanged: {
                    const clamped = isNaN(liquidGlassRimStrength) ? 1.0 : Math.max(0.0, Math.min(2.0, liquidGlassRimStrength))
                    if (clamped !== liquidGlassRimStrength) {
                        MatusLogger.error("Cfg", "appearance.liquidGlassRimStrength " + liquidGlassRimStrength + " out of range (0.0-2.0), clamped to " + clamped)
                        liquidGlassRimStrength = clamped
                    }
                }

                onLiquidGlassRimColorChanged: {
                    const valid = ["white", "primary", "secondary", "tertiary"]
                    if (valid.indexOf(liquidGlassRimColor) === -1) {
                        MatusLogger.error("Cfg", "appearance.liquidGlassRimColor '" + liquidGlassRimColor + "' invalid, reset to white")
                        liquidGlassRimColor = "white"
                    }
                }

                onPopoutRoundCornerSizeChanged: {
                    const clamped = Math.max(0, Math.min(40, popoutRoundCornerSize))
                    if (clamped !== popoutRoundCornerSize) {
                        MatusLogger.error("Cfg", "appearance.popoutRoundCornerSize " + popoutRoundCornerSize + " out of range (0-40), clamped to " + clamped)
                        popoutRoundCornerSize = clamped
                    }
                }
            }

            property JsonObject animation: JsonObject {
                property bool overshootEnabled: true
                property int speedScale: 100
                property int overshootStrength: 100
                property int jellyStrength: 100

                // Gate deform scale to (0-200) range with logging if out of range
                onJellyStrengthChanged: {
                    const clamped = Math.max(0, Math.min(200, jellyStrength))
                    if (clamped !== jellyStrength) {
                        MatusLogger.error("Cfg", "animation.jellyStrength " + jellyStrength + " out of range (0-200), clamped to " + clamped)
                        jellyStrength = clamped
                    }
                }
            }

            property JsonObject theme: JsonObject {
                property string source: "wallpaper"
                property string mode: "smart"
                property string matugenType: "scheme-smart"
                property string customScheme: "tokyo-night"
            }

            property JsonObject wallpaper: JsonObject {
                property bool enabled: true
                property string path: ""
                property var directories: []
                property string activeDirectory: ""
                property string weWorkshopDir: ""
                property string transition: "fade"
                property string skwdTransition: "fade"
                property var skwdTransitionColors: ({
                        "photo-cutout": {
                            "source": "palette"
                        },
                        "slat-turn": {
                            "source": "palette"
                        },
                        "sunlit-arcade": {
                            "source": "palette"
                        },
                        "paper-heart": {
                            "source": "palette"
                        },
                        "circle-crop": {
                            "source": "palette"
                        },
                        "fadecolor": {
                            "source": "palette"
                        },
                        "ink-splash": {
                            "source": "palette"
                        },
                        "directional-scaled": {
                            "source": "palette"
                        },
                        "puzzle-right": {
                            "source": "palette"
                        }
                    })
                property string previewTransition: "fade"
                property bool livePreview: true
                property bool parallaxEnabled: true
                property bool parallaxVertical: false
                property real parallaxZoom: 1.07
                property bool parallaxPanel: true
                property bool launcherZoom: true
                property real launcherZoomAmount: 1.05
                property bool pauseOnWindow: false
                property bool pauseOnBattery: true
                property bool optimizeScenesOnBattery: true

                property JsonObject windowBlur: JsonObject {
                    property bool enabled: false
                    property int radius: 100
                    property int dimStrength: 60
                    property int fadeMs: 300
                }
            }

            property JsonObject visualiser: JsonObject {
                property bool enabled: true
                property string position: "bottom"
                property string source: "auto"
                property int bars: 60
                property int fps: 60
                property real gain: 1.0
                property bool autoHideDock: false
                property string style: "wave_outlined"
                property string color: "inverse"
                property int rounding: 6
                property int spacing: 4
                property real brightness: 1.0
                property bool waveGlow: true
                property string clickAction: "none"

                onPositionChanged: {
                    if (position !== "top" && position !== "bottom" && position !== "left" && position !== "right") {
                        MatusLogger.error("Cfg", "visualiser.position '" + position + "' invalid, reset to bottom")
                        position = "bottom"
                    }
                }
            }

            property JsonObject backgroundWidgets: JsonObject {
                property bool enabled: true
                property bool alwaysShowGrid: true
                property bool showBorders: false
                property int borderWidth: 2
                property string borderColorRole: "primary"
                property real borderOpacity: 0.3
                property bool showShadows: false

                property JsonObject clock: JsonObject {
                    property StyledWidgetConfig cookie: StyledWidgetConfig {
                        property bool enabled: true
                        property real x: 840
                        property real y: 408
                        property real scale: 1.0
                        property string shape: "Cookie9Sided"
                        property string dialNumberStyle: "full"
                        property string hourHandStyle: "classic"
                        property string minuteHandStyle: "classic"
                        property string secondHandStyle: "line"
                        property string dateStyle: "bubble"
                        property bool timeIndicators: true
                        property bool constantlyRotate: false
                    }

                    property JsonObject pixel: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                        property string orientation: "vertical"
                        property string softColor: "primary"
                        property string boldColor: "inverseSurface"
                        property string font: "gsans"
                    }

                    property JsonObject stacked: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                        property bool showDate: true
                        property string timeColor: "primary"
                        property string labelColor: "surface"
                        property string alignment: "left"
                        property string fontWeight: "medium"
                        property string labelFontWeight: "light"
                        property int fontSize: 84
                        property int labelFontSize: 42
                    }

                    property JsonObject smooth: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                        property bool showDateAndWeather: true
                        property string alignment: "left"
                        property bool invertColors: false
                    }

                    property StyledWidgetConfig shape: StyledWidgetConfig {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                        property string shape: "Cookie9Sided"
                        property bool showDate: true
                        property bool showSeconds: false
                        property string backgroundColor: "primaryContainer"
                    }

                    property StyledWidgetConfig oval: StyledWidgetConfig {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                        property bool showDate: true
                        property bool showSeconds: false
                        property string backgroundColor: "primaryContainer"
                    }

                    property StyledWidgetConfig stackedCard: StyledWidgetConfig {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                        property bool showDate: true
                        property bool showSeconds: false
                        property string backgroundColor: "primaryContainer"
                    }

                    property StyledWidgetConfig world: StyledWidgetConfig {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                        property string backgroundColor: "primaryContainer"
                    }
                }

                property JsonObject atAGlance: JsonObject {
                    property bool enabled: true
                    property real x: 144
                    property real y: 168
                    property real scale: 1.0
                    property bool showGreeting: true
                    property bool showDate: true
                    property bool showQuote: true
                    property bool showWeather: true
                    property bool showMedia: true
                    property string alignment: "left"
                    property int fontSize: 24
                    property int maxWidth: 440
                    property string greetingColor: "primaryContainer"
                    property string dateColor: "surface"
                    property string contentColor: "surface"
                }

                property JsonObject weather: JsonObject {
                    property StyledWidgetConfig card: StyledWidgetConfig {
                        property string backgroundColor: "primaryContainer"

                        property JsonObject v1x1: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }

                        property JsonObject v1x2: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }

                        property JsonObject v1x3: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }

                        property JsonObject v2x3: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }
                    }

                    property StyledWidgetConfig pill: StyledWidgetConfig {
                        property bool enabled: true
                        property real x: 1584
                        property real y: 360
                        property real scale: 1.0
                        property string backgroundColor: "primaryContainer"
                    }

                    property StyledWidgetConfig sun: StyledWidgetConfig {
                        property string backgroundColor: "primaryContainer"

                        property JsonObject compact: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }

                        property JsonObject times: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }

                        property JsonObject arc: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }
                    }

                    property StyledWidgetConfig widget: StyledWidgetConfig {
                        property string backgroundColor: "primaryContainer"

                        property JsonObject compact: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }

                        property JsonObject current: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }

                        property JsonObject details: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }

                        property JsonObject forecast: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }

                        property JsonObject hourly: JsonObject {
                            property bool enabled: false
                            property real x: -1
                            property real y: -1
                            property real scale: 1.0
                        }
                    }
                }

                property JsonObject customText: JsonObject {
                    property bool enabled: false
                    property real x: 64
                    property real y: 200
                    property real scale: 1.0
                    property string content: ""
                    property int fontSize: 32
                    property string fontStyle: "regular"
                    property string alignment: "center"
                    property string color: ""
                }

                property StyledWidgetConfig calendar: StyledWidgetConfig {
                    property JsonObject v1x1: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v1x2: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v2x2: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v2x3: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }
                }

                property StyledWidgetConfig todo: StyledWidgetConfig {
                    property JsonObject v1x1: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v1x2: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v2x2: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v2x3: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }
                }

                property StyledWidgetConfig notes: StyledWidgetConfig {
                    property JsonObject v1x1: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v1x2: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v2x2: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }
                }

                property StyledWidgetConfig timers: StyledWidgetConfig {
                    property bool enabled: false
                    property real x: -1
                    property real y: -1
                    property real scale: 1.0
                    property bool vertical: false
                }

                property StyledWidgetConfig resources: StyledWidgetConfig {
                    property bool enabled: false
                    property real x: -1
                    property real y: -1
                    property real scale: 1.0
                    property bool vertical: false
                    property bool freePositioning: false
                    property string fillMode: "wave"
                    property bool showCpu: true
                    property bool showRam: true
                    property bool showGpu: true
                    property bool showDisk: true
                    property bool showBattery: false
                    property real cpuX: -1
                    property real cpuY: -1
                    property real ramX: -1
                    property real ramY: -1
                    property real gpuX: -1
                    property real gpuY: -1
                    property real diskX: -1
                    property real diskY: -1
                    property real batteryX: -1
                    property real batteryY: -1
                }

                property StyledWidgetConfig expressiveResources: StyledWidgetConfig {
                    property bool enabled: false
                    property real x: -1
                    property real y: -1
                    property real scale: 1.0
                    property bool vertical: false
                    property bool freePositioning: false
                    property string fillMode: "wave"
                    property bool showCpu: true
                    property bool showRam: true
                    property bool showGpu: true
                    property bool showDisk: true
                    property bool showBattery: false
                    property real cpuX: -1
                    property real cpuY: -1
                    property real ramX: -1
                    property real ramY: -1
                    property real gpuX: -1
                    property real gpuY: -1
                    property real diskX: -1
                    property real diskY: -1
                    property real batteryX: -1
                    property real batteryY: -1
                }

                property StyledWidgetConfig usercard: StyledWidgetConfig {
                    property JsonObject v1x2: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v2x2: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v2x3: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }
                }

                property StyledWidgetConfig media: StyledWidgetConfig {
                    property string backgroundMode: "art"

                    property JsonObject v1x1: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v1x2: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v2x2: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject v1x3: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject shape: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                        property string shape: "Cookie9Sided"
                    }

                    property JsonObject capsule: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }

                    property JsonObject card: JsonObject {
                        property bool enabled: false
                        property real x: -1
                        property real y: -1
                        property real scale: 1.0
                    }
                }

                property JsonObject lyrics: JsonObject {
                    property bool enabled: false
                    property real x: -1
                    property real y: -1
                    property int fontSize: 20
                    property string size: "medium"
                    property bool showBackground: true
                    property string backgroundType: "default"
                    property string alignment: "center"
                    property bool invertColors: false
                    property bool showBorders: false
                    property int borderWidth: 2
                    property real borderOpacity: 0.3
                    property string borderColorRole: "primary"
                }

                property JsonObject customImage: JsonObject {
                    property bool enabled: false
                    property real scale: 1.0
                    property var images: []
                }

                property JsonObject sticker: JsonObject {
                    property bool enabled: false
                    property real x: -1
                    property real y: -1
                    property real scale: 1.0
                    property string path: ""
                    property int size: 200
                    property int outlineWidth: 0
                    property var stickers: []
                }
            }

            property JsonObject services: JsonObject {
                property JsonObject clock: JsonObject {
                    property string format: "hh:mm"

                    onFormatChanged: {
                        if (format !== "hh:mm" && format !== "h:mm ap" && format !== "h:mm AP") {
                            MatusLogger.error("Cfg", "services.clock.format '" + format + "' invalid, reset to hh:mm")
                            format = "hh:mm"
                        }
                    }
                }

                property JsonObject idle: JsonObject {
                    property bool lockEnabled: true
                    property int lockTimeout: 180
                    property bool screenOffEnabled: true
                    property int screenOffTimeout: 300
                    property bool suspendEnabled: true
                    property int suspendTimeout: 600
                    property bool lockBeforeSleep: true
                }

                property JsonObject nightLight: JsonObject {
                    property bool autoSchedule: true
                    property int nightTemp: 4500
                    property int dayTemp: 6500
                    property string nightTime: "18:00"
                    property string dayTime: "06:00"
                }

                property JsonObject weather: JsonObject {
                    property string location: ""
                    property string unit: "celsius"
                }

                property JsonObject recording: JsonObject {
                    property int fps: 0
                    property string quality: "very_high"
                    property int bitrate: 0
                    property string tune: "quality"
                }

                property JsonObject sound: JsonObject {
                    property bool enabled: true
                    property int uiVolume: 50
                    property int alertsVolume: 75
                    property bool uiInteractions: true
                    property bool panels: true
                    property bool overview: true
                    property bool lockUnlock: true
                    property bool powerBattery: true
                    property bool captureRecording: true
                    property bool timersAlarms: true
                    property bool notifications: true
                }

                property JsonObject gamemode: JsonObject {
                    property bool dnd: true
                    property bool keepAwake: true
                    property bool muteSoundEffects: true
                    property bool disableShellOnFullscreen: true
                    property bool cavaDisable: true
                    property bool wallpaperDisable: true
                    property bool disableWindowBlur: true
                    property bool nightLightDisable: true
                    property bool hyprAnimations: true
                    property bool hyprBlur: true
                    property bool hyprShadows: true
                    property bool hyprOpaque: true
                    property bool hyprTearing: true
                    property bool hyprDirectScanout: false
                    property bool hyprHwCursor: true
                    property bool hyprGapsRounding: true
                }
            }
        }
    }
}

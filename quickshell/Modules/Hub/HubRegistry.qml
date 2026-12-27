pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Components.Shapes
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.AboutUpdates
import qs.Modules.Hub.Pages.BackgroundWidgets
import qs.Modules.Hub.Pages.Bar
import qs.Modules.Hub.Pages.Dock
import qs.Modules.Hub.Pages.Lockscreen
import qs.Modules.Hub.Pages.Services
import qs.Modules.Hub.Pages.Style
import qs.Modules.Hub.Pages.BackgroundWidgets.Subpages
import qs.Modules.Hub.Pages.Bar.Subpages
import qs.Modules.Hub.Pages.Devices.Subpages
import qs.Modules.Hub.Pages.Services.Subpages
import qs.Modules.Hub.Pages.Style.Subpages

// Unified Settings Hub chapter metadata, route resolution, component lookup, and tonal palette derivation
Singleton {
    id: root

    readonly property var chapters: [
        {
            slug: "style",
            number: "01",
            name: "Style & Theming",
            desc: "Wallpapers, colors, themes, fonts, scaling, and shell appearance.",
            iconName: "palette",
            shape: MaterialShape.Shape.Flower,
            hueType: "primary",
            variant: 0,
            subpages: [
                {
                    slug: "style/wallpaper-picker",
                    title: "Wallpaper Picker",
                    iconName: "wallpaper_slideshow",
                    action: "wallpaper-picker"
                },
                {
                    slug: "style/wallpaper",
                    title: "Wallpaper Settings",
                    iconName: "image"
                },
                {
                    slug: "style/theme",
                    title: "Colors and Theme",
                    iconName: "palette"
                },
                {
                    slug: "style/appearance",
                    title: "Appearance",
                    iconName: "text_format"
                },
                {
                    slug: "style/hyprland-appearance",
                    title: "Hyprland",
                    iconName: "window"
                }
            ]
        },
        {
            slug: "widgets",
            number: "02",
            name: "Background Widgets",
            desc: "Desktop canvas, interactive widgets, and 20 styleable widgets.",
            iconName: "widgets",
            shape: MaterialShape.Shape.Cookie12Sided,
            hueType: "primary",
            variant: 2,
            subpages: [
                {
                    slug: "widgets/cookie-clock",
                    title: "Cookie clock",
                    iconName: "schedule"
                },
                {
                    slug: "widgets/pixel-clock",
                    title: "Pixel clock",
                    iconName: "dialpad"
                },
                {
                    slug: "widgets/stacked-clock",
                    title: "Stacked clock",
                    iconName: "view_agenda"
                },
                {
                    slug: "widgets/smooth-clock",
                    title: "Smooth clock",
                    iconName: "access_time"
                },
                {
                    slug: "widgets/poster-clock",
                    title: "Poster clock",
                    iconName: "format_bold"
                },
                {
                    slug: "widgets/shape-clock",
                    title: "Shape clock",
                    iconName: "cookie"
                },
                {
                    slug: "widgets/oval-clock",
                    title: "Oval clock",
                    iconName: "radio_button_unchecked"
                },
                {
                    slug: "widgets/stacked-card-clock",
                    title: "Stacked card clock",
                    iconName: "splitscreen"
                },
                {
                    slug: "widgets/world-clock",
                    title: "World clock",
                    iconName: "public"
                },
                {
                    slug: "widgets/weather-pill",
                    title: "Weather pill",
                    iconName: "cloud"
                },
                {
                    slug: "widgets/weather-card",
                    title: "Weather card",
                    iconName: "partly_cloudy_day"
                },
                {
                    slug: "widgets/weather-widget",
                    title: "Weather widgets",
                    iconName: "partly_cloudy_day"
                },
                {
                    slug: "widgets/at-a-glance",
                    title: "At a glance",
                    iconName: "dashboard"
                },
                {
                    slug: "widgets/calendar",
                    title: "Calendar & events",
                    iconName: "calendar_today"
                },
                {
                    slug: "widgets/todo",
                    title: "Todo & tasks",
                    iconName: "checklist"
                },
                {
                    slug: "widgets/notes",
                    title: "Notes & scratchpad",
                    iconName: "description"
                },
                {
                    slug: "widgets/timers",
                    title: "Timers & stopwatch",
                    iconName: "hourglass_bottom"
                },
                {
                    slug: "widgets/resources",
                    title: "System resources",
                    iconName: "memory"
                },
                {
                    slug: "widgets/expressive-resources",
                    title: "Expressive resources",
                    iconName: "shapes"
                },
                {
                    slug: "widgets/media",
                    title: "Media player",
                    iconName: "music_note"
                },
                {
                    slug: "widgets/visualiser",
                    title: "Audio visualiser",
                    iconName: "graphic_eq"
                },
                {
                    slug: "widgets/images",
                    title: "Custom image",
                    iconName: "image"
                },
                {
                    slug: "widgets/custom-text",
                    title: "Custom text",
                    iconName: "title"
                },
                {
                    slug: "widgets/user-card",
                    title: "User profile card",
                    iconName: "person"
                },
                {
                    slug: "widgets/stickers",
                    title: "Stickers",
                    iconName: "note"
                },
                {
                    slug: "widgets/lyrics",
                    title: "Lyrics",
                    iconName: "lyrics"
                },
                {
                    slug: "widgets/category",
                    title: "Widget category",
                    iconName: "widgets"
                }
            ]
        },
        {
            slug: "bar",
            number: "03",
            name: "Status Bar",
            desc: "Status bar layout, Dynamic Island, widget grouping, popouts, and bar widgets.",
            iconName: "crop_16_9",
            shape: MaterialShape.Shape.Clover4Leaf,
            hueType: "secondary",
            variant: 1,
            subpages: [
                {
                    slug: "bar/look",
                    title: "Bar look & style",
                    iconName: "design_services",
                    group: "Look & layout"
                },
                {
                    slug: "bar/grouping",
                    title: "Widget grouping & styling",
                    iconName: "dashboard_customize",
                    group: "Look & layout"
                },
                {
                    slug: "bar/island",
                    title: "Dynamic island",
                    iconName: "sliders",
                    group: "Look & layout"
                },
                {
                    slug: "bar/workspaces",
                    title: "Workspaces",
                    iconName: "workspaces",
                    group: "Widgets"
                },
                {
                    slug: "bar/tray",
                    title: "System tray",
                    iconName: "shelf_auto_hide",
                    group: "Widgets"
                },
                {
                    slug: "bar/clock",
                    title: "Clock & date",
                    iconName: "schedule",
                    group: "Widgets"
                },
                {
                    slug: "bar/weather",
                    title: "Weather",
                    iconName: "partly_cloudy_day",
                    group: "Widgets"
                },
                {
                    slug: "bar/system-monitor",
                    title: "System monitor",
                    iconName: "speed",
                    group: "Widgets"
                },
                {
                    slug: "bar/active-window",
                    title: "Active window",
                    iconName: "desktop_windows",
                    group: "Widgets"
                },
                {
                    slug: "bar/audio-visualiser",
                    title: "Audio visualiser",
                    iconName: "graphic_eq",
                    group: "Widgets"
                },
                {
                    slug: "bar/media-player",
                    title: "Media player",
                    iconName: "music_note",
                    group: "Widgets"
                },
                {
                    slug: "bar/power-profile",
                    title: "Power profile",
                    iconName: "battery_charging_full",
                    group: "Widgets"
                },
                {
                    slug: "bar/power-menu",
                    title: "Power menu",
                    iconName: "power_settings_new",
                    group: "Widgets"
                },
                {
                    slug: "bar/control-center",
                    title: "Control center",
                    iconName: "tune",
                    group: "Widgets"
                },
                {
                    slug: "bar/os-icon",
                    title: "OS icon",
                    iconName: "dvr",
                    group: "Widgets"
                },
                {
                    slug: "bar/clock-tools",
                    title: "Clock tools",
                    iconName: "alarm",
                    group: "Widgets"
                },
                {
                    slug: "bar/dashboard",
                    title: "Dashboard",
                    iconName: "dashboard",
                    group: "Widgets"
                },
                {
                    slug: "bar/notifications",
                    title: "Notifications",
                    iconName: "notifications",
                    group: "Widgets"
                }
            ]
        },
        {
            slug: "dock",
            number: "04",
            name: "Dock & Launcher",
            overviewTitle: "Dock",
            desc: "Application dock, app pins, auto-hide, launcher search, and view modes.",
            iconName: "bottom_drawer",
            shape: MaterialShape.Shape.Cookie9Sided,
            hueType: "primary",
            variant: 1,
            subpages: [
                {
                    slug: "dock/launcher",
                    title: "Launcher",
                    iconName: "apps"
                }
            ]
        },
        {
            slug: "lockscreen",
            number: "05",
            name: "Lockscreen",
            desc: "Lock screen widgets, clock styles, background blur, and PAM authentication.",
            iconName: "lock",
            shape: MaterialShape.Shape.Cookie6Sided,
            hueType: "secondary",
            variant: 2,
            subpages: []
        },
        {
            slug: "services",
            number: "06",
            name: "Services",
            desc: "System services: night light, idle keep-awake, game mode, and screen recordings.",
            iconName: "settings",
            shape: MaterialShape.Shape.Sunny,
            hueType: "secondary",
            variant: 0,
            subpages: [
                {
                    slug: "services/night-light",
                    title: "Night light",
                    iconName: "nightlight"
                },
                {
                    slug: "services/idle",
                    title: "Idle & sleep",
                    iconName: "schedule"
                },
                {
                    slug: "services/gamemode",
                    title: "Game mode",
                    iconName: "sports_esports"
                },
                {
                    slug: "services/recordings",
                    title: "Screen recording",
                    iconName: "videocam"
                },
                {
                    slug: "services/notifications",
                    title: "Notifications",
                    iconName: "notifications"
                },
                {
                    slug: "services/sound-effects",
                    title: "Sound effects",
                    iconName: "volume_up"
                }
            ]
        },
        {
            slug: "devices",
            number: "07",
            name: "System & Devices",
            desc: "Network connectivity, bluetooth devices, audio volume, display, and input.",
            iconName: "devices_other",
            shape: MaterialShape.Shape.Clover8Leaf,
            hueType: "tertiary",
            variant: 0,
            hasOverview: false,
            defaultSubpage: "devices/network",
            subpages: [
                {
                    slug: "devices/network",
                    title: "Network & Wi-Fi",
                    iconName: "wifi"
                },
                {
                    slug: "devices/connected",
                    title: "Connected devices",
                    iconName: "devices"
                },
                {
                    slug: "devices/audio",
                    title: "Audio & sound",
                    iconName: "volume_up"
                },
                {
                    slug: "devices/display",
                    title: "Display & monitors",
                    iconName: "desktop_windows"
                },
                {
                    slug: "devices/input",
                    title: "Input Devices",
                    iconName: "mouse"
                }
            ]
        },
        {
            slug: "plugins",
            number: "08",
            name: "Plugins",
            desc: "Shell extensions, custom modules, community plugins, and addon management.",
            iconName: "extension",
            shape: MaterialShape.Shape.Cookie4Sided,
            hueType: "tertiary",
            variant: 1,
            subpages: [
                {
                    slug: "plugins/manager",
                    title: "Plugins",
                    iconName: "extension"
                }
            ]
        },
        {
            slug: "about",
            number: "09",
            name: "About & Updates",
            desc: "System overview, hardware specs, shell version, updates, and user profile.",
            iconName: "update",
            shape: MaterialShape.Shape.VerySunny,
            hueType: "tertiary",
            variant: 2,
            subpages: []
        }
    ]

    readonly property var _chapterBySlug: {
        const map = {}
        for (let i = 0; i < root.chapters.length; i++)
            map[root.chapters[i].slug] = root.chapters[i]
        return map
    }

    readonly property var _chapterIndexBySlug: {
        const map = {}
        for (let i = 0; i < root.chapters.length; i++)
            map[root.chapters[i].slug] = i
        return map
    }

    readonly property var _routeComponents: ({
            // Style & Theming
            "style": compStyleHome,
            "style/wallpaper": compWallpaperSettings,
            "style/theme": compThemeSettings,
            "style/appearance": compAppearanceSettings,
            "style/hyprland-appearance": compHyprlandAppearanceSettings,

            // Background Widgets
            "widgets": compBackgroundWidgetsHome,
            "widgets/cookie-clock": compCookieClockSettings,
            "widgets/pixel-clock": compPixelClockSettings,
            "widgets/stacked-clock": compStackedClockSettings,
            "widgets/smooth-clock": compSmoothClockSettings,
            "widgets/poster-clock": compPosterClockSettings,
            "widgets/shape-clock": compShapeClockSettings,
            "widgets/oval-clock": compOvalClockSettings,
            "widgets/stacked-card-clock": compStackedCardClockSettings,
            "widgets/world-clock": compWorldClockSettings,
            "widgets/weather-pill": compWeatherPillSettings,
            "widgets/weather-card": compWeatherCardSettings,
            "widgets/weather-sun": compWeatherSunSettings,
            "widgets/weather-widget": compWeatherWidgetSettings,
            "widgets/at-a-glance": compAtAGlanceSettings,
            "widgets/calendar": compCalendarSettings,
            "widgets/todo": compTodoSettings,
            "widgets/notes": compNotesSettings,
            "widgets/timers": compTimersSettings,
            "widgets/resources": compResourcesSettings,
            "widgets/expressive-resources": compExpressiveResourcesSettings,
            "widgets/media": compMediaSettings,
            "widgets/visualiser": compVisualiserSettings,
            "widgets/images": compImagesSettings,
            "widgets/custom-text": compCustomTextSettings,
            "widgets/user-card": compUserCardSettings,
            "widgets/stickers": compStickerSettings,
            "widgets/lyrics": compLyricsSettings,
            "widgets/category": compBackgroundWidgetCategorySettings,

            // Status Bar
            "bar": compBarHome,
            "bar/look": compBarLookSettings,
            "bar/grouping": compWidgetStylingSettings,
            "bar/island": compIslandSettings,
            "bar/workspaces": compWorkspaceSettings,
            "bar/tray": compTraySettings,
            "bar/clock": compClockSettings,
            "bar/weather": compBarWeatherSettings,
            "bar/system-monitor": compSystemMonitorSettings,
            "bar/active-window": compActiveWindowSettings,
            "bar/audio-visualiser": compAudioVisualiserSettings,
            "bar/media-player": compMediaPlayerSettings,
            "bar/power-profile": compPowerProfileSettings,
            "bar/power-menu": compPowerMenuSettings,
            "bar/control-center": compControlCenterSettings,
            "bar/os-icon": compOsIconSettings,
            "bar/clock-tools": compClockToolsSettings,
            "bar/dashboard": compDashboardSettings,
            "bar/notifications": compBarNotificationsSettings,
            "bar/taskbar": compTaskbarSettings,

            // Dock & Launcher
            "dock": compDockHome,
            "dock/launcher": compLauncherHome,

            // Lockscreen
            "lockscreen": compLockscreenHome,

            // Services
            "services": compServicesHome,
            "services/night-light": compNightLightSettings,
            "services/idle": compIdleSettings,
            "services/gamemode": compGamemodeSettings,
            "services/recordings": compRecordingsSettings,
            "services/notifications": compNotificationsSettings,
            "services/sound-effects": compSoundEffectsSettings,

            // System & Devices
            "devices": compDevicesHome,
            "devices/network": compDevicesNetwork,
            "devices/connected": compDevicesConnected,
            "devices/audio": compDevicesAudio,
            "devices/display": compDevicesDisplay,
            "devices/input": compDevicesInput,

            // Plugins
            "plugins": compPluginsHome,
            "plugins/manager": compPluginsManager,

            // About & Updates
            "about": compAboutHome
        })

    function chapterBySlug(slug: string): var {
        return root._chapterBySlug[slug] ?? null
    }

    function chapterIndex(slug: string): int {
        const idx = root._chapterIndexBySlug[slug]
        return typeof idx === "number" ? idx : -1
    }

    function subPageBySlug(chapterSlug: string, subSlug: string): var {
        const ch = root.chapterBySlug(chapterSlug)
        if (!ch || !ch.subpages)
            return null
        for (let i = 0; i < ch.subpages.length; i++) {
            if (ch.subpages[i].slug === subSlug)
                return ch.subpages[i]
        }
        return null
    }

    function subPageIndex(chapterSlug: string, subSlug: string): int {
        const ch = root.chapterBySlug(chapterSlug)
        if (!ch || !ch.subpages)
            return -1
        for (let i = 0; i < ch.subpages.length; i++) {
            if (ch.subpages[i].slug === subSlug)
                return i
        }
        return -1
    }

    // Resolves a route string ("home", "<chapter>", "<chapter>/<subpage>", or "widgets/category/<name>")
    function resolveRoute(route: string): var {
        const raw = (route || "").trim()
        if (raw === "" || raw === "home") {
            return {
                isHome: true,
                chapterSlug: "",
                chapter: null,
                subPageSlug: "",
                subPage: null,
                action: "",
                param: ""
            }
        }

        const parts = raw.split("/")
        const chapterSlug = parts[0]
        const chapter = root.chapterBySlug(chapterSlug)
        if (!chapter)
            return null

        if (parts.length === 1) {
            const hasOverview = chapter.hasOverview !== false
            const landingSlug = !hasOverview ? (chapter.defaultSubpage || (chapter.subpages && chapter.subpages.length > 0 ? chapter.subpages[0].slug : "")) : ""
            return {
                isHome: false,
                chapterSlug: chapterSlug,
                chapter: chapter,
                subPageSlug: landingSlug,
                subPage: landingSlug !== "" ? root.subPageBySlug(chapterSlug, landingSlug) : null,
                action: "",
                param: ""
            }
        }

        const subPageSlug = parts[0] + "/" + parts[1]
        const param = parts.length > 2 ? parts.slice(2).join("/") : ""
        const subPage = root.subPageBySlug(chapterSlug, subPageSlug)

        return {
            isHome: false,
            chapterSlug: chapterSlug,
            chapter: chapter,
            subPageSlug: subPageSlug,
            subPage: subPage,
            action: subPage?.action ?? "",
            param: param
        }
    }

    function componentForRoute(route: string): Component {
        return root._routeComponents[route] ?? null
    }

    // Helper for precise HSL color adjustment, preserving alpha and avoiding NaN
    function adjustHsl(col: color, deltaH: real, multS: real, multL: real): color {
        const c = Qt.color(col)
        let h = c.hslHue
        let s = c.hslSaturation
        let l = c.hslLightness

        if (isNaN(h) || h < 0) {
            h = 0
        } else if (deltaH !== 0) {
            h = (h + deltaH + 1.0) % 1.0
        }

        if (isNaN(s))
            s = 0
        if (isNaN(l))
            l = 0

        if (multS !== 1.0)
            s = Math.max(0.0, Math.min(1.0, s * multS))
        if (multL !== 1.0)
            l = Math.max(0.0, Math.min(1.0, l * multL))

        return Qt.hsla(h, s, l, isNaN(c.a) ? 1.0 : c.a)
    }

    // Helper to tint an M3 surface tier with a thematic tint color
    function tintSurface(surfaceCol: color, tintCol: color, tintAmount: real): color {
        const s = Qt.color(surfaceCol)
        const t = Qt.color(tintCol)
        const ratio = Math.max(0.0, Math.min(1.0, 1.0 - tintAmount))
        return Qt.rgba(ratio * s.r + (1.0 - ratio) * t.r, ratio * s.g + (1.0 - ratio) * t.g, ratio * s.b + (1.0 - ratio) * t.b, isNaN(s.a) ? 1.0 : s.a)
    }

    // Derives per-card tonal tokens { bg, cont, on, acc, accOn, row, well, hueType, variant }
    // from a hueType ("primary", "secondary", "tertiary") and variant index (0, 1, 2)
    function deriveTone(hueType: string, variant: int): var {
        let baseCont, baseOn, baseAcc, baseAccOn
        if (hueType === "secondary") {
            baseCont = Theming.secondaryContainer
            baseOn = Theming.secondaryContainerOn
            baseAcc = Theming.secondary
            baseAccOn = Theming.secondaryOn
        } else if (hueType === "tertiary") {
            baseCont = Theming.tertiaryContainer
            baseOn = Theming.tertiaryContainerOn
            baseAcc = Theming.tertiary
            baseAccOn = Theming.tertiaryOn
        } else { // "primary"
            baseCont = Theming.primaryContainer
            baseOn = Theming.primaryContainerOn
            baseAcc = Theming.primary
            baseAccOn = Theming.primaryOn
        }

        const isDark = Theming.isDark
        let bg, on, acc, accOn

        if (variant === 1) {
            // Variant 1: Vibrant & warm-shifted (higher saturation, subtle warm hue nudge)
            const deltaH = 0.008
            const multS = 1.12
            const multL = isDark ? 1.04 : 0.97
            bg = adjustHsl(baseCont, deltaH, multS, multL)
            on = adjustHsl(baseOn, deltaH, 1.0, 1.0)
            acc = adjustHsl(baseAcc, deltaH, 1.07, isDark ? 1.02 : 0.98)
            accOn = adjustHsl(baseAccOn, deltaH, 1.0, 1.0)
        } else if (variant === 2) {
            // Variant 2: Deep & cool-shifted (rich tone, subtle cool hue nudge)
            const deltaH = -0.008
            const multS = isDark ? 0.98 : 1.06
            const multL = isDark ? 0.95 : 0.96
            bg = adjustHsl(baseCont, deltaH, multS, multL)
            on = adjustHsl(baseOn, deltaH, 1.0, 1.0)
            acc = adjustHsl(baseAcc, deltaH, 1.04, isDark ? 0.98 : 1.02)
            accOn = adjustHsl(baseAccOn, deltaH, 1.0, 1.0)
        } else {
            // Variant 0: Canonical M3 role derivation
            bg = baseCont
            on = baseOn
            acc = baseAcc
            accOn = baseAccOn
        }

        // Tinted surface containers for lowest container, rows (normal container), and items on top
        const surfaceCont = tintSurface(Theming.surfaceContainer, bg, 0.22)
        const surfaceContLow = tintSurface(Theming.surfaceContainerLow, bg, 0.28)
        const surfaceContHigh = tintSurface(Theming.surfaceContainerHigh, bg, 0.22)
        const surfaceContHighest = tintSurface(Theming.surfaceContainerHighest, bg, 0.22)

        return {
            bg: bg,
            cont: bg,
            on: on,
            onVariant: Theming.surfaceVariantOn,
            acc: acc,
            accOn: accOn,
            surfaceCont: surfaceCont,
            surfaceContLow: surfaceContLow,
            surfaceContHigh: surfaceContHigh,
            surfaceContHighest: surfaceContHighest,
            row: Theming.withAlpha(surfaceCont, MatusConfig.appearance.layerTransparency),
            well: Theming.withAlpha(surfaceContHigh, MatusConfig.appearance.layerTransparency),
            frame: Theming.withAlpha(surfaceContLow, MatusConfig.appearance.layerTransparency),
            pill: surfaceContHighest,
            pillOn: on,
            border: Theming.withAlpha(Theming.outlineVariant, 0.5),
            hueType: hueType,
            variant: variant
        }
    }

    // Resolves card tone by chapter slug ("style", "bar", ...) or hueType ("primary", "secondary", "tertiary")
    function toneFor(target: string): var {
        const ch = root.chapterBySlug(target)
        if (ch)
            return deriveTone(ch.hueType ?? "primary", ch.variant ?? 0)
        if (target === "primary" || target === "secondary" || target === "tertiary")
            return deriveTone(target, 0)
        MatusLogger.warn("Hub", "HubRegistry.toneFor: unknown chapter slug '" + target + "'")
        return deriveTone("primary", 0)
    }

    function cardTone(target: string): var {
        return toneFor(target)
    }

    // Style & Theming page components
    Component {
        id: compStyleHome

        StyleHome {}
    }

    Component {
        id: compWallpaperSettings

        WallpaperSettings {}
    }

    Component {
        id: compThemeSettings

        ThemeSettings {}
    }

    Component {
        id: compAppearanceSettings

        AppearanceSettings {}
    }

    Component {
        id: compHyprlandAppearanceSettings

        HyprlandAppearance {}
    }

    // Background Widgets page components
    Component {
        id: compBackgroundWidgetsHome

        BackgroundWidgetsHome {}
    }

    Component {
        id: compCookieClockSettings

        CookieClockSettings {}
    }

    Component {
        id: compPixelClockSettings

        PixelClockSettings {}
    }

    Component {
        id: compStackedClockSettings

        StackedClockSettings {}
    }

    Component {
        id: compSmoothClockSettings

        SmoothClockSettings {}
    }

    Component {
        id: compPosterClockSettings

        PosterClockSettings {}
    }

    Component {
        id: compShapeClockSettings

        ShapeClockSettings {}
    }

    Component {
        id: compOvalClockSettings

        OvalClockSettings {}
    }

    Component {
        id: compStackedCardClockSettings

        StackedCardClockSettings {}
    }

    Component {
        id: compWorldClockSettings

        WorldClockSettings {}
    }

    Component {
        id: compWeatherPillSettings

        WeatherPillSettings {}
    }

    Component {
        id: compWeatherCardSettings

        WeatherCardSettings {}
    }

    Component {
        id: compWeatherSunSettings

        WeatherSunSettings {}
    }

    Component {
        id: compWeatherWidgetSettings

        WeatherWidgetSettings {}
    }

    Component {
        id: compAtAGlanceSettings

        AtAGlanceSettings {}
    }

    Component {
        id: compCalendarSettings

        CalendarSettings {}
    }

    Component {
        id: compTodoSettings

        TodoSettings {}
    }

    Component {
        id: compNotesSettings

        NotesSettings {}
    }

    Component {
        id: compTimersSettings

        TimersSettings {}
    }

    Component {
        id: compResourcesSettings

        ResourcesSettings {}
    }

    Component {
        id: compExpressiveResourcesSettings

        ExpressiveResourcesSettings {}
    }

    Component {
        id: compMediaSettings

        MediaSettings {}
    }

    Component {
        id: compVisualiserSettings

        VisualiserSettings {}
    }

    Component {
        id: compImagesSettings

        ImagesSettings {}
    }

    Component {
        id: compCustomTextSettings

        CustomTextSettings {}
    }

    Component {
        id: compUserCardSettings

        UserCardSettings {}
    }

    Component {
        id: compStickerSettings

        StickerSettings {}
    }

    Component {
        id: compLyricsSettings

        LyricsSettings {}
    }

    Component {
        id: compBackgroundWidgetCategorySettings

        BackgroundWidgetCategorySettings {}
    }

    // Status Bar page components
    Component {
        id: compBarHome

        BarHome {}
    }

    Component {
        id: compBarLookSettings

        BarLookSettings {}
    }

    Component {
        id: compWidgetStylingSettings

        WidgetStylingSettings {}
    }

    Component {
        id: compIslandSettings

        IslandSettings {}
    }

    Component {
        id: compWorkspaceSettings

        WorkspaceSettings {}
    }

    Component {
        id: compTraySettings

        TraySettings {}
    }

    Component {
        id: compClockSettings

        ClockSettings {}
    }

    Component {
        id: compBarWeatherSettings

        BarWeatherSettings {}
    }

    Component {
        id: compSystemMonitorSettings

        SystemMonitorSettings {}
    }

    Component {
        id: compActiveWindowSettings

        ActiveWindowSettings {}
    }

    Component {
        id: compAudioVisualiserSettings

        AudioVisualiserSettings {}
    }

    Component {
        id: compMediaPlayerSettings

        MediaPlayerSettings {}
    }

    Component {
        id: compPowerProfileSettings

        PowerProfileSettings {}
    }

    Component {
        id: compPowerMenuSettings

        PowerMenuSettings {}
    }

    Component {
        id: compControlCenterSettings

        ControlCenterSettings {}
    }

    Component {
        id: compOsIconSettings

        OsIconSettings {}
    }

    Component {
        id: compClockToolsSettings

        ClockToolsSettings {}
    }

    Component {
        id: compDashboardSettings

        DashboardSettings {}
    }

    Component {
        id: compBarNotificationsSettings

        BarNotificationsSettings {}
    }

    Component {
        id: compTaskbarSettings

        TaskbarSettings {}
    }

    // Dock & Launcher page components
    Component {
        id: compDockHome

        DockHome {}
    }

    Component {
        id: compLauncherHome

        LauncherHome {}
    }

    // Lockscreen page components
    Component {
        id: compLockscreenHome

        LockscreenHome {}
    }

    // Services page components
    Component {
        id: compServicesHome

        ServicesHome {}
    }

    Component {
        id: compNightLightSettings

        NightLightSettings {}
    }

    Component {
        id: compIdleSettings

        IdleSettings {}
    }

    Component {
        id: compGamemodeSettings

        GamemodeSettings {}
    }

    Component {
        id: compRecordingsSettings

        RecordingsSettings {}
    }

    Component {
        id: compNotificationsSettings

        NotificationsSettings {}
    }

    Component {
        id: compSoundEffectsSettings

        SoundEffectsSettings {}
    }

    // System & Devices page components
    Component {
        id: compDevicesHome

        NetworkSettings {}
    }

    Component {
        id: compDevicesNetwork

        NetworkSettings {}
    }

    Component {
        id: compDevicesConnected

        ConnectedDevicesSettings {}
    }

    Component {
        id: compDevicesAudio

        AudioSettings {}
    }

    Component {
        id: compDevicesDisplay

        DisplaySettings {}
    }

    Component {
        id: compDevicesInput

        InputSettings {}
    }

    // Plugins page components
    Component {
        id: compPluginsHome

        WipPage {
            title: "Plugins"
        }
    }

    Component {
        id: compPluginsManager

        WipPage {
            title: "Plugin Manager"
        }
    }

    // About & Updates page components
    Component {
        id: compAboutHome

        AboutHome {}
    }
}

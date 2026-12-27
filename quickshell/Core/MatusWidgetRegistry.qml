pragma Singleton

import QtQuick
import Quickshell
import qs.Core

// Catalog of background widgets editable in edit mode: one entry per config node, size variants included
Singleton {
    id: root

    // Shared preset style options for styleable background widgets
    readonly property var widgetStyleModel: [
        {
            "text": "Wallpaper",
            "value": "wallpaper"
        },
        {
            "text": "Material",
            "value": "material"
        },
        {
            "text": "Blur",
            "value": "blur"
        }
    ]

    // Explicit M3 border color role options for global background widget borders
    readonly property var widgetBorderColorRoles: [
        {
            "role": "outlineVariant",
            "label": "Outline variant"
        },
        {
            "role": "outline",
            "label": "Outline"
        },
        {
            "role": "primary",
            "label": "Primary"
        },
        {
            "role": "secondary",
            "label": "Secondary"
        },
        {
            "role": "tertiary",
            "label": "Tertiary"
        },
        {
            "role": "surfaceOn",
            "label": "On surface"
        },
        {
            "role": "primaryContainer",
            "label": "Primary cont."
        },
        {
            "role": "surfaceContainerHighest",
            "label": "Surface high"
        }
    ]

    // Shared soft drop shadow tokens for background widgets (centered ambient elevation)
    readonly property real widgetShadowOpacity: 0.5
    readonly property real widgetShadowBlur: 36
    readonly property real widgetShadowSpread: -4
    readonly property real widgetShadowOffsetY: 0
    readonly property real widgetShadowBlurNormalized: 0.8

    // Curated material shapes offered as custom-image widgets (Images category)
    readonly property var imageShapes: [
        {
            "value": "Rounded",
            "text": "Rounded Square"
        },
        {
            "value": "Circle",
            "text": "Circle"
        },
        {
            "value": "Clover4Leaf",
            "text": "4-Leaf Clover"
        },
        {
            "value": "Diamond",
            "text": "Diamond"
        },
        {
            "value": "Cookie4Sided",
            "text": "4-Sided Cookie"
        },
        {
            "value": "Slanted",
            "text": "Slanted"
        },
        {
            "value": "Pill",
            "text": "Pill"
        },
        {
            "value": "Triangle",
            "text": "Triangle"
        },
        {
            "value": "Arrow",
            "text": "Arrow"
        },
        {
            "value": "Pentagon",
            "text": "Pentagon"
        },
        {
            "value": "Gem",
            "text": "Gem"
        },
        {
            "value": "Sunny",
            "text": "Sunny"
        },
        {
            "value": "Cookie6Sided",
            "text": "6-Sided Cookie"
        },
        {
            "value": "Cookie7Sided",
            "text": "7-Sided Cookie"
        },
        {
            "value": "Cookie9Sided",
            "text": "9-Sided Cookie"
        },
        {
            "value": "Cookie12Sided",
            "text": "12-Sided Cookie"
        },
        {
            "value": "PixelCircle",
            "text": "Pixel Circle"
        },
        {
            "value": "ClamShell",
            "text": "Clamshell"
        }
    ]

    readonly property var entries: [
        {
            id: "clock.cookie",
            name: "Cookie Clock",
            category: "Clocks",
            icon: "schedule",
            settingsRoute: "widgets/cookie-clock",
            configPath: "clock.cookie"
        },
        {
            id: "clock.pixel",
            name: "Pixel Clock",
            category: "Clocks",
            icon: "dialpad",
            settingsRoute: "widgets/pixel-clock",
            configPath: "clock.pixel"
        },
        {
            id: "clock.stacked",
            name: "Stacked Clock",
            category: "Clocks",
            icon: "view_agenda",
            settingsRoute: "widgets/stacked-clock",
            configPath: "clock.stacked"
        },
        {
            id: "clock.smooth",
            name: "Smooth Clock",
            category: "Clocks",
            icon: "access_time",
            settingsRoute: "widgets/smooth-clock",
            configPath: "clock.smooth"
        },
        {
            id: "clock.poster",
            name: "Poster Clock",
            category: "Clocks",
            icon: "format_bold",
            settingsRoute: "widgets/poster-clock",
            configPath: "clock.poster"
        },
        {
            id: "clock.shape",
            name: "Shape Clock",
            category: "Clocks",
            icon: "cookie",
            settingsRoute: "widgets/shape-clock",
            configPath: "clock.shape"
        },
        {
            id: "clock.oval",
            name: "Oval Clock",
            category: "Clocks",
            icon: "radio_button_unchecked",
            settingsRoute: "widgets/oval-clock",
            configPath: "clock.oval"
        },
        {
            id: "clock.stackedCard",
            name: "Stacked Card Clock",
            category: "Clocks",
            icon: "splitscreen",
            settingsRoute: "widgets/stacked-card-clock",
            configPath: "clock.stackedCard"
        },
        {
            id: "clock.world",
            name: "World Clock",
            category: "Clocks",
            icon: "public",
            settingsRoute: "widgets/world-clock",
            configPath: "clock.world"
        },
        {
            id: "weather.pill",
            name: "Weather Pill",
            category: "Weather",
            icon: "cloud",
            settingsRoute: "widgets/weather-pill",
            configPath: "weather.pill"
        },
        {
            id: "weather.card.1x1",
            name: "Weather Card 1×1",
            category: "Weather",
            icon: "partly_cloudy_day",
            settingsRoute: "widgets/weather-card",
            configPath: "weather.card.v1x1"
        },
        {
            id: "weather.card.1x2",
            name: "Weather Card 1×2",
            category: "Weather",
            icon: "partly_cloudy_day",
            settingsRoute: "widgets/weather-card",
            configPath: "weather.card.v1x2"
        },
        {
            id: "weather.card.1x3",
            name: "Weather Card 1×3",
            category: "Weather",
            icon: "partly_cloudy_day",
            settingsRoute: "widgets/weather-card",
            configPath: "weather.card.v1x3"
        },
        {
            id: "weather.card.2x3",
            name: "Weather Card 2×3",
            category: "Weather",
            icon: "partly_cloudy_day",
            settingsRoute: "widgets/weather-card",
            configPath: "weather.card.v2x3"
        },
        {
            id: "weather.sun.compact",
            name: "Sun Compact",
            category: "Weather",
            icon: "wb_twilight",
            settingsRoute: "widgets/weather-sun",
            configPath: "weather.sun.compact"
        },
        {
            id: "weather.sun.times",
            name: "Sun Times",
            category: "Weather",
            icon: "wb_sunny",
            settingsRoute: "widgets/weather-sun",
            configPath: "weather.sun.times"
        },
        {
            id: "weather.sun.arc",
            name: "Sun Arc",
            category: "Weather",
            icon: "routine",
            settingsRoute: "widgets/weather-sun",
            configPath: "weather.sun.arc"
        },
        {
            id: "weather.widget.compact",
            name: "Weather Compact",
            category: "Weather",
            icon: "thermostat",
            settingsRoute: "widgets/weather-widget",
            configPath: "weather.widget.compact"
        },
        {
            id: "weather.widget.current",
            name: "Weather Current",
            category: "Weather",
            icon: "partly_cloudy_day",
            settingsRoute: "widgets/weather-widget",
            configPath: "weather.widget.current"
        },
        {
            id: "weather.widget.details",
            name: "Weather Details",
            category: "Weather",
            icon: "water_drop",
            settingsRoute: "widgets/weather-widget",
            configPath: "weather.widget.details"
        },
        {
            id: "weather.widget.forecast",
            name: "Weather Forecast",
            category: "Weather",
            icon: "calendar_month",
            settingsRoute: "widgets/weather-widget",
            configPath: "weather.widget.forecast"
        },
        {
            id: "weather.widget.hourly",
            name: "Weather Hourly",
            category: "Weather",
            icon: "schedule",
            settingsRoute: "widgets/weather-widget",
            configPath: "weather.widget.hourly"
        },
        {
            id: "calendar.1x1",
            name: "Calendar 1×1",
            category: "Calendar",
            icon: "calendar_today",
            settingsRoute: "widgets/calendar",
            configPath: "calendar.v1x1"
        },
        {
            id: "calendar.1x2",
            name: "Calendar 1×2",
            category: "Calendar",
            icon: "calendar_today",
            settingsRoute: "widgets/calendar",
            configPath: "calendar.v1x2"
        },
        {
            id: "calendar.2x2",
            name: "Calendar 2×2",
            category: "Calendar",
            icon: "calendar_today",
            settingsRoute: "widgets/calendar",
            configPath: "calendar.v2x2"
        },
        {
            id: "calendar.2x3",
            name: "Calendar 2×3",
            category: "Calendar",
            icon: "calendar_today",
            settingsRoute: "widgets/calendar",
            configPath: "calendar.v2x3"
        },
        {
            id: "media.1x1",
            name: "Media Player 1×1",
            category: "Media",
            icon: "music_note",
            settingsRoute: "widgets/media",
            configPath: "media.v1x1"
        },
        {
            id: "media.1x2",
            name: "Media Player 1×2",
            category: "Media",
            icon: "music_note",
            settingsRoute: "widgets/media",
            configPath: "media.v1x2"
        },
        {
            id: "media.2x2",
            name: "Media Player 2×2",
            category: "Media",
            icon: "music_note",
            settingsRoute: "widgets/media",
            configPath: "media.v2x2"
        },
        {
            id: "media.1x3",
            name: "Media Player 1×3",
            category: "Media",
            icon: "music_note",
            settingsRoute: "widgets/media",
            configPath: "media.v1x3"
        },
        {
            id: "media.shape",
            name: "Media Player Shape",
            category: "Media",
            icon: "music_note",
            settingsRoute: "widgets/media",
            configPath: "media.shape"
        },
        {
            id: "media.capsule",
            name: "Media Player Capsule",
            category: "Media",
            icon: "music_note",
            settingsRoute: "widgets/media",
            configPath: "media.capsule"
        },
        {
            id: "media.card",
            name: "Media Player Card",
            category: "Media",
            icon: "music_note",
            settingsRoute: "widgets/media",
            configPath: "media.card"
        },
        {
            id: "lyrics",
            name: "Lyrics",
            category: "Media",
            icon: "lyrics",
            settingsRoute: "widgets/lyrics",
            configPath: "lyrics"
        },
        {
            id: "visualiser",
            name: "Audio Visualiser",
            category: "Media",
            icon: "graphic_eq",
            settingsRoute: "widgets/visualiser",
            configPath: "visualiser"
        },
        {
            id: "todo.1x1",
            name: "Todo Checklist 1×1",
            category: "Productivity",
            icon: "checklist",
            settingsRoute: "widgets/todo",
            configPath: "todo.v1x1"
        },
        {
            id: "todo.1x2",
            name: "Todo Checklist 1×2",
            category: "Productivity",
            icon: "checklist",
            settingsRoute: "widgets/todo",
            configPath: "todo.v1x2"
        },
        {
            id: "todo.2x2",
            name: "Todo Checklist 2×2",
            category: "Productivity",
            icon: "checklist",
            settingsRoute: "widgets/todo",
            configPath: "todo.v2x2"
        },
        {
            id: "todo.2x3",
            name: "Todo Checklist 2×3",
            category: "Productivity",
            icon: "checklist",
            settingsRoute: "widgets/todo",
            configPath: "todo.v2x3"
        },
        {
            id: "notes.1x1",
            name: "Sticky Notes 1×1",
            category: "Productivity",
            icon: "description",
            settingsRoute: "widgets/notes",
            configPath: "notes.v1x1"
        },
        {
            id: "notes.1x2",
            name: "Sticky Notes 1×2",
            category: "Productivity",
            icon: "description",
            settingsRoute: "widgets/notes",
            configPath: "notes.v1x2"
        },
        {
            id: "notes.2x2",
            name: "Sticky Notes 2×2",
            category: "Productivity",
            icon: "description",
            settingsRoute: "widgets/notes",
            configPath: "notes.v2x2"
        },
        {
            id: "timers",
            name: "Productivity Timers",
            category: "Productivity",
            icon: "hourglass_bottom",
            settingsRoute: "widgets/timers",
            configPath: "timers"
        },
        {
            id: "resources",
            name: "System Resources",
            category: "System",
            icon: "memory",
            settingsRoute: "widgets/resources",
            configPath: "resources"
        },
        {
            id: "expressiveResources",
            name: "Expressive Resources",
            category: "System",
            icon: "shapes",
            settingsRoute: "widgets/expressive-resources",
            configPath: "expressiveResources"
        },
        {
            id: "atAGlance",
            name: "At a Glance",
            category: "Personal",
            icon: "dashboard",
            settingsRoute: "widgets/at-a-glance",
            configPath: "atAGlance"
        },
        {
            id: "customText",
            name: "Custom Text",
            category: "Personal",
            icon: "title",
            settingsRoute: "widgets/custom-text",
            configPath: "customText"
        },
        {
            id: "usercard.1x2",
            name: "User Card 1×2",
            category: "Personal",
            icon: "person",
            settingsRoute: "widgets/user-card",
            configPath: "usercard.v1x2"
        },
        {
            id: "usercard.2x2",
            name: "User Card 2×2",
            category: "Personal",
            icon: "person",
            settingsRoute: "widgets/user-card",
            configPath: "usercard.v2x2"
        },
        {
            id: "usercard.2x3",
            name: "User Card 2×3",
            category: "Personal",
            icon: "person",
            settingsRoute: "widgets/user-card",
            configPath: "usercard.v2x3"
        },
        {
            id: "sticker",
            name: "Stickers",
            category: "Personal",
            icon: "note",
            settingsRoute: "widgets/stickers",
            configPath: "sticker"
        },
        {
            id: "customImage",
            name: "Custom Image",
            category: "Images",
            icon: "image",
            settingsRoute: "widgets/images",
            configPath: "customImage"
        }
    ]

    function baseId(id) {
        if (!id)
            return ""
        var idx = id.indexOf(":")
        return idx >= 0 ? id.slice(0, idx) : id
    }

    function itemId(id) {
        if (!id)
            return ""
        var idx = id.indexOf(":")
        return idx >= 0 ? id.slice(idx + 1) : ""
    }

    function arrayListKey(id) {
        var b = root.baseId(id)
        if (b === "customImage")
            return "images"
        if (b === "sticker")
            return "stickers"
        return ""
    }

    function defaultArrayEntry(id, shape) {
        var b = root.baseId(id)
        if (b === "customImage") {
            return {
                id: Date.now().toString(36) + "_" + Math.floor(Math.random() * 1e6).toString(36),
                path: "",
                size: 200,
                shape: shape || "Rounded",
                cornerRadius: 24,
                x: -1,
                y: -1
            }
        }
        if (b === "sticker") {
            return {
                id: Date.now().toString(36) + "_" + Math.floor(Math.random() * 1e6).toString(36),
                path: "",
                size: 200,
                outlineWidth: 8,
                glowColor: "white",
                x: -1,
                y: -1
            }
        }
        return null
    }

    function get(id) {
        var b = root.baseId(id)
        for (var i = 0; i < root.entries.length; i++) {
            if (root.entries[i].id === b)
                return root.entries[i]
        }
        return null
    }

    function configNode(id) {
        var entry = root.get(id)
        if (!entry)
            return null
        if (entry.configPath === "visualiser")
            return MatusConfig.visualiser
        var node = MatusConfig.backgroundWidgets
        var parts = entry.configPath.split(".")
        for (var i = 0; i < parts.length; i++) {
            node = node[parts[i]]
            if (!node)
                return null
        }
        return node
    }

    function isEnabled(id) {
        var node = root.configNode(id)
        if (!node || node.enabled !== true)
            return false
        var listKey = root.arrayListKey(id)
        if (listKey !== "") {
            var list = node[listKey] || []
            var item = root.itemId(id)
            if (item !== "") {
                for (var i = 0; i < list.length; i++) {
                    if (list[i].id === item)
                        return true
                }
                return false
            }
            return list.length > 0
        }
        return true
    }

    function categories() {
        var out = []
        var seen = {}
        for (var i = 0; i < root.entries.length; i++) {
            var cat = root.entries[i].category
            if (!seen[cat]) {
                seen[cat] = true
                out.push({
                    "name": cat
                })
            }
        }
        return out
    }

    function entriesForCategory(category) {
        var out = []
        for (var i = 0; i < root.entries.length; i++) {
            if (root.entries[i].category === category && root.entries[i].id !== "customImage")
                out.push(root.entries[i])
        }
        return out
    }

    function toggle(id) {
        var node = root.configNode(id)
        if (!node)
            return
        var listKey = root.arrayListKey(id)
        if (listKey !== "") {
            var existing = node[listKey] || []
            if (existing.length === 0) {
                var seed = root.defaultArrayEntry(id)
                if (!seed)
                    return
                node[listKey] = [seed]
                node.enabled = true
                MatusLogger.log("Set", id + " added to desktop")
                return
            }
            node.enabled = !node.enabled
            MatusLogger.log("Set", id + " enabled: " + node.enabled)
            return
        }
        node.enabled = !node.enabled
        MatusLogger.log("Set", id + " enabled: " + node.enabled)
    }

    function shapeCount(shape) {
        var count = 0
        var images = MatusConfig.backgroundWidgets.customImage.images || []
        for (var i = 0; i < images.length; i++) {
            if ((images[i].shape || "Rounded") === shape)
                count++
        }
        return count
    }

    function addShapeImage(shape) {
        var node = MatusConfig.backgroundWidgets.customImage
        var seed = root.defaultArrayEntry("customImage", shape)
        if (!seed)
            return
        node.images = (node.images || []).concat([seed])
        node.enabled = true
        MatusLogger.log("Set", "Custom image added (" + shape + ")")
    }

    function normalizeWidgetStyle(style) {
        var s = style || "material"
        return s === "glass" ? "wallpaper" : s
    }

    function isExplicitBorderColorRole(role: string): bool {
        for (var i = 0; i < root.widgetBorderColorRoles.length; i++) {
            if (root.widgetBorderColorRoles[i].role === role)
                return true
        }
        return false
    }

    function resolveBorderWidth(showBorders: bool, width: real): real {
        return showBorders ? Math.max(1, Math.min(6, Math.round(width))) : 0
    }

    function resolveBorderColor(role: string, opacity: real): color {
        var r = root.isExplicitBorderColorRole(role) ? role : "primary"
        var alpha = Math.max(0.0, Math.min(1.0, opacity))
        return Theming.withAlpha(Theming.resolveShellBorderColor(r), alpha)
    }

    function widgetStyleIndex(style) {
        var s = root.normalizeWidgetStyle(style)
        for (var i = 0; i < root.widgetStyleModel.length; i++) {
            if (root.widgetStyleModel[i].value === s)
                return i
        }
        return 1
    }

    function removeAll() {
        for (var i = 0; i < root.entries.length; i++) {
            var node = root.configNode(root.entries[i].id)
            if (node)
                node.enabled = false
        }
        MatusLogger.log("Set", "Removed all background widgets")
    }
}

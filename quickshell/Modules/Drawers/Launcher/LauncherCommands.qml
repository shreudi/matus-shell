pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Modules.Drawers.Launcher.Views

// Command registry for launcher ">commands".
QtObject {
    id: root

    readonly property Component appView: AppView {}
    readonly property Component clipboardView: ClipboardView {}
    readonly property Component emojiView: EmojiView {}
    readonly property Component calculatorView: CalculatorView {}
    readonly property Component wallpaperView: WallpaperView {}
    readonly property Component schemeView: SchemeView {}
    readonly property Component coloursView: ColoursView {}

    readonly property var views: [
        {
            "name": "apps",
            "view": appView,
            "eager": true
        }
    ].concat(commands.filter(c => !!c.view).map(c => ({
                "name": c.name,
                "view": c.view,
                "eager": false
            })))

    readonly property var commands: [
        {
            "name": "clipboard",
            "description": "Browse clipboard history",
            "icon": "content_paste",
            "shape": MaterialShape.Shape.Ghostish,
            "placeholder": "Search clipboard...",
            "shorthands": ["clip", "clipboard"],
            "view": clipboardView
        },
        {
            "name": "emoji",
            "description": "Search and copy emojis",
            "icon": "mood",
            "shape": MaterialShape.Shape.Sunny,
            "placeholder": "Search emojis...",
            "shorthands": ["emoji"],
            "view": emojiView
        },
        {
            "name": "calculator",
            "description": "Evaluate math expressions",
            "icon": "calculate",
            "shape": MaterialShape.Shape.PixelCircle,
            "placeholder": "Type a math expression...",
            "shorthands": ["calc", "calculator"],
            "view": calculatorView
        },
        {
            "name": "wallpaper",
            "description": "Browse and apply wallpapers",
            "icon": "wallpaper",
            "shape": MaterialShape.Shape.Cookie4Sided,
            "placeholder": "Search wallpapers...",
            "shorthands": ["wallpaper", "wp"],
            "view": wallpaperView
        },
        {
            "name": "colours",
            "description": "Choose dynamic or custom colour palette",
            "icon": "palette",
            "shape": MaterialShape.Shape.Flower,
            "placeholder": "Search colours...",
            "shorthands": ["colours", "colors", "colour", "color"],
            "view": coloursView
        },
        {
            "name": "scheme",
            "description": "Choose a matugen colour scheme",
            "icon": "invert_colors",
            "shape": MaterialShape.Shape.Cookie12Sided,
            "placeholder": "Search schemes...",
            "shorthands": ["scheme"],
            "view": schemeView
        },
        {
            "name": "settings",
            "description": "Open the settings hub",
            "icon": "settings",
            "shape": MaterialShape.Shape.Cookie9Sided,
            "shorthands": ["settings", "config"],
            "action": () => MatusOverlays.requestOverlay("hub")
        },
        {
            "name": "dark",
            "description": "Switch theme mode to dark",
            "icon": "dark_mode",
            "shape": MaterialShape.Shape.Cookie4Sided,
            "action": () => Theming.setThemeMode("dark")
        },
        {
            "name": "light",
            "description": "Switch theme mode to light",
            "icon": "light_mode",
            "shape": MaterialShape.Shape.Sunny,
            "action": () => Theming.setThemeMode("light")
        },
        {
            "name": "smart",
            "description": "Auto theme mode from wallpaper lightness",
            "icon": "auto_mode",
            "shape": MaterialShape.Shape.SoftBurst,
            "action": () => Theming.setThemeMode("smart")
        },
        {
            "name": "random",
            "description": "Apply a random wallpaper",
            "icon": "shuffle",
            "shape": MaterialShape.Shape.Clover4Leaf,
            "shorthands": ["random", "rw"],
            "action": () => {
                const err = MatusGamemodeService.checkIpcLock("wallpaper", "Wallpaper")
                if (err !== "") {
                    MatusLogger.warn("Launcher", "Random wallpaper blocked: " + err)
                    return
                }
                const applied = MatusWallpaperService.applyRandomWallpaper()
                MatusLogger.log("Launcher", applied === "" ? "Random wallpaper: none found" : "Random wallpaper: " + applied)
            }
        }
    ]

    // Search-icon shape for modes without an active command (apps, ">browse").
    readonly property int defaultShape: MaterialShape.Shape.Cookie6Sided

    function isCommandAvailable(cmd) {
        if (!cmd)
            return false
        if (cmd.name === "scheme" && MatusConfig.theme.source !== "wallpaper")
            return false
        return true
    }

    function byName(name) {
        const cmd = commands.find(c => c.name === name) || null
        return isCommandAvailable(cmd) ? cmd : null
    }

    // Action commands are skipped so they run on Enter from suggestions.
    function matchShorthand(text) {
        if (!text || text.charAt(0) !== '>')
            return null

        for (let i = 0; i < commands.length; i++) {
            const cmd = commands[i]
            if (cmd.action || !isCommandAvailable(cmd))
                continue
            const shorthands = cmd.shorthands || [cmd.name]
            for (let j = 0; j < shorthands.length; j++) {
                const prefix = ">" + shorthands[j]
                if (text.indexOf(prefix) !== 0)
                    continue
                const nextChar = text.length > prefix.length ? text.charAt(prefix.length) : ""
                // Only switch when the prefix ends the text, hits a space, or
                // starts a math char (so ">calc" doesn't hijack ">calculator").
                const shouldSwitch = nextChar === "" || nextChar === " " || /[0-9().,+\-*/%^]/.test(nextChar)
                if (!shouldSwitch)
                    continue
                let expr = text.substring(prefix.length)
                if (expr.indexOf(" ") === 0)
                    expr = expr.substring(1)
                return {
                    "command": cmd,
                    "arg": expr
                }
            }
        }

        return null
    }
}

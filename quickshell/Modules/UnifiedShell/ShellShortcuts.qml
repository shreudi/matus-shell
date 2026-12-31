pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Services
import qs.Modules.AreaPicker.ScreenOcr as ScreenOcr
import qs.Modules.AreaPicker.ScreenRecorder
import qs.Modules.AreaPicker.ScreenSnip

Item {
    id: root

    // Suppress popouts and drawer shortcuts during edit mode or fullscreen Game Mode
    readonly property bool _popoutsDisabled: {
        if (MatusEditMode.presented)
            return true
        if (!MatusState.disableShellOnFullscreen)
            return false
        const mon = Hyprland.focusedMonitor
        return MatusHyprlandState.isMonitorFullscreen(mon)
    }

    property bool _launcherInterrupted: false

    function _toggleDrawers(fn) {
        if (root._popoutsDisabled)
            return
        const drawers = MatusOverlays.drawersContent
        if (drawers)
            fn(drawers)
    }

    GlobalShortcut {
        appid: "matushell"
        name: "themeToggle"
        description: "Toggle light/dark theme"
        onPressed: Theming.toggleTheme()
    }

    GlobalShortcut {
        appid: "matushell"
        name: "wallpaperPicker"
        description: "Toggle wallpaper picker"
        onPressed: if (!root._popoutsDisabled)
            MatusOverlays.requestOverlay("hub", "toggleWallpaperPicker")
    }

    GlobalShortcut {
        appid: "matushell"
        name: "notificationView"
        description: "Toggle notification view"
        onPressed: if (!root._popoutsDisabled)
            MatusOverlays.requestOverlay("notifications")
    }

    GlobalShortcut {
        appid: "matushell"
        name: "sidebar"
        description: "Toggle sidebar"
        onPressed: if (!root._popoutsDisabled)
            MatusOverlays.requestOverlay("sidebar", "toggleToPage", [0])
    }

    GlobalShortcut {
        appid: "matushell"
        name: "controlCenter"
        description: "Toggle control center"
        onPressed: if (!root._popoutsDisabled)
            MatusOverlays.requestOverlay("controlCenter")
    }

    GlobalShortcut {
        appid: "matushell"
        name: "editModeToggle"
        description: "Toggle background widget edit mode"
        onPressed: MatusEditMode.toggleEditMode()
    }

    GlobalShortcut {
        appid: "matushell"
        name: "powerMenu"
        description: "Toggle power menu"
        onPressed: if (!MatusEditMode.presented)
            MatusOverlays.requestOverlay("powerMenu")
    }

    GlobalShortcut {
        appid: "matushell"
        name: "mediaPlayer"
        description: "Toggle media player"
        onPressed: {
            if (root._popoutsDisabled)
                return
            if (MatusConfig.bar.widgets.mediaPlayer.clickAction === "dashboard")
                MatusOverlays.requestOverlay("dashboard", "toggleWithView", ["music", null])
            else
                MatusOverlays.requestOverlay("mediaPlayer")
        }
    }

    GlobalShortcut {
        appid: "matushell"
        name: "systemMonitor"
        description: "Toggle system monitor popout"
        onPressed: if (!root._popoutsDisabled)
            MatusOverlays.requestOverlay("systemMonitor")
    }

    GlobalShortcut {
        appid: "matushell"
        name: "overview"
        description: "Toggle workspace overview"
        onPressed: if (!root._popoutsDisabled)
            MatusOverlays.toggleOverview()
    }

    GlobalShortcut {
        appid: "matushell"
        name: "colorPicker"
        description: "Pick a screen color"
        onPressed: MatusOverlays.pickColor()
    }

    GlobalShortcut {
        appid: "matushell"
        name: "captureText"
        description: "Capture text from screen (OCR)"
        onPressed: MatusOverlays.ocrRequested(ScreenOcr.ScreenOcr.Mode.Region)
    }

    GlobalShortcut {
        appid: "matushell"
        name: "screenshotRegion"
        description: "Open the screen snipper (region mode)"
        onPressed: MatusOverlays.snipRequested(ScreenSnip.Mode.Region)
    }

    GlobalShortcut {
        appid: "matushell"
        name: "screenshotFullscreen"
        description: "Open the screen snipper (fullscreen mode)"
        onPressed: MatusOverlays.snipRequested(ScreenSnip.Mode.Fullscreen)
    }

    GlobalShortcut {
        appid: "matushell"
        name: "screenshotFullscreenNow"
        description: "Take an immediate fullscreen screenshot"
        onPressed: MatusOverlays.snipRequested(ScreenSnip.Mode.FullscreenNow)
    }

    GlobalShortcut {
        appid: "matushell"
        name: "recordRegion"
        description: "Open the screen recorder (region mode)"
        onPressed: MatusOverlays.recordRequested(ScreenRecorder.Mode.Region)
    }

    GlobalShortcut {
        appid: "matushell"
        name: "recordFullscreen"
        description: "Open the screen recorder (fullscreen mode)"
        onPressed: MatusOverlays.recordRequested(ScreenRecorder.Mode.Fullscreen)
    }

    GlobalShortcut {
        appid: "matushell"
        name: "recordFullscreenNow"
        description: "Start or stop immediate fullscreen recording"
        onPressed: MatusOverlays.recordFullscreenNow()
    }

    GlobalShortcut {
        appid: "matushell"
        name: "hub"
        description: "Toggle settings hub"
        onPressed: if (!root._popoutsDisabled)
            MatusOverlays.requestOverlay("hub")
    }

    GlobalShortcut {
        appid: "matushell"
        name: "toggleGamemode"
        description: "Toggle Game Mode"
        onPressed: MatusGamemodeService.toggle()
    }

    GlobalShortcut {
        appid: "matushell"
        name: "launcher"
        description: "Toggle app launcher"
        onPressed: root._launcherInterrupted = false
        onReleased: {
            if (!root._launcherInterrupted && !root._popoutsDisabled)
                root._toggleDrawers(drawers => drawers.toggleLauncher())
            root._launcherInterrupted = false
        }
    }

    GlobalShortcut {
        appid: "matushell"
        name: "launcherInterrupt"
        description: "Interrupt launcher keybind"
        onPressed: root._launcherInterrupted = true
    }

    GlobalShortcut {
        appid: "matushell"
        name: "clipboard"
        description: "Toggle clipboard manager"
        onPressed: root._toggleDrawers(drawers => drawers.toggleCommand("clipboard"))
    }

    GlobalShortcut {
        appid: "matushell"
        name: "calculator"
        description: "Toggle calculator"
        onPressed: root._toggleDrawers(drawers => drawers.toggleCommand("calculator"))
    }

    GlobalShortcut {
        appid: "matushell"
        name: "emoji"
        description: "Toggle emoji picker"
        onPressed: root._toggleDrawers(drawers => drawers.toggleCommand("emoji"))
    }

    GlobalShortcut {
        appid: "matushell"
        name: "wallpaperCarousel"
        description: "Toggle wallpaper carousel"
        onPressed: root._toggleDrawers(drawers => drawers.toggleCommand("wallpaper"))
    }
}

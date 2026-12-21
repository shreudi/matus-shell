pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    title: "Game Mode Settings"
    isSubPage: true

    // Master Status
    HubSectionHeader {
        first: true
        text: "Status"
    }

    // Note: Preferences only apply on the next Game Mode run, so they are locked while active
    MatusToggleRow {
        iconName: "sports_esports"
        title: "Game Mode Active"
        subtitle: MatusGamemodeService.active ? "Active (turn off Game Mode to edit preferences below)" : "Disabled"
        active: MatusGamemodeService.active
        checked: MatusGamemodeService.active
        onToggled: {
            MatusGamemodeService.toggle()
            MatusLogger.log("Set", "Game Mode " + (MatusGamemodeService.active ? "enabled" : "disabled"))
        }
    }

    // Shell Overrides Section
    HubSectionHeader {
        text: MatusGamemodeService.active ? "Shell Overrides (Locked)" : "Shell Overrides"
    }

    MatusToggleRow {
        configKey: "services.gamemode.dnd"
        iconName: "notifications_paused"
        title: "Do Not Disturb"
        subtitle: MatusConfig.services.gamemode.dnd ? "Silence notification popups during Game Mode" : "Disabled"
        active: MatusConfig.services.gamemode.dnd
        checked: MatusConfig.services.gamemode.dnd
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.keepAwake"
        iconName: "coffee"
        title: "Keep Awake"
        subtitle: MatusConfig.services.gamemode.keepAwake ? "Inhibit screen lock, sleep, and suspend during Game Mode" : "Disabled"
        active: MatusConfig.services.gamemode.keepAwake
        checked: MatusConfig.services.gamemode.keepAwake
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.muteSoundEffects"
        iconName: "volume_off"
        title: "Mute sound effects"
        subtitle: MatusConfig.services.gamemode.muteSoundEffects ? "Silence shell UI and system sound effects during Game Mode" : "Disabled"
        active: MatusConfig.services.gamemode.muteSoundEffects
        checked: MatusConfig.services.gamemode.muteSoundEffects
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.cavaDisable"
        iconName: "graphic_eq"
        title: "Disable CAVA"
        subtitle: MatusConfig.services.gamemode.cavaDisable ? "Shut down visualisers and audio capture process to free CPU" : "Disabled"
        active: MatusConfig.services.gamemode.cavaDisable
        checked: MatusConfig.services.gamemode.cavaDisable
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.wallpaperDisable"
        iconName: "wallpaper"
        title: "Disable Wallpaper"
        subtitle: MatusConfig.services.gamemode.wallpaperDisable ? "Unload wallpaper to free memory and GPU resources" : "Disabled"
        active: MatusConfig.services.gamemode.wallpaperDisable
        checked: MatusConfig.services.gamemode.wallpaperDisable
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.disableWindowBlur"
        iconName: "blur_off"
        title: "Disable Window Blur"
        subtitle: MatusConfig.services.gamemode.disableWindowBlur ? "Turn off wallpaper frost and window blur during Game Mode" : "Disabled"
        active: MatusConfig.services.gamemode.disableWindowBlur
        checked: MatusConfig.services.gamemode.disableWindowBlur
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.disableShellOnFullscreen"
        iconName: "fullscreen"
        title: "Disable Shell on Fullscreen"
        // Independent — but Direct Scanout depends on it
        subtitle: MatusConfig.services.gamemode.disableShellOnFullscreen ? "Hide the bar, dock, and popouts while a window is fullscreen" : "Disabled"
        active: MatusConfig.services.gamemode.disableShellOnFullscreen
        checked: MatusConfig.services.gamemode.disableShellOnFullscreen
        enabled: !MatusGamemodeService.active
    }

    // Hyprland Performance Overrides Section
    HubSectionHeader {
        text: MatusGamemodeService.active ? "Hyprland Performance Overrides (Locked)" : "Hyprland Performance Overrides"
    }

    MatusToggleRow {
        configKey: "services.gamemode.hyprDirectScanout"
        iconName: "desktop_windows"
        title: "Direct Scanout"
        // Gated: needs both dependencies on
        subtitle: {
            var missing = []
            if (!MatusConfig.services.gamemode.hyprHwCursor)
                missing.push("Hardware Cursor")
            if (!MatusConfig.services.gamemode.disableShellOnFullscreen)
                missing.push("Disable Shell on Fullscreen")
            if (missing.length > 0)
                return "Requires " + missing.join(" and ") + " — enable " + (missing.length > 1 ? "them" : "it") + " first"
            return MatusConfig.services.gamemode.hyprDirectScanout ? "Bypass compositor to scan out fullscreen buffers directly" : "Disabled"
        }
        active: MatusConfig.services.gamemode.hyprDirectScanout
        checked: MatusConfig.services.gamemode.hyprDirectScanout
        enabled: !MatusGamemodeService.active && MatusConfig.services.gamemode.hyprHwCursor && MatusConfig.services.gamemode.disableShellOnFullscreen
    }

    MatusToggleRow {
        configKey: "services.gamemode.hyprHwCursor"
        iconName: "mouse"
        title: "Hardware Cursor"
        // Fully independent — only gates Direct Scanout when turned off
        subtitle: MatusConfig.services.gamemode.hyprHwCursor ? "Render the cursor on a hardware plane for lower latency" : "Disabled"
        active: MatusConfig.services.gamemode.hyprHwCursor
        checked: MatusConfig.services.gamemode.hyprHwCursor
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.hyprTearing"
        iconName: "speed"
        title: "Allow Tearing"
        subtitle: MatusConfig.services.gamemode.hyprTearing ? "Enable asynchronous page flipping for lowest input latency" : "Disabled"
        active: MatusConfig.services.gamemode.hyprTearing
        checked: MatusConfig.services.gamemode.hyprTearing
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.hyprAnimations"
        iconName: "animation"
        title: "Disable Animations"
        subtitle: MatusConfig.services.gamemode.hyprAnimations ? "Turn off Hyprland window and layer animations" : "Disabled"
        active: MatusConfig.services.gamemode.hyprAnimations
        checked: MatusConfig.services.gamemode.hyprAnimations
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.hyprBlur"
        iconName: "blur_off"
        title: "Disable Blur"
        subtitle: MatusConfig.services.gamemode.hyprBlur ? "Turn off Hyprland background and window blur" : "Disabled"
        active: MatusConfig.services.gamemode.hyprBlur
        checked: MatusConfig.services.gamemode.hyprBlur
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.hyprShadows"
        iconName: "ev_shadow_minus"
        title: "Disable Shadows"
        subtitle: MatusConfig.services.gamemode.hyprShadows ? "Turn off drop shadows on windows" : "Disabled"
        active: MatusConfig.services.gamemode.hyprShadows
        checked: MatusConfig.services.gamemode.hyprShadows
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.hyprOpaque"
        iconName: "shadow"
        title: "Force Opaque Windows"
        subtitle: MatusConfig.services.gamemode.hyprOpaque ? "Disable window transparency for full opacity rendering" : "Disabled"
        active: MatusConfig.services.gamemode.hyprOpaque
        checked: MatusConfig.services.gamemode.hyprOpaque
        enabled: !MatusGamemodeService.active
    }

    MatusToggleRow {
        configKey: "services.gamemode.hyprGapsRounding"
        iconName: "crop_square"
        title: "Disable Gaps & Rounding"
        subtitle: MatusConfig.services.gamemode.hyprGapsRounding ? "Zero window rounding and workspace gaps" : "Disabled"
        active: MatusConfig.services.gamemode.hyprGapsRounding
        checked: MatusConfig.services.gamemode.hyprGapsRounding
        enabled: !MatusGamemodeService.active
    }
}

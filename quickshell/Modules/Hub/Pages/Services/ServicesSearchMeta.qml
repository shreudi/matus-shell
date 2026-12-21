pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Singleton {
    id: root

    // Search metadata for the Services chapter — colocated with the pages it describes.
    readonly property var entries: [
        {
            route: "services/night-light",
            section: "SYSTEM SERVICES",
            title: "Night Light Settings",
            subtitle: "Configure night temperature, day temperature, and scheduled starts",
            keywords: "night light settings temperature schedule warmth blue",
            controlType: "nav",
            iconName: "bedtime"
        },
        {
            route: "services/idle",
            section: "SYSTEM SERVICES",
            title: "Idle Settings",
            subtitle: "Configure auto lock timer, screen off timeout, and auto suspend settings",
            keywords: "idle settings lock screen off suspend timeout sleep",
            controlType: "nav",
            iconName: "schedule"
        },
        {
            route: "services/gamemode",
            section: "SYSTEM SERVICES",
            title: "Game Mode Settings",
            subtitle: "Configure shell features, direct scanout, and Hyprland performance overrides",
            keywords: "game mode settings performance hyprland overrides gaming",
            controlType: "nav",
            iconName: "sports_esports"
        },
        {
            route: "services/recordings",
            section: "SYSTEM SERVICES",
            title: "Recording Settings",
            subtitle: "Configure recording framerate, quality, and encoder preset",
            keywords: "recording settings framerate quality encoder screencast fps",
            controlType: "nav",
            iconName: "videocam"
        },
        {
            route: "services/notifications",
            section: "NOTIFICATIONS & OSD",
            title: "Notification Settings",
            subtitle: "Popup position, do not disturb, and fullscreen behavior",
            keywords: "notification settings popup position dnd",
            controlType: "nav",
            iconName: "notifications"
        },
        {
            route: "services/sound-effects",
            section: "SYSTEM SERVICES",
            title: "Sound Effects",
            subtitle: "Configure UI feedback, system event sounds, and volume levels",
            keywords: "sound effects audio volume ui click toggle tick lock battery",
            controlType: "nav",
            iconName: "volume_up"
        },
        {
            route: "services",
            section: "NOTIFICATIONS & OSD",
            title: "Show OSD in fullscreen",
            subtitle: "OSD appears in fullscreen",
            keywords: "osd fullscreen show volume brightness overlay",
            controlType: "toggle",
            iconName: "fullscreen",
            configKey: "appearance.osdFullscreenPopups"
        },
        {
            route: "services/night-light",
            section: "STATUS",
            title: "Night Light",
            subtitle: "Reduce blue light to ease eye strain",
            keywords: "night light enabled blue warm gammastep eye strain",
            controlType: "nav",
            iconName: "bedtime"
        },
        {
            route: "services/night-light",
            section: "STATUS",
            title: "Enable Now",
            subtitle: "Apply night temperature now",
            keywords: "night light enable now override schedule",
            controlType: "nav"
        },
        {
            route: "services/night-light",
            section: "TEMPERATURE",
            title: "Night Temperature",
            subtitle: "Target warmth in Kelvin at night",
            keywords: "night temperature kelvin warm night light",
            controlType: "nav"
        },
        {
            route: "services/night-light",
            section: "TEMPERATURE",
            title: "Day Temperature",
            subtitle: "Target warmth in Kelvin at day",
            keywords: "day temperature kelvin neutral night light",
            controlType: "nav"
        },
        {
            route: "services/night-light",
            section: "SCHEDULE",
            title: "Automatic Schedule",
            subtitle: "Sunset & sunrise from weather",
            keywords: "night light schedule automatic sunset sunrise",
            controlType: "nav"
        },
        {
            route: "services/night-light",
            section: "SCHEDULE",
            title: "Night Starts At",
            subtitle: "Manual night start time",
            keywords: "night light start time schedule manual",
            controlType: "nav"
        },
        {
            route: "services/night-light",
            section: "SCHEDULE",
            title: "Day Starts At",
            subtitle: "Manual day start time",
            keywords: "day light start time schedule manual",
            controlType: "nav"
        },
        {
            route: "services/idle",
            section: "LOCK SETTINGS",
            title: "Auto Lock",
            subtitle: "Lock screen automatically when idle",
            keywords: "idle lock enabled timeout automatic",
            controlType: "toggle",
            iconName: "lock",
            configKey: "services.idle.lockEnabled"
        },
        {
            route: "services/idle",
            section: "LOCK SETTINGS",
            title: "Lock Timeout",
            subtitle: "Seconds of inactivity before locking",
            keywords: "idle lock timeout seconds inactivity",
            controlType: "stepper",
            iconName: "schedule",
            configKey: "services.idle.lockTimeout",
            defaultValue: 180,
            from: 10,
            to: 3600,
            step: 10,
            suffix: "s"
        },
        {
            route: "services/idle",
            section: "LOCK SETTINGS",
            title: "Lock Before Sleep",
            subtitle: "Locks screen on suspend and screen off",
            keywords: "idle lock before sleep suspend screen off",
            controlType: "toggle",
            iconName: "lock_clock",
            configKey: "services.idle.lockBeforeSleep"
        },
        {
            route: "services/idle",
            section: "SCREEN OFF SETTINGS",
            title: "Screen Off",
            subtitle: "Turn the screen off automatically when idle",
            keywords: "idle screen off enabled display blank",
            controlType: "toggle",
            iconName: "bedtime",
            configKey: "services.idle.screenOffEnabled"
        },
        {
            route: "services/idle",
            section: "SCREEN OFF SETTINGS",
            title: "Screen Off Timeout",
            subtitle: "Seconds of inactivity before screen off",
            keywords: "idle screen off timeout seconds blank",
            controlType: "stepper",
            iconName: "schedule",
            configKey: "services.idle.screenOffTimeout",
            defaultValue: 300,
            from: 10,
            to: 3600,
            step: 10,
            suffix: "s"
        },
        {
            route: "services/idle",
            section: "SUSPEND SETTINGS",
            title: "Auto Suspend",
            subtitle: "Suspend the system automatically when idle",
            keywords: "idle suspend enabled sleep power",
            controlType: "toggle",
            iconName: "power_settings_new",
            configKey: "services.idle.suspendEnabled"
        },
        {
            route: "services/idle",
            section: "SUSPEND SETTINGS",
            title: "Suspend Timeout",
            subtitle: "Seconds of inactivity before suspend",
            keywords: "idle suspend timeout seconds sleep",
            controlType: "stepper",
            iconName: "schedule",
            configKey: "services.idle.suspendTimeout",
            defaultValue: 600,
            from: 10,
            to: 3600,
            step: 10,
            suffix: "s"
        },
        {
            route: "services/gamemode",
            section: "GAME MODE",
            title: "Game Mode Active",
            subtitle: "Performance mode with shell and Hyprland overrides",
            keywords: "game mode active toggle performance gaming",
            controlType: "nav"
        },
        {
            route: "services/gamemode",
            section: "SHELL OVERRIDES",
            title: "Do Not Disturb",
            subtitle: "Silence notification popups during Game Mode",
            keywords: "game mode dnd do not disturb notifications silence",
            controlType: "toggle",
            iconName: "notifications_paused",
            configKey: "services.gamemode.dnd"
        },
        {
            route: "services/gamemode",
            section: "SHELL OVERRIDES",
            title: "Keep Awake",
            subtitle: "Inhibit screen lock, sleep, and suspend during Game Mode",
            keywords: "game mode keep awake inhibit sleep lock suspend",
            controlType: "toggle",
            iconName: "coffee",
            configKey: "services.gamemode.keepAwake"
        },
        {
            route: "services/gamemode",
            section: "SHELL OVERRIDES",
            title: "Mute sound effects",
            subtitle: "Silence shell UI and system sound effects during Game Mode",
            keywords: "game mode mute sound effects audio silence",
            controlType: "toggle",
            iconName: "volume_off",
            configKey: "services.gamemode.muteSoundEffects"
        },
        {
            route: "services/gamemode",
            section: "SHELL OVERRIDES",
            title: "Disable CAVA",
            subtitle: "Shut down visualisers and audio capture process to free CPU",
            keywords: "game mode cava disable visualiser cpu audio",
            controlType: "toggle",
            iconName: "graphic_eq",
            configKey: "services.gamemode.cavaDisable"
        },
        {
            route: "services/gamemode",
            section: "SHELL OVERRIDES",
            title: "Disable Wallpaper",
            subtitle: "Unload wallpaper to free memory and GPU resources",
            keywords: "game mode wallpaper disable unload memory gpu",
            controlType: "toggle",
            iconName: "wallpaper",
            configKey: "services.gamemode.wallpaperDisable"
        },
        {
            route: "services/gamemode",
            section: "SHELL OVERRIDES",
            title: "Disable Window Blur",
            subtitle: "Turn off wallpaper frost and window blur during Game Mode",
            keywords: "game mode window blur frost disable wallpaper",
            controlType: "toggle",
            iconName: "blur_off",
            configKey: "services.gamemode.disableWindowBlur"
        },
        {
            route: "services/gamemode",
            section: "SHELL OVERRIDES",
            title: "Disable Shell on Fullscreen",
            subtitle: "Hide the bar, dock, and popouts while a window is fullscreen",
            keywords: "game mode shell disable fullscreen bar dock",
            controlType: "toggle",
            iconName: "fullscreen",
            configKey: "services.gamemode.disableShellOnFullscreen"
        },
        {
            route: "services/gamemode",
            section: "HYPRLAND PERFORMANCE OVERRIDES",
            title: "Direct Scanout",
            subtitle: "Bypass compositor to scan out fullscreen buffers directly",
            keywords: "game mode direct scanout bypass compositor buffers",
            controlType: "toggle",
            iconName: "desktop_windows",
            configKey: "services.gamemode.hyprDirectScanout"
        },
        {
            route: "services/gamemode",
            section: "HYPRLAND PERFORMANCE OVERRIDES",
            title: "Hardware Cursor",
            subtitle: "Render the cursor on a hardware plane for lower latency",
            keywords: "game mode hardware cursor plane latency",
            controlType: "toggle",
            iconName: "mouse",
            configKey: "services.gamemode.hyprHwCursor"
        },
        {
            route: "services/gamemode",
            section: "HYPRLAND PERFORMANCE OVERRIDES",
            title: "Allow Tearing",
            subtitle: "Enable asynchronous page flipping for lowest input latency",
            keywords: "game mode tearing async page flip latency vsync",
            controlType: "toggle",
            iconName: "speed",
            configKey: "services.gamemode.hyprTearing"
        },
        {
            route: "services/gamemode",
            section: "HYPRLAND PERFORMANCE OVERRIDES",
            title: "Disable Animations",
            subtitle: "Turn off Hyprland window and layer animations",
            keywords: "game mode animations disable hyprland windows",
            controlType: "toggle",
            iconName: "animation",
            configKey: "services.gamemode.hyprAnimations"
        },
        {
            route: "services/gamemode",
            section: "HYPRLAND PERFORMANCE OVERRIDES",
            title: "Disable Blur",
            subtitle: "Turn off Hyprland background and window blur",
            keywords: "game mode blur disable hyprland",
            controlType: "toggle",
            iconName: "blur_off",
            configKey: "services.gamemode.hyprBlur"
        },
        {
            route: "services/gamemode",
            section: "HYPRLAND PERFORMANCE OVERRIDES",
            title: "Disable Shadows",
            subtitle: "Turn off drop shadows on windows",
            keywords: "game mode shadows disable hyprland drop",
            controlType: "toggle",
            iconName: "ev_shadow_minus",
            configKey: "services.gamemode.hyprShadows"
        },
        {
            route: "services/gamemode",
            section: "HYPRLAND PERFORMANCE OVERRIDES",
            title: "Force Opaque Windows",
            subtitle: "Disable window transparency for full opacity rendering",
            keywords: "game mode opaque windows force transparency",
            controlType: "toggle",
            iconName: "shadow",
            configKey: "services.gamemode.hyprOpaque"
        },
        {
            route: "services/gamemode",
            section: "HYPRLAND PERFORMANCE OVERRIDES",
            title: "Disable Gaps & Rounding",
            subtitle: "Zero window rounding and workspace gaps",
            keywords: "game mode gaps rounding disable hyprland",
            controlType: "toggle",
            iconName: "crop_square",
            configKey: "services.gamemode.hyprGapsRounding"
        },
        {
            route: "services/recordings",
            section: "CAPTURE",
            title: "Framerate",
            subtitle: "Frames per second of new recordings",
            keywords: "recording framerate fps capture video",
            controlType: "option",
            iconName: "animation",
            configKey: "services.recording.fps",
            options: [30, 60, 90, 120, 0]
        },
        {
            route: "services/recordings",
            section: "CAPTURE",
            title: "Quality",
            subtitle: "Constant-quality preset, ignored when a bitrate is set",
            keywords: "recording quality preset medium high ultra",
            controlType: "option",
            iconName: "high_quality",
            configKey: "services.recording.quality",
            options: ["medium", "high", "very_high", "ultra"]
        },
        {
            route: "services/recordings",
            section: "ENCODING",
            title: "Bitrate",
            subtitle: "Auto (follows gsr quality preset) when zero",
            keywords: "recording bitrate mbps encoding gsr",
            controlType: "stepper",
            iconName: "speed",
            configKey: "services.recording.bitrate",
            defaultValue: 0,
            from: 0,
            to: 200,
            step: 10,
            suffix: " Mbps"
        },
        {
            route: "services/recordings",
            section: "ENCODING",
            title: "Encoder preset",
            subtitle: "Performance encodes faster, Quality compresses better",
            keywords: "recording encoder preset performance quality tune",
            controlType: "option",
            iconName: "tune",
            configKey: "services.recording.tune",
            options: ["performance", "quality"]
        },
        {
            route: "services/notifications",
            section: "SETTINGS",
            title: "Popup position",
            subtitle: "Screen corner where notification popups stack",
            keywords: "notification popup position corner top bottom left right",
            controlType: "option",
            iconName: "notifications",
            configKey: "appearance.notifPosition",
            options: ["top-left", "top-right", "bottom-left", "bottom-right"]
        },
        {
            route: "services/notifications",
            section: "SETTINGS",
            title: "Show in fullscreen",
            subtitle: "Popups appear in fullscreen",
            keywords: "notification fullscreen show popups",
            controlType: "toggle",
            iconName: "fullscreen",
            configKey: "appearance.notifFullscreenPopups"
        },
        {
            route: "services/notifications",
            section: "SETTINGS",
            title: "Do Not Disturb",
            subtitle: "Popups silenced (notifications still saved in history)",
            keywords: "dnd do not disturb notifications silence mute",
            controlType: "nav"
        },
        {
            route: "services/notifications",
            section: "SETTINGS",
            title: "Always show critical",
            subtitle: "Critical popups bypass DND and fullscreen",
            keywords: "notification critical bypass dnd urgent",
            controlType: "toggle",
            iconName: "priority",
            configKey: "appearance.showCriticalAlways"
        },
        {
            route: "services/sound-effects",
            section: "SOUND EFFECTS",
            title: "System sound effects",
            subtitle: "Play feedback sounds for UI and system events",
            keywords: "sound effects enabled mute master audio",
            controlType: "toggle",
            iconName: "volume_up",
            configKey: "services.sound.enabled"
        },
        {
            route: "services/sound-effects",
            section: "VOLUME",
            title: "UI & System Effects Volume",
            subtitle: "Buttons, lockscreen, battery, and capture sounds",
            keywords: "sound effects ui system volume level",
            controlType: "slider",
            iconName: "tune",
            configKey: "services.sound.uiVolume",
            from: 0,
            to: 100,
            unit: "%",
            defaultValue: 50,
            updateOnRelease: true
        },
        {
            route: "services/sound-effects",
            section: "VOLUME",
            title: "Alerts & Timers Volume",
            subtitle: "Timers, alarms, and notification chimes",
            keywords: "sound effects alerts timers alarms notifications volume",
            controlType: "slider",
            iconName: "notifications_active",
            configKey: "services.sound.alertsVolume",
            from: 0,
            to: 100,
            unit: "%",
            defaultValue: 75,
            updateOnRelease: true
        },
        {
            route: "services/sound-effects",
            section: "CATEGORIES",
            title: "UI Interactions",
            subtitle: "Play subtle clicks, toggles, and slider ticks",
            keywords: "sound effects ui interactions click toggle tick slider button",
            controlType: "toggle",
            iconName: "touch_app",
            configKey: "services.sound.uiInteractions"
        },
        {
            route: "services/sound-effects",
            section: "CATEGORIES",
            title: "Panels & Overlays",
            subtitle: "Play subtle transition sounds when opening or closing panels",
            keywords: "sound effects panels overlays drawer popout launcher hub swoosh",
            controlType: "toggle",
            iconName: "layers",
            configKey: "services.sound.panels"
        },
        {
            route: "services/sound-effects",
            section: "CATEGORIES",
            title: "Lock & Unlock",
            subtitle: "Play sounds when locking or unlocking the session",
            keywords: "sound effects lock unlock lockscreen session",
            controlType: "toggle",
            iconName: "lock",
            configKey: "services.sound.lockUnlock"
        },
        {
            route: "services/sound-effects",
            section: "CATEGORIES",
            title: "Power & Battery",
            subtitle: "Play sounds for charger plug/unplug and low battery",
            keywords: "sound effects power battery charging unplug low",
            controlType: "toggle",
            iconName: "battery_charging_full",
            configKey: "services.sound.powerBattery"
        },
        {
            route: "services/sound-effects",
            section: "CATEGORIES",
            title: "Capture & Recording",
            subtitle: "Play sounds for screenshots, color picker, and screen recording",
            keywords: "sound effects capture screenshot recording color picker",
            controlType: "toggle",
            iconName: "photo_camera",
            configKey: "services.sound.captureRecording"
        },
        {
            route: "services/sound-effects",
            section: "CATEGORIES",
            title: "Timers & Alarms",
            subtitle: "Play sounds when timers, pomodoros, or alarms finish",
            keywords: "sound effects timers alarms pomodoro complete",
            controlType: "toggle",
            iconName: "alarm",
            configKey: "services.sound.timersAlarms"
        },
        {
            route: "services/sound-effects",
            section: "CATEGORIES",
            title: "Notifications",
            subtitle: "Play a chime on incoming notifications (muted during DND)",
            keywords: "sound effects notifications chime dnd",
            controlType: "toggle",
            iconName: "notifications",
            configKey: "services.sound.notifications"
        },
        {
            route: "services",
            section: "CLOCK",
            title: "Clock format",
            subtitle: "24-hour or 12-hour bar clock",
            keywords: "clock format 24 hour 12 am pm",
            controlType: "option",
            iconName: "schedule",
            configKey: "services.clock.format",
            options: ["hh:mm", "h:mm ap", "h:mm AP"]
        },
        {
            route: "services",
            section: "WEATHER",
            title: "Temperature units",
            subtitle: "Convert all weather temperatures",
            keywords: "weather temperature units celsius fahrenheit",
            controlType: "option",
            iconName: "thermostat",
            configKey: "services.weather.unit",
            options: ["celsius", "fahrenheit"]
        },
        {
            route: "services",
            section: "WEATHER",
            title: "Weather location",
            subtitle: "City name, empty auto-detects",
            keywords: "weather location city auto detect",
            controlType: "nav"
        }
    ]
}

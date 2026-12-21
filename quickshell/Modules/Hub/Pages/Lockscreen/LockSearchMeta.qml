pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Singleton {
    id: root

    // Search metadata for the Lockscreen chapter — colocated with the pages it describes.
    readonly property var entries: [
        {
            route: "lockscreen",
            section: "BACKGROUND & EFFECTS",
            title: "Blur strength",
            subtitle: "Lockscreen wallpaper blur amount",
            keywords: "lockscreen blur strength wallpaper effect",
            controlType: "slider",
            iconName: "blur_on",
            configKey: "lockscreen.blurStrength",
            from: 0,
            to: 100,
            unit: "%",
            defaultValue: 100
        },
        {
            route: "lockscreen",
            section: "BACKGROUND & EFFECTS",
            title: "Blur tint opacity",
            subtitle: "Color wash opacity over wallpaper blur",
            keywords: "lockscreen tint opacity wash color blur",
            controlType: "slider",
            iconName: "opacity",
            configKey: "lockscreen.tintStrength",
            from: 0,
            to: 100,
            unit: "%",
            defaultValue: 0
        },
        {
            route: "lockscreen",
            section: "BACKGROUND & EFFECTS",
            title: "Blur tint color",
            subtitle: "Tint wash color role",
            keywords: "lockscreen tint color shadow surface role",
            controlType: "option",
            iconName: "format_color_fill",
            configKey: "lockscreen.blurColor",
            options: ["shadow", "surface"]
        },
        {
            route: "lockscreen",
            section: "BACKGROUND & EFFECTS",
            title: "Vignette strength",
            subtitle: "Radial edge vignette falloff",
            keywords: "lockscreen vignette strength radial edge",
            controlType: "slider",
            iconName: "gradient",
            configKey: "lockscreen.vignetteStrength",
            from: 0,
            to: 100,
            unit: "%",
            defaultValue: 65
        },
        {
            route: "lockscreen",
            section: "BACKGROUND & EFFECTS",
            title: "Vignette color",
            subtitle: "Vignette color role",
            keywords: "lockscreen vignette color shadow surface role",
            controlType: "option",
            iconName: "palette",
            configKey: "lockscreen.vignetteColor",
            options: ["shadow", "surface"]
        },
        {
            route: "lockscreen",
            section: "BACKGROUND & EFFECTS",
            title: "Match wallpaper parallax",
            subtitle: "Lockscreen background matches active workspace wallpaper position",
            keywords: "lockscreen parallax wallpaper match position",
            controlType: "toggle",
            iconName: "wallpaper",
            configKey: "lockscreen.parallaxEnabled"
        },
        {
            route: "lockscreen",
            section: "ELEMENT TRANSPARENCY",
            title: "Element transparency",
            subtitle: "Password field, tools, power menu, toast, and notification background opacity",
            keywords: "lockscreen element transparency password tools opacity",
            controlType: "slider",
            iconName: "layers",
            configKey: "lockscreen.elementTransparency",
            from: 10,
            to: 100,
            unit: "%",
            defaultValue: 88
        },
        {
            route: "lockscreen",
            section: "ELEMENT VISIBILITY",
            title: "Clock & Date",
            subtitle: "Digital clock, date, and weather shown",
            keywords: "lockscreen clock date weather show visibility",
            controlType: "toggle",
            iconName: "schedule",
            configKey: "lockscreen.showClock"
        },
        {
            route: "lockscreen",
            section: "ELEMENT VISIBILITY",
            title: "At a Glance",
            subtitle: "Media playback status and quotes shown",
            keywords: "lockscreen glance media quotes show visibility",
            controlType: "toggle",
            iconName: "auto_awesome",
            configKey: "lockscreen.showAtAGlance"
        },
        {
            route: "lockscreen",
            section: "ELEMENT VISIBILITY",
            title: "Notifications",
            subtitle: "Notification deck shown on lockscreen",
            keywords: "lockscreen notifications deck show visibility",
            controlType: "toggle",
            iconName: "notifications",
            configKey: "lockscreen.showNotifications"
        },
        {
            route: "lockscreen",
            section: "ELEMENT VISIBILITY",
            title: "User avatar",
            subtitle: "Profile picture shown above username",
            keywords: "lockscreen avatar profile picture show",
            controlType: "toggle",
            iconName: "account_circle",
            configKey: "lockscreen.showAvatar"
        },
        {
            route: "lockscreen",
            section: "ELEMENT VISIBILITY",
            title: "Quick tools menu",
            subtitle: "Bottom-left quick toggles (DND, Night Light, etc.) shown",
            keywords: "lockscreen quick tools toggles dnd night light",
            controlType: "toggle",
            iconName: "widgets",
            configKey: "lockscreen.showQuickTools"
        },
        {
            route: "lockscreen",
            section: "ELEMENT VISIBILITY",
            title: "Power menu",
            subtitle: "Poweroff, Reboot and Suspend actions shown",
            keywords: "lockscreen power menu poweroff reboot suspend",
            controlType: "toggle",
            iconName: "power_settings_new",
            configKey: "lockscreen.showPowerMenu"
        }
    ]
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Singleton {
    id: root

    // Search metadata for the Dock & Launcher chapter — colocated with the pages it describes.
    readonly property var entries: [
        {
            route: "dock",
            section: "DOCK BEHAVIOR",
            title: "Enable dock",
            subtitle: "Show applications dock at the bottom of the screen",
            keywords: "dock enabled applications launcher drawer apps",
            controlType: "toggle",
            iconName: "bottom_drawer",
            configKey: "dock.enabled"
        },
        {
            route: "dock",
            section: "DOCK BEHAVIOR",
            title: "Pin dock",
            subtitle: "Keep the dock always visible instead of auto-hiding",
            keywords: "dock pinned pin autohide hide hover edge",
            controlType: "toggle",
            iconName: "push_pin",
            configKey: "dock.pinned"
        },
        {
            route: "dock",
            section: "DOCK BEHAVIOR",
            title: "Show pin button",
            subtitle: "Show a quick pin toggle at the start of the dock",
            keywords: "dock pin button quick toggle",
            controlType: "toggle",
            iconName: "keep",
            configKey: "dock.showPinButton"
        },
        {
            route: "dock",
            section: "DOCK BEHAVIOR",
            title: "Show launcher button",
            subtitle: "Show a button that opens the app launcher at the end of the dock",
            keywords: "dock launcher button apps open",
            controlType: "toggle",
            iconName: "apps",
            configKey: "dock.showLauncherButton"
        },
        {
            route: "dock",
            section: "DOCK LOOK",
            title: "Dock mode",
            subtitle: "Floating or frame-connected dock",
            keywords: "dock mode float connected",
            controlType: "option",
            iconName: "bottom_drawer",
            configKey: "dock.mode",
            options: ["float", "connected"]
        },
        {
            route: "dock",
            section: "DOCK LOOK",
            title: "Dock style",
            subtitle: "Simple or material icon chrome",
            keywords: "dock style simple material chrome",
            controlType: "option",
            iconName: "interests",
            configKey: "dock.style",
            options: ["simple", "material"]
        },
        {
            route: "dock",
            section: "DOCK LOOK",
            title: "Edge margin",
            subtitle: "Gap between the dock and the screen edge",
            keywords: "dock edge margin gap spacing",
            controlType: "stepper",
            iconName: "swap_vert",
            configKey: "dock.floatEdgeMargin",
            from: 0,
            to: 30,
            step: 2,
            suffix: " px"
        },
        {
            route: "dock",
            section: "DOCK LOOK",
            title: "Corner radius",
            subtitle: "Rounding size of the dock corners",
            keywords: "dock corner radius rounding float",
            controlType: "stepper",
            iconName: "rounded_corner",
            configKey: "dock.floatRadius",
            from: 0,
            to: 30,
            step: 2,
            suffix: " px"
        },
        {
            route: "dock",
            section: "DOCK LOOK",
            title: "Round corner size",
            subtitle: "Rounding size of the concaved edge corners",
            keywords: "dock round corner size concave fillet",
            controlType: "stepper",
            iconName: "rounded_corner",
            configKey: "dock.roundCornerRadius",
            from: 0,
            to: 40,
            step: 2,
            suffix: " px"
        },
        {
            route: "dock",
            section: "DOCK ICONS",
            title: "Icon color",
            subtitle: "Show all dock icons with their original colors",
            keywords: "dock icon color original tint theme",
            controlType: "option",
            iconName: "palette",
            configKey: "dock.iconStyle",
            options: [0, 1]
        },
        {
            route: "dock",
            section: "DOCK ICONS",
            title: "Tint strength",
            subtitle: "How strongly icons take the theme color",
            keywords: "dock tint strength theme color icons",
            controlType: "slider",
            iconName: "format_color_fill",
            configKey: "dock.iconTint",
            from: 0,
            to: 100,
            unit: "%",
            defaultValue: 90
        },
        {
            route: "dock",
            section: "DOCK ICONS",
            title: "Saturation",
            subtitle: "Color intensity — negative desaturates",
            keywords: "dock saturation color intensity desaturate icons",
            controlType: "slider",
            iconName: "water_drop",
            configKey: "dock.iconSaturation",
            from: -100,
            to: 100,
            unit: "%",
            defaultValue: 0
        },
        {
            route: "dock",
            section: "DOCK ICONS",
            title: "Contrast",
            subtitle: "Difference between light and dark areas",
            keywords: "dock contrast light dark icons",
            controlType: "slider",
            iconName: "contrast",
            configKey: "dock.iconContrast",
            from: -100,
            to: 100,
            unit: "%",
            defaultValue: 0
        },
        {
            route: "dock",
            section: "DOCK ICONS",
            title: "Brightness",
            subtitle: "Lightness of the tinted icons",
            keywords: "dock brightness lightness tinted icons",
            controlType: "slider",
            iconName: "brightness_6",
            configKey: "dock.iconBrightness",
            from: -100,
            to: 100,
            unit: "%",
            defaultValue: 25
        },
        {
            route: "dock",
            section: "DOCK ICONS",
            title: "Icon size",
            subtitle: "Size of the application icons",
            keywords: "dock icon size pixels apps",
            controlType: "stepper",
            iconName: "photo_size_select_large",
            configKey: "dock.iconSize",
            defaultValue: 40,
            from: 20,
            to: 60,
            step: 1,
            suffix: " px"
        },
        {
            route: "dock",
            section: "DOCK ICONS",
            title: "Icon spacing",
            subtitle: "Gap between dock icons",
            keywords: "dock icon spacing gap apps",
            controlType: "stepper",
            iconName: "format_letter_spacing",
            configKey: "dock.iconSpacing",
            defaultValue: 12,
            from: 0,
            to: 24,
            step: 2,
            suffix: " px"
        },
        {
            route: "dock",
            section: "WINDOW PREVIEWS",
            title: "Window previews",
            subtitle: "Hover a dock icon to peek at its open windows",
            keywords: "dock previews windows hover peek",
            controlType: "toggle",
            iconName: "visibility",
            configKey: "dock.previewEnabled"
        },
        {
            route: "dock",
            section: "PINNED APPS",
            title: "Pinned applications",
            subtitle: "Comma-separated list of application desktop IDs",
            keywords: "dock pinned apps applications ids list",
            controlType: "nav"
        },
        {
            route: "dock/launcher",
            section: "LAUNCHER LOOK",
            title: "Launcher mode",
            subtitle: "Merged with dock or centered Spotlight",
            keywords: "launcher mode merge dock merged spotlight centered",
            controlType: "option",
            iconName: "bottom_drawer",
            configKey: "launcher.mode",
            options: ["merge", "spotlight"]
        },
        {
            route: "dock/launcher",
            section: "LAUNCHER LOOK",
            title: "Launcher style",
            subtitle: "Visual style of the app launcher",
            keywords: "launcher style look material simple",
            controlType: "option",
            iconName: "apps",
            configKey: "launcher.style",
            options: ["material", "simple"]
        }
    ]
}

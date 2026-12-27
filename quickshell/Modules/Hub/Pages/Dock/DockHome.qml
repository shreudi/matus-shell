pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Dock.Components

HubPageBase {
    id: root

    title: "Dock"

    // Dock behavior
    HubSectionHeader {
        first: true
        text: "Dock Behavior"
    }

    MatusToggleRow {
        configKey: "dock.enabled"
        iconName: "bottom_drawer"
        title: "Enable dock"
        subtitle: "Show applications dock at the bottom of the screen"
        active: MatusConfig.dock.enabled
        checked: MatusConfig.dock.enabled
    }

    MatusToggleRow {
        configKey: "dock.pinned"
        iconName: "push_pin"
        title: "Pin dock"
        subtitle: "Keep the dock always visible instead of auto-hiding"
        active: MatusConfig.dock.pinned
        checked: MatusConfig.dock.pinned
    }

    MatusToggleRow {
        configKey: "dock.showPinButton"
        iconName: "keep"
        title: "Show pin button"
        subtitle: "Show a quick pin toggle at the start of the dock"
        active: MatusConfig.dock.showPinButton
        checked: MatusConfig.dock.showPinButton
    }

    MatusToggleRow {
        configKey: "dock.showLauncherButton"
        iconName: "apps"
        title: "Show launcher button"
        subtitle: "Show a button that opens the app launcher at the end of the dock"
        active: MatusConfig.dock.showLauncherButton
        checked: MatusConfig.dock.showLauncherButton
    }

    HubPositionOption {
        readonly property var _allOptions: [
            {
                "label": "Top",
                "value": "top",
                "icon": "north"
            },
            {
                "label": "Left",
                "value": "left",
                "icon": "west"
            },
            {
                "label": "Bottom",
                "value": "bottom",
                "icon": "south"
            },
            {
                "label": "Right",
                "value": "right",
                "icon": "east"
            }
        ]

        visible: MatusConfig.dock.enabled && MatusConfig.launcher.mode === "spotlight"
        subtitle: "Available edges not occupied by the bar, island, or dashboard (Spotlight mode only)"
        currentValue: MatusConfig.effectiveDockPosition()
        model: _allOptions.filter(o => MatusConfig.dockPositionAllowed(o.value))
        onSelected: function (value) {
            MatusConfig.dock.position = value
            MatusLogger.log("Set", "Dock position: " + value)
        }
    }

    // Live dock preview with mode & style pickers
    HubSectionHeader {
        text: "Dock Look"
    }

    DockLookIllustrator {
        onModeSelected: function (mode) {
            MatusConfig.dock.mode = mode
            MatusLogger.log("Set", "Dock mode: " + mode)
        }
        onStyleSelected: function (style) {
            MatusConfig.dock.style = style
            MatusLogger.log("Set", "Dock style: " + style)
        }
    }

    MatusStepperRow {
        id: edgeMarginStepper

        visible: MatusConfig.dock.enabled && MatusConfig.dock.mode === "float"
        title: "Edge margin"
        subtitle: "Gap between the dock and the screen edge"
        iconName: "swap_vert"
        configKey: "dock.floatEdgeMargin"
        value: MatusConfig.dock.floatEdgeMargin
        from: 0
        to: 30
        stepSize: 2
        suffix: " px"
    }

    MatusStepperRow {
        id: floatRadiusStepper

        visible: MatusConfig.dock.enabled && MatusConfig.dock.mode === "float"
        title: "Corner radius"
        subtitle: "Rounding size of the dock corners"
        iconName: "rounded_corner"
        configKey: "dock.floatRadius"
        value: MatusConfig.dock.floatRadius
        from: 0
        to: 30
        stepSize: 2
        suffix: " px"
    }

    MatusStepperRow {
        id: roundCornerStepper

        visible: MatusConfig.dock.enabled && MatusConfig.dock.mode === "connected"
        title: "Round corner size"
        subtitle: "Rounding size of the concaved edge corners"
        iconName: "rounded_corner"
        configKey: "dock.roundCornerRadius"
        value: MatusConfig.dock.roundCornerRadius
        from: 0
        to: 40
        stepSize: 2
        suffix: " px"
    }

    // Icon rendering & tuning — every change previews in the illustrator above
    HubSectionHeader {
        visible: MatusConfig.dock.enabled
        text: "Dock Icons"
    }

    MatusConnectedRow {
        id: iconStyleRow

        visible: MatusConfig.dock.enabled && MatusConfig.dock.style === "simple"
        interactive: false
        iconName: "palette"
        title: "Icon color"
        active: true
        subtitle: MatusConfig.dock.iconStyle === 0 ? "Show all dock icons with their original colors" : "Tint dock icons with the primary theme color"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Normal", "Tint"]
                currentIndex: MatusConfig.dock.iconStyle
                onSelected: function (index) {
                    MatusConfig.dock.iconStyle = index
                    MatusLogger.log("Set", "Dock icon style: " + index)
                }
            }
        ]
    }

    MatusSliderRow {
        visible: MatusConfig.dock.enabled && MatusConfig.dock.style === "simple" && MatusConfig.dock.iconStyle !== 0
        iconName: "format_color_fill"
        title: "Tint strength"
        subtitle: "How strongly icons take the theme color"
        configKey: "dock.iconTint"
        value: MatusConfig.dock.iconTint
        minValue: 0
        maxValue: 100
        unit: "%"
        defaultValue: 90
    }

    MatusSliderRow {
        visible: MatusConfig.dock.enabled && MatusConfig.dock.style === "simple" && MatusConfig.dock.iconStyle !== 0
        iconName: "water_drop"
        title: "Saturation"
        subtitle: "Color intensity — negative desaturates"
        configKey: "dock.iconSaturation"
        value: MatusConfig.dock.iconSaturation
        minValue: -100
        maxValue: 100
        unit: "%"
        defaultValue: 0
    }

    MatusSliderRow {
        visible: MatusConfig.dock.enabled && MatusConfig.dock.style === "simple" && MatusConfig.dock.iconStyle !== 0
        iconName: "contrast"
        title: "Contrast"
        subtitle: "Difference between light and dark areas"
        configKey: "dock.iconContrast"
        value: MatusConfig.dock.iconContrast
        minValue: -100
        maxValue: 100
        unit: "%"
        defaultValue: 0
    }

    MatusSliderRow {
        visible: MatusConfig.dock.enabled && MatusConfig.dock.style === "simple" && MatusConfig.dock.iconStyle !== 0
        iconName: "brightness_6"
        title: "Brightness"
        subtitle: "Lightness of the tinted icons"
        configKey: "dock.iconBrightness"
        value: MatusConfig.dock.iconBrightness
        minValue: -100
        maxValue: 100
        unit: "%"
        defaultValue: 25
    }

    MatusStepperRow {
        visible: MatusConfig.dock.enabled
        title: "Icon size"
        subtitle: "Size of the application icons"
        iconName: "photo_size_select_large"
        configKey: "dock.iconSize"
        defaultValue: 40
        value: MatusConfig.dock.iconSize
        from: 20
        to: 60
        stepSize: 1
        suffix: " px"
    }

    MatusStepperRow {
        visible: MatusConfig.dock.enabled
        title: "Icon spacing"
        subtitle: "Gap between dock icons"
        iconName: "format_letter_spacing"
        configKey: "dock.iconSpacing"
        defaultValue: 12
        value: MatusConfig.dock.iconSpacing
        from: 0
        to: 24
        stepSize: 2
        suffix: " px"
    }

    // Window peek previews
    HubSectionHeader {
        visible: MatusConfig.dock.enabled
        text: "Window Previews"
    }

    MatusToggleRow {
        visible: MatusConfig.dock.enabled
        configKey: "dock.previewEnabled"
        iconName: "visibility"
        title: "Window previews"
        subtitle: "Hover a dock icon to peek at its open windows"
        active: MatusConfig.dock.previewEnabled
        checked: MatusConfig.dock.previewEnabled
    }

    // Pinned applications
    HubSectionHeader {
        visible: MatusConfig.dock.enabled
        text: "Pinned Apps"
    }

    MatusTextInputRow {
        id: pinnedAppsRow

        visible: MatusConfig.dock.enabled
        Layout.fillWidth: true
        iconName: "apps"
        title: "Pinned applications"
        subtitle: "Comma-separated list of application desktop IDs"
        active: true
        placeholderText: "Applications"
        inputText: MatusConfig.dock.pinnedApps.join(", ")
        isModified: JSON.stringify(MatusConfig.dock.pinnedApps) !== JSON.stringify(["firefox", "kitty", "thunar"])
        onTextSubmitted: function (text) {
            let list = text.split(",").map(item => {
                return item.trim()
            }).filter(item => {
                return item.length > 0
            })
            MatusConfig.dock.pinnedApps = list
            MatusLogger.log("Set", "Dock pinned apps: " + JSON.stringify(list))
        }
        onResetClicked: {
            MatusConfig.dock.pinnedApps = ["firefox", "kitty", "thunar"]
            MatusLogger.log("Set", "Dock pinned apps reset to defaults")
        }
    }

    // Launcher look & style picker
    HubSectionHeader {
        text: "Launcher Look"
    }

    LauncherLookIllustrator {
        onModeSelected: function (mode) {
            MatusConfig.launcher.mode = mode
            MatusLogger.log("Set", "Launcher mode: " + mode)
        }
        onStyleSelected: function (style) {
            MatusConfig.launcher.style = style
            MatusLogger.log("Set", "Launcher style: " + style)
        }
    }
}

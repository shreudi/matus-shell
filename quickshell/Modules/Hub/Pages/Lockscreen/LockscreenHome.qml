pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Lockscreen.Components as LockComponents

HubPageBase {
    id: root

    title: "Lockscreen"

    // Background & Effects Section
    HubSectionHeader {
        first: true
        text: "Background & Effects"
    }

    // Live background illustrator (wallpaper blur / tint / vignette preview)
    LockComponents.LockEffectsIllustrator {
        tone: root.tone
    }

    MatusSliderRow {
        id: blurSlider

        connected: true
        Layout.fillWidth: true
        title: "Blur strength"
        subtitle: "Lockscreen wallpaper blur amount"
        iconName: "blur_on"
        mode: MatusSliderRow.Mode.Title
        revealActive: root.revealActive
        configKey: "lockscreen.blurStrength"
        value: MatusConfig.lockscreen.blurStrength
        minValue: 0
        maxValue: 100
        unit: "%"
        defaultValue: 100
    }

    MatusSliderRow {
        id: tintSlider

        connected: true
        Layout.fillWidth: true
        title: "Blur tint opacity"
        subtitle: "Color wash opacity over wallpaper blur"
        iconName: "opacity"
        mode: MatusSliderRow.Mode.Title
        revealActive: root.revealActive
        configKey: "lockscreen.tintStrength"
        value: MatusConfig.lockscreen.tintStrength
        minValue: 0
        maxValue: 100
        unit: "%"
        defaultValue: 0
    }

    MatusConnectedRow {
        interactive: false
        iconName: "format_color_fill"
        title: "Blur tint color"
        active: true
        subtitle: MatusConfig.lockscreen.blurColor === "surface" ? "Surface (adapts to active Material 3 theme)" : "Shadow (always dark background tint)"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Shadow", "Surface"]
                currentIndex: MatusConfig.lockscreen.blurColor === "surface" ? 1 : 0
                onSelected: function (index) {
                    const col = index === 1 ? "surface" : "shadow"
                    MatusConfig.lockscreen.blurColor = col
                    MatusLogger.log("Set", "Lockscreen blur color: " + col)
                }
            }
        ]
    }

    MatusSliderRow {
        id: vignetteSlider

        connected: true
        Layout.fillWidth: true
        title: "Vignette strength"
        subtitle: "Radial edge vignette falloff"
        iconName: "gradient"
        mode: MatusSliderRow.Mode.Title
        revealActive: root.revealActive
        configKey: "lockscreen.vignetteStrength"
        value: MatusConfig.lockscreen.vignetteStrength
        minValue: 0
        maxValue: 100
        unit: "%"
        defaultValue: 65
    }

    MatusConnectedRow {
        interactive: false
        iconName: "palette"
        title: "Vignette color"
        active: true
        subtitle: MatusConfig.lockscreen.vignetteColor === "surface" ? "Surface (adapts to active Material 3 theme)" : "Shadow (always dark vignette)"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Shadow", "Surface"]
                currentIndex: MatusConfig.lockscreen.vignetteColor === "surface" ? 1 : 0
                onSelected: function (index) {
                    const col = index === 1 ? "surface" : "shadow"
                    MatusConfig.lockscreen.vignetteColor = col
                    MatusLogger.log("Set", "Lockscreen vignette color: " + col)
                }
            }
        ]
    }

    MatusToggleRow {
        active: MatusConfig.lockscreen.parallaxEnabled
        iconName: "wallpaper"
        title: "Match wallpaper parallax"
        subtitle: MatusConfig.lockscreen.parallaxEnabled ? "Lockscreen background matches active workspace wallpaper position" : "Static centered wallpaper"
        checked: MatusConfig.lockscreen.parallaxEnabled
        configKey: "lockscreen.parallaxEnabled"
    }

    // Element Preview Section
    HubSectionHeader {
        text: "Element Preview"
    }

    // Live elements illustrator (shared shell surface, shadow, border, and transparency)
    LockComponents.LockElementsIllustrator {
        tone: root.tone
    }

    HubNoticeBanner {
        first: true
        tone: root.tone
        icon: "info"
        title: "Shared shell styling"
        subtitle: "Lockscreen element surface, shadow, border, and transparency are shared with your shell Appearance settings."
    }

    HubNavRow {
        last: true
        tone: root.tone
        iconName: "palette"
        title: "Appearance Settings"
        subtitle: "Configure shell surface, shadow, border, and transparency"
        onClicked: root.hubState.openRoute("style/appearance")
    }

    MatusConnectedRow {
        interactive: false
        iconName: "smart_button"
        title: "Button style"
        active: true
        subtitle: MatusConfig.lockscreen.buttonStyle === "simple" ? "Simple (minimal floating icons with no background shape)" : "Material (opaque primary container circle morphing on hover)"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Material", "Simple"]
                currentIndex: MatusConfig.lockscreen.buttonStyle === "simple" ? 1 : 0
                onSelected: function (index) {
                    const style = index === 1 ? "simple" : "material"
                    MatusConfig.lockscreen.buttonStyle = style
                    MatusLogger.log("Set", "Lockscreen button style: " + style)
                }
            }
        ]
    }

    // Element Visibility Section
    HubSectionHeader {
        text: "Element Visibility"
    }

    // Element visibility cards
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Math.round(10 * Theming.spacingMultiplier)
        rowSpacing: Math.round(10 * Theming.spacingMultiplier)

        // Clock & Date Card
        HubToggleCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
            tone: root.tone
            iconName: "schedule"
            restShape: MaterialShape.Shape.Cookie9Sided
            morphShape: MaterialShape.Shape.SoftBurst
            title: "Clock & Date"
            subtitle: checked ? "Digital clock, date, and weather shown" : "Hidden"
            checked: MatusConfig.lockscreen.showClock
            onToggled: function (nextChecked) {
                MatusConfig.lockscreen.showClock = nextChecked
                MatusLogger.log("Set", "Lockscreen show clock: " + nextChecked)
            }
        }

        // At a Glance Card
        HubToggleCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
            tone: root.tone
            iconName: "auto_awesome"
            restShape: MaterialShape.Shape.Cookie6Sided
            morphShape: MaterialShape.Shape.Sunny
            title: "At a Glance"
            subtitle: checked ? "Media playback status and quotes shown" : "Hidden"
            checked: MatusConfig.lockscreen.showAtAGlance
            onToggled: function (nextChecked) {
                MatusConfig.lockscreen.showAtAGlance = nextChecked
                MatusLogger.log("Set", "Lockscreen show at a glance: " + nextChecked)
            }
        }

        // Notifications Card
        HubToggleCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
            tone: root.tone
            iconName: "notifications"
            restShape: MaterialShape.Shape.Circle
            morphShape: MaterialShape.Shape.SoftBurst
            title: "Notifications"
            subtitle: checked ? "Notification deck shown on lockscreen" : "Hidden"
            checked: MatusConfig.lockscreen.showNotifications
            onToggled: function (nextChecked) {
                MatusConfig.lockscreen.showNotifications = nextChecked
                MatusLogger.log("Set", "Lockscreen show notifications: " + nextChecked)
            }
        }

        // User Avatar Card
        HubToggleCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
            tone: root.tone
            iconName: "account_circle"
            restShape: MaterialShape.Shape.Cookie7Sided
            morphShape: MaterialShape.Shape.Clover8Leaf
            title: "User avatar"
            subtitle: checked ? "Profile picture shown above username" : "Hidden"
            checked: MatusConfig.lockscreen.showAvatar
            onToggled: function (nextChecked) {
                MatusConfig.lockscreen.showAvatar = nextChecked
                MatusLogger.log("Set", "Lockscreen show avatar: " + nextChecked)
            }
        }

        // Quick Tools Card
        HubToggleCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
            tone: root.tone
            iconName: "widgets"
            restShape: MaterialShape.Shape.Cookie12Sided
            morphShape: MaterialShape.Shape.Sunny
            title: "Quick tools menu"
            subtitle: checked ? "Bottom-left quick toggles (DND, Night Light, etc.) shown" : "Hidden"
            checked: MatusConfig.lockscreen.showQuickTools
            onToggled: function (nextChecked) {
                MatusConfig.lockscreen.showQuickTools = nextChecked
                MatusLogger.log("Set", "Lockscreen show quick tools: " + nextChecked)
            }
        }

        // Power Menu Card
        HubToggleCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
            tone: root.tone
            iconName: "power_settings_new"
            restShape: MaterialShape.Shape.Cookie6Sided
            morphShape: MaterialShape.Shape.SoftBurst
            title: "Power menu"
            subtitle: checked ? "Poweroff, Reboot and Suspend actions shown" : "Hidden"
            checked: MatusConfig.lockscreen.showPowerMenu
            onToggled: function (nextChecked) {
                MatusConfig.lockscreen.showPowerMenu = nextChecked
                MatusLogger.log("Set", "Lockscreen show power menu: " + nextChecked)
            }
        }
    }
}

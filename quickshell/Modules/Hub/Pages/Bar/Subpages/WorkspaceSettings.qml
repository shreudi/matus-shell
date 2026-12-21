import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: page

    // Numeral presets for the index style: workspace n renders map[n-1]
    readonly property var numberPresets: [
        {
            "name": "Normal",
            "map": []
        },
        {
            "name": "Han",
            "map": ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十"]
        },
        {
            "name": "Roman",
            "map": ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV", "XVI", "XVII", "XVIII", "XIX", "XX"]
        },
        {
            "name": "Greek",
            "map": ["α", "β", "γ", "δ", "ε", "ζ", "η", "θ", "ι", "κ", "λ", "μ", "ν", "ξ", "ο", "π", "ρ", "σ", "τ", "υ"]
        },
        {
            "name": "Rods",
            "map": ["〡", "〢", "〣", "〤", "〥", "〦", "〧", "〨", "〩", "〸", "〸〡", "〸〢", "〸〣", "〸〤", "〸〥", "〸〦", "〸〧", "〸〨", "〸〩", "〹"]
        }
    ]

    title: "Workspace Settings"
    isSubPage: true

    MatusConnectedRow {
        interactive: false
        active: true
        iconName: "palette"
        title: "Workspace indicator style"
        subtitle: {
            if (MatusConfig.bar.widgets.workspaces.style === "material")
                return "Material-style shapes: workspace indicator slides across random M3 morphing shapes"

            if (MatusConfig.bar.widgets.workspaces.style === "index")
                return "Index-style numerals: the active workspace is simply written larger"

            if (MatusConfig.bar.widgets.workspaces.style === "ticks")
                return "Ticks-style indicators: vertical tick marks that expand for active and occupied workspaces"

            return "Gnome-style dots: active workspace expands as an active pill"
        }

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Material", "Gnome", "Index", "Ticks"]
                currentIndex: {
                    switch (MatusConfig.bar.widgets.workspaces.style) {
                    case "material":
                        return 0
                    case "gnome":
                        return 1
                    case "index":
                        return 2
                    case "ticks":
                        return 3
                    default:
                        return 0
                    }
                }
                onSelected: function (index) {
                    var styles = ["material", "gnome", "index", "ticks"]
                    var value = styles[index] || "material"
                    MatusConfig.bar.widgets.workspaces.style = value
                    MatusLogger.log("Set", "Workspace indicator style: " + value)
                }
            }
        ]
    }

    // Numeral system for the index style
    MatusConnectedRow {
        visible: MatusConfig.bar.widgets.workspaces.style === "index"
        interactive: false
        active: true
        iconName: "format_list_numbered"
        title: "Number style"
        subtitle: "Numeral system for the workspace index"
        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: page.numberPresets.map(preset => preset.name)
                currentIndex: {
                    const current = JSON.stringify(MatusConfig.bar.widgets.workspaces.numberMap)
                    const idx = page.numberPresets.findIndex(preset => JSON.stringify(preset.map) === current)
                    return Math.max(0, idx)
                }
                onSelected: function (index) {
                    MatusConfig.bar.widgets.workspaces.numberMap = page.numberPresets[index].map
                    MatusLogger.log("Set", "Workspace number style: " + page.numberPresets[index].name)
                }
            }
        ]
    }

    // Active numeral opacity, index style only
    MatusSliderRow {
        visible: MatusConfig.bar.widgets.workspaces.style === "index"
        connected: true
        title: "Active indicator opacity"
        subtitle: "Opacity of the active workspace numeral"
        iconName: "contrast"
        configKey: "bar.widgets.workspaces.activeOpacity"
        value: MatusConfig.bar.widgets.workspaces.activeOpacity
        minValue: 0
        maxValue: 100
        unit: "%"
        defaultValue: 100
    }

    MatusStepperRow {
        title: "Minimum workspaces"
        subtitle: MatusConfig.bar.widgets.workspaces.style === "material" ? "Always-visible workspace slots (material style shows at most 6)" : "Always-visible workspace slots"
        iconName: "apps"
        configKey: "bar.widgets.workspaces.minCount"
        defaultValue: 6
        value: MatusConfig.bar.widgets.workspaces.minCount
        from: 1
        to: 9
        stepSize: 1
    }
}

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    readonly property var osIconModes: ["auto", "gemini", "antigravity", "custom"]
    readonly property bool osIconIsPreset: MatusConfig.bar.widgets.osIcon.mode === "gemini" || MatusConfig.bar.widgets.osIcon.mode === "antigravity"

    function osIconSubtitle() {
        const mode = MatusConfig.bar.widgets.osIcon.mode
        if (mode === "custom")
            return "Custom icon path"
        if (mode === "gemini")
            return "Bundled Gemini logo"
        if (mode === "antigravity")
            return "Bundled Antigravity logo"
        return "Auto-detect from distro"
    }

    function pickOsIcon() {
        MatusYadService.pick({
            "title": "Pick OS icon",
            "preview": true,
            "fileFilter": "Images | *.png *.svg *.svgz *.jpg *.jpeg *.webp"
        }, function (path) {
            MatusConfig.bar.widgets.osIcon.path = path
            MatusLogger.log("Set", "OS icon path: " + path)
        })
    }

    title: "OS Icon Settings"
    isSubPage: true

    MatusConnectedRow {
        interactive: false
        iconName: "dvr"
        title: "OS icon style"
        active: true
        subtitle: MatusConfig.bar.widgets.osIcon.style === "material" ? "Icon on a morphing cookie plate" : "Plain icon, no plate"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Simple", "Material"]
                currentIndex: MatusConfig.bar.widgets.osIcon.style === "material" ? 1 : 0
                onSelected: function (index) {
                    MatusConfig.bar.widgets.osIcon.style = index === 1 ? "material" : "simple"
                    MatusLogger.log("Set", "OS icon style: " + MatusConfig.bar.widgets.osIcon.style)
                }
            }
        ]
    }

    MatusConnectedRow {
        interactive: false
        iconName: "category"
        title: "OS icon mode"
        active: true
        subtitle: root.osIconSubtitle()

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: root.osIconModes
                currentIndex: root.osIconModes.indexOf(MatusConfig.bar.widgets.osIcon.mode)
                onSelected: function (index) {
                    MatusConfig.bar.widgets.osIcon.mode = root.osIconModes[index]
                    MatusLogger.log("Set", "OS icon mode: " + MatusConfig.bar.widgets.osIcon.mode)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.bar.widgets.osIcon.mode === "custom"
        interactive: false
        iconName: "image"
        title: "Icon path"
        active: true
        subtitle: MatusConfig.bar.widgets.osIcon.path.length > 0 ? MatusConfig.bar.widgets.osIcon.path : "Pick an SVG or PNG"

        rightChildren: [
            MatusButton {
                iconName: "folder_open"
                text: "Browse"
                size: MatusButton.Size.S
                active: true
                onClicked: root.pickOsIcon()
            }
        ]
    }

    MatusToggleRow {
        visible: root.osIconIsPreset || (MatusConfig.bar.widgets.osIcon.mode === "custom" && MatusConfig.bar.widgets.osIcon.path !== "")
        iconName: "format_color_fill"
        title: "Tint icon"
        active: MatusConfig.bar.widgets.osIcon.tint
        subtitle: MatusConfig.bar.widgets.osIcon.tint ? "Colorized with theme primary color" : "Shown in original colors"
        checked: MatusConfig.bar.widgets.osIcon.tint
        configKey: "bar.widgets.osIcon.tint"
    }
}

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Drawers.Dock as Dock
import qs.Modules.Hub.Components

HubPageBase {
    title: "Taskbar Settings"
    isSubPage: true

    MatusConnectedRow {
        interactive: false
        iconName: "palette"
        title: "Taskbar Icon Style"
        active: true
        subtitle: {
            if (MatusConfig.bar.widgets.taskbar.iconStyle === Dock.DockContent.IconStyle.Normal)
                return "Show all taskbar icons with their original colors"

            if (MatusConfig.bar.widgets.taskbar.iconStyle === Dock.DockContent.IconStyle.Tint)
                return "Tint taskbar icons with the primary theme color"

            return "Render taskbar icons in high-contrast monochrome tint"
        }

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Normal", "Tint", "Mono"]
                currentIndex: MatusConfig.bar.widgets.taskbar.iconStyle
                onSelected: function (index) {
                    MatusConfig.bar.widgets.taskbar.iconStyle = index
                    MatusLogger.log("Set", "Taskbar icon style: " + index)
                }
            }
        ]
    }

    MatusToggleRow {
        iconName: "preview"
        title: "Window preview"
        active: MatusConfig.bar.widgets.taskbar.previewEnabled
        subtitle: MatusConfig.bar.widgets.taskbar.previewEnabled ? "Show live window previews when hovering running apps" : "Disable hover window previews"
        checked: MatusConfig.bar.widgets.taskbar.previewEnabled
        configKey: "bar.widgets.taskbar.previewEnabled"
    }
}

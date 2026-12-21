import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    title: "System Tray Settings"
    isSubPage: true

    MatusToggleRow {
        iconName: "expand"
        title: "Compact system tray"
        active: MatusConfig.bar.widgets.tray.compact
        subtitle: MatusConfig.bar.widgets.tray.compact ? "Collapse tray icons into an arrow" : "Show all tray icons on the bar"
        checked: MatusConfig.bar.widgets.tray.compact
        configKey: "bar.widgets.tray.compact"
    }

    MatusToggleRow {
        visible: MatusConfig.bar.widgets.tray.compact
        iconName: "ads_click"
        title: "Click to expand"
        active: MatusConfig.bar.widgets.tray.clickExpand
        subtitle: MatusConfig.bar.widgets.tray.clickExpand ? "Expand tray on click instead of hover" : "Expand tray on hover"
        checked: MatusConfig.bar.widgets.tray.clickExpand
        configKey: "bar.widgets.tray.clickExpand"
    }

    MatusConnectedRow {
        interactive: false
        iconName: "palette"
        title: "Tray Icon Style"
        active: true
        subtitle: {
            if (MatusConfig.bar.widgets.tray.iconStyle === 0)
                return "Show all tray icons with their original colors"

            if (MatusConfig.bar.widgets.tray.iconStyle === 1)
                return "Tint tray icons with the primary theme color"

            return "Render tray icons in high-contrast monochrome tint"
        }

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Normal", "Tint", "Mono"]
                currentIndex: MatusConfig.bar.widgets.tray.iconStyle
                onSelected: function (index) {
                    MatusConfig.bar.widgets.tray.iconStyle = index
                    MatusLogger.log("Set", "Tray icon style: " + index)
                }
            }
        ]
    }
}

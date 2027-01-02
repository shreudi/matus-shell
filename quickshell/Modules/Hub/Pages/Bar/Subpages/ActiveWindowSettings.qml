import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    title: "Active Window"
    isSubPage: true

    MatusConnectedRow {
        interactive: false
        iconName: "desktop_windows"
        title: "Show"
        active: true
        subtitle: MatusConfig.bar.widgets.activeWindow.showMode === "app" ? "Only the application name" : MatusConfig.bar.widgets.activeWindow.showMode === "title" ? "Only the window title" : "App name above window title"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["App name", "Window title", "Both"]
                currentIndex: MatusConfig.bar.widgets.activeWindow.showMode === "app" ? 0 : MatusConfig.bar.widgets.activeWindow.showMode === "title" ? 1 : 2
                onSelected: function (index) {
                    const mode = ["app", "title", "both"][index]
                    MatusConfig.bar.widgets.activeWindow.showMode = mode
                    MatusLogger.log("Set", "Active window show mode: " + mode)
                }
            }
        ]
    }

    MatusConnectedRow {
        interactive: false
        iconName: "format_align_left"
        title: "Text alignment"
        active: true
        subtitle: "Label lines aligned " + MatusConfig.bar.widgets.activeWindow.alignment

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Left", "Center", "Right"]
                currentIndex: MatusConfig.bar.widgets.activeWindow.alignment === "center" ? 1 : MatusConfig.bar.widgets.activeWindow.alignment === "right" ? 2 : 0
                onSelected: function (index) {
                    const alignment = ["left", "center", "right"][index]
                    MatusConfig.bar.widgets.activeWindow.alignment = alignment
                    MatusLogger.log("Set", "Active window text alignment: " + alignment)
                }
            }
        ]
    }

    MatusConnectedRow {
        interactive: false
        iconName: "palette"
        title: "Icon style"
        active: true
        subtitle: {
            if (MatusConfig.bar.widgets.activeWindow.iconStyle === "normal")
                return "Show the app icon with its original colors"

            if (MatusConfig.bar.widgets.activeWindow.iconStyle === "tint")
                return "Tint the app icon with the primary theme color"

            return "Render the app icon in high-contrast monochrome tint"
        }

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Normal", "Tint", "Mono"]
                currentIndex: ["normal", "tint", "mono"].indexOf(MatusConfig.bar.widgets.activeWindow.iconStyle)
                onSelected: function (index) {
                    const styles = ["normal", "tint", "mono"]
                    MatusConfig.bar.widgets.activeWindow.iconStyle = styles[index]
                    MatusLogger.log("Set", "Active window icon style: " + styles[index])
                }
            }
        ]
    }
}

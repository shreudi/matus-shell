import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    readonly property bool isVerticalBar: MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right"

    title: "Clock"
    isSubPage: true

    MatusConnectedRow {
        interactive: false
        iconName: "interests"
        title: "Clock style"
        active: true
        subtitle: MatusConfig.bar.widgets.clock.style === "material" ? "M3 pill form" : MatusConfig.bar.widgets.clock.style === "pixel" ? "Google Pixel digits" : "Plain text"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Simple", "Material", "Pixel"]
                currentIndex: MatusConfig.bar.widgets.clock.style === "material" ? 1 : MatusConfig.bar.widgets.clock.style === "pixel" ? 2 : 0
                onSelected: function (index) {
                    const style = index === 1 ? "material" : index === 2 ? "pixel" : "simple"
                    MatusConfig.bar.widgets.clock.style = style
                    MatusLogger.log("Set", "Clock style: " + style)
                }
            }
        ]
    }

    MatusToggleRow {
        iconName: "date_range"
        title: "Show date in clock"
        visible: MatusConfig.bar.widgets.clock.style !== "pixel"
        active: MatusConfig.bar.widgets.clock.showDate
        subtitle: MatusConfig.bar.widgets.clock.showDate ? "Date shown before the time" : "Time only"
        checked: MatusConfig.bar.widgets.clock.showDate
        configKey: "bar.widgets.clock.showDate"
    }

    MatusConnectedRow {
        id: pillSideRow

        visible: MatusConfig.bar.widgets.clock.style === "material"
        interactive: false
        iconName: isVerticalBar ? "swap_vert" : "swap_horiz"
        title: "Pill side"
        active: true
        subtitle: MatusConfig.bar.widgets.clock.pillSide === "left" ? (isVerticalBar ? "Time pill above the date" : "Time pill on the left of the date") : (isVerticalBar ? "Time pill below the date" : "Time pill on the right of the date")

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: isVerticalBar ? ["Top", "Bottom"] : ["Left", "Right"]
                currentIndex: MatusConfig.bar.widgets.clock.pillSide === "left" ? 0 : 1
                onSelected: function (index) {
                    const side = index === 0 ? "left" : "right"
                    MatusConfig.bar.widgets.clock.pillSide = side
                    MatusLogger.log("Set", "Clock pill side: " + side)
                }
            }
        ]
    }
}

pragma ComponentBehavior: Bound

import "../groupstyles.js" as GroupStyles
import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Bar.Components as BarComponents

HubPageBase {
    id: root

    readonly property bool isVerticalBar: MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right"
    // Spacing steppers apply when any section uses the matching style (respects unify)
    readonly property bool usePillSpacing: MatusConfig.bar.unifyGroupStyle ? MatusConfig.bar.groupStyle === "pills" : [MatusConfig.bar.leftGroupStyle, MatusConfig.bar.middleGroupStyle, MatusConfig.bar.rightGroupStyle].includes("pills")
    readonly property bool useNoneSpacing: MatusConfig.bar.unifyGroupStyle ? MatusConfig.bar.groupStyle === "none" : [MatusConfig.bar.leftGroupStyle, MatusConfig.bar.middleGroupStyle, MatusConfig.bar.rightGroupStyle].includes("none")

    // Color roles offered for bar widget-group chrome (Theming.barGroupColor)
    readonly property var groupColorRoles: [
        {
            text: "Surface",
            value: "surfaceContainer"
        },
        {
            text: "Surface low",
            value: "surfaceContainerLow"
        },
        {
            text: "Surface high",
            value: "surfaceContainerHigh"
        },
        {
            text: "Surface highest",
            value: "surfaceContainerHighest"
        },
        {
            text: "Surface variant",
            value: "surfaceVariant"
        },
        {
            text: "Primary",
            value: "primaryContainer"
        },
        {
            text: "Secondary",
            value: "secondaryContainer"
        },
        {
            text: "Tertiary",
            value: "tertiaryContainer"
        }
    ]

    function groupStyleIndex(style) {
        return style === "segmented" ? 1 : style === "none" ? 2 : 0
    }

    title: "Widget Grouping & Styling"
    isSubPage: true

    // Widget grouping & styling
    HubSectionHeader {
        first: true
        text: "Grouping & Styling"
    }

    BarComponents.BarGroupStyleIllustrator {
        tone: root.tone
        onStyleSelected: function (style) {
            MatusConfig.bar.groupStyle = style
            if (!MatusConfig.bar.unifyGroupStyle) {
                MatusConfig.bar.leftGroupStyle = style
                MatusConfig.bar.middleGroupStyle = style
                MatusConfig.bar.rightGroupStyle = style
            }
            MatusLogger.log("Set", "Bar group style: " + style)
        }
    }

    MatusToggleRow {
        iconName: "auto_awesome_mosaic"
        title: "Unify group style"
        active: MatusConfig.bar.unifyGroupStyle
        subtitle: MatusConfig.bar.unifyGroupStyle ? "All sections share one grouping mode" : "Each bar section has its own grouping mode"
        checked: MatusConfig.bar.unifyGroupStyle
        configKey: "bar.unifyGroupStyle"
        onToggled: {
            if (MatusConfig.bar.unifyGroupStyle) {
                MatusConfig.bar.leftGroupStyle = MatusConfig.bar.groupStyle
                MatusConfig.bar.middleGroupStyle = MatusConfig.bar.groupStyle
                MatusConfig.bar.rightGroupStyle = MatusConfig.bar.groupStyle
            }
        }
    }

    MatusConnectedRow {
        visible: !MatusConfig.bar.unifyGroupStyle
        interactive: false
        iconName: "align_horizontal_left"
        title: root.isVerticalBar ? "Top section widget grouping" : "Left section widget grouping"
        active: true
        subtitle: GroupStyles.subtitle(MatusConfig.bar.leftGroupStyle)

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Pills", "Segmented", "None"]
                currentIndex: root.groupStyleIndex(MatusConfig.bar.leftGroupStyle)
                onSelected: function (index) {
                    MatusConfig.bar.leftGroupStyle = index === 1 ? "segmented" : index === 2 ? "none" : "pills"
                    MatusLogger.log("Set", "Left bar group style: " + MatusConfig.bar.leftGroupStyle)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: !MatusConfig.bar.unifyGroupStyle
        interactive: false
        iconName: "align_horizontal_center"
        title: "Middle section widget grouping"
        active: true
        subtitle: GroupStyles.subtitle(MatusConfig.bar.middleGroupStyle)

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Pills", "Segmented", "None"]
                currentIndex: root.groupStyleIndex(MatusConfig.bar.middleGroupStyle)
                onSelected: function (index) {
                    MatusConfig.bar.middleGroupStyle = index === 1 ? "segmented" : index === 2 ? "none" : "pills"
                    MatusLogger.log("Set", "Middle bar group style: " + MatusConfig.bar.middleGroupStyle)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: !MatusConfig.bar.unifyGroupStyle
        interactive: false
        iconName: "align_horizontal_right"
        title: root.isVerticalBar ? "Bottom section widget grouping" : "Right section widget grouping"
        active: true
        subtitle: GroupStyles.subtitle(MatusConfig.bar.rightGroupStyle)

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Pills", "Segmented", "None"]
                currentIndex: root.groupStyleIndex(MatusConfig.bar.rightGroupStyle)
                onSelected: function (index) {
                    MatusConfig.bar.rightGroupStyle = index === 1 ? "segmented" : index === 2 ? "none" : "pills"
                    MatusLogger.log("Set", "Right bar group style: " + MatusConfig.bar.rightGroupStyle)
                }
            }
        ]
    }

    BarComponents.BarGroupColorIllustrator {
        tone: root.tone
        roles: root.groupColorRoles
        onColorSelected: function (role) {
            MatusConfig.bar.groupColor = role
            if (!MatusConfig.bar.unifyGroupColors) {
                MatusConfig.bar.leftGroupColor = role
                MatusConfig.bar.middleGroupColor = role
                MatusConfig.bar.rightGroupColor = role
            }
            MatusLogger.log("Set", "Bar group color: " + role)
        }
    }

    MatusToggleRow {
        iconName: "tune"
        title: "Unify group colors"
        active: MatusConfig.bar.unifyGroupColors
        subtitle: MatusConfig.bar.unifyGroupColors ? "All sections share one group color" : "Each bar section has its own group color"
        checked: MatusConfig.bar.unifyGroupColors
        configKey: "bar.unifyGroupColors"
    }

    MatusConnectedRow {
        visible: !MatusConfig.bar.unifyGroupColors
        interactive: false
        iconName: "align_horizontal_left"
        title: root.isVerticalBar ? "Top section group color" : "Left section group color"
        active: true
        subtitle: root.isVerticalBar ? "Color role behind top section widget group pills" : "Color role behind left section widget group pills"

        rightChildren: [
            BarComponents.BarSectionColorSwatches {
                roles: root.groupColorRoles
                sectionColor: MatusConfig.bar.leftGroupColor
                onColorPicked: function (role) {
                    MatusConfig.bar.leftGroupColor = role
                    MatusLogger.log("Set", "Left bar group color: " + role)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: !MatusConfig.bar.unifyGroupColors
        interactive: false
        iconName: "align_horizontal_center"
        title: "Middle section group color"
        active: true
        subtitle: "Color role behind middle section widget group pills"

        rightChildren: [
            BarComponents.BarSectionColorSwatches {
                roles: root.groupColorRoles
                sectionColor: MatusConfig.bar.middleGroupColor
                onColorPicked: function (role) {
                    MatusConfig.bar.middleGroupColor = role
                    MatusLogger.log("Set", "Middle bar group color: " + role)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: !MatusConfig.bar.unifyGroupColors
        interactive: false
        iconName: "align_horizontal_right"
        title: root.isVerticalBar ? "Bottom section group color" : "Right section group color"
        active: true
        subtitle: root.isVerticalBar ? "Color role behind bottom section widget group pills" : "Color role behind right section widget group pills"

        rightChildren: [
            BarComponents.BarSectionColorSwatches {
                roles: root.groupColorRoles
                sectionColor: MatusConfig.bar.rightGroupColor
                onColorPicked: function (role) {
                    MatusConfig.bar.rightGroupColor = role
                    MatusLogger.log("Set", "Right bar group color: " + role)
                }
            }
        ]
    }

    HubSectionHeader {
        text: "Popouts"
    }

    BarComponents.BarPopoutStyleIllustrator {
        tone: root.tone
        onModeSelected: function (mode) {
            MatusConfig.appearance.popouts.mode = mode
            MatusLogger.log("Set", "Popout mode: " + mode)
        }
    }

    MatusStepperRow {
        id: popoutRoundCornerSizeStepper

        visible: MatusConfig.appearance.popouts.mode === "connected"
        title: "Round corner size"
        subtitle: "Rounding size of connected popout corners and fillets"
        iconName: "rounded_corner"
        configKey: "appearance.popouts.roundCornerSize"
        defaultValue: 24
        value: MatusConfig.appearance.popouts.roundCornerSize
        from: 0
        to: 40
        stepSize: 2
        suffix: " px"
    }

    // Widget dimensions
    HubSectionHeader {
        text: "Dimensions"
    }

    MatusStepperRow {
        id: pillHeightStepper

        title: root.isVerticalBar ? "Pill width" : "Pill height"
        subtitle: root.isVerticalBar ? "Inner width of widget pills" : "Inner height of widget pills"
        iconName: "height"
        configKey: "bar.pillHeight"
        defaultValue: 32
        value: MatusConfig.bar.pillHeight
        from: 20
        to: 45
        stepSize: 1
        suffix: " px"
    }

    MatusStepperRow {
        id: iconButtonSizeStepper

        title: "Icon button size"
        subtitle: "Diameter of standalone bar icon buttons"
        iconName: "circle"
        configKey: "bar.iconButtonSize"
        defaultValue: 30
        value: MatusConfig.bar.iconButtonSize
        from: 20
        to: 45
        stepSize: 1
        suffix: " px"
    }

    MatusStepperRow {
        id: groupPillSpacingStepper

        visible: root.usePillSpacing
        title: "Pill spacing"
        subtitle: "Gap between widget pills"
        iconName: "space_bar"
        configKey: "bar.groupPillSpacing"
        value: MatusConfig.bar.groupPillSpacing
        from: 0
        to: 20
        stepSize: 1
        suffix: " px"
    }

    MatusStepperRow {
        id: groupNoneSpacingStepper

        visible: root.useNoneSpacing
        title: "Widget spacing"
        subtitle: "Gap between unstyled widgets"
        iconName: "space_bar"
        configKey: "bar.groupNoneSpacing"
        value: MatusConfig.bar.groupNoneSpacing
        from: 0
        to: 20
        stepSize: 1
        suffix: " px"
    }
}

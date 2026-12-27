pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Bar.Components as BarComponents

HubPageBase {
    id: root

    readonly property bool isVertical: MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right"

    title: "Bar Look"
    isSubPage: true

    // Bar behavior
    HubSectionHeader {
        first: true
        text: "Bar Behavior"
    }

    HubPositionOption {
        tone: root.tone
        title: "Bar position"
        subtitle: "Choose bar position on the screen"
        currentValue: MatusConfig.bar.position
        onSelected: function (value) {
            MatusConfig.bar.position = value
            MatusLogger.log("Set", "Bar position: " + value)
        }
    }

    MatusConnectedRow {
        interactive: false
        iconName: "keyboard_capslock"
        title: "Auto-hide bar"
        active: MatusConfig.bar.autoHide !== "off"
        subtitle: MatusConfig.bar.autoHide === "smart" ? "Hide when windows are on screen" : MatusConfig.bar.autoHide === "always" ? "Always hide when not in use" : "Disabled"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Off", "Always", "Smart"]
                currentIndex: MatusConfig.bar.autoHide === "smart" ? 2 : MatusConfig.bar.autoHide === "always" ? 1 : 0
                onSelected: function (index) {
                    const mode = index === 0 ? "off" : index === 1 ? "always" : "smart"
                    MatusConfig.bar.autoHide = mode
                    MatusLogger.log("Set", "Bar auto-hide: " + mode)
                }
            }
        ]
    }

    // Bar look
    HubSectionHeader {
        text: "Bar Look"
    }

    MatusConnectedRow {
        interactive: false
        iconName: "crop_square"
        title: "Bar shape"
        active: true
        subtitle: MatusConfig.bar.mode === "connected" ? "Connected to screen frame" : MatusConfig.bar.mode === "transparent" ? "Transparent bar with standalone floating widgets" : "Floating pill"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextAndIcon
                model: [
                    {
                        "text": "Float",
                        "icon": "crop_16_9"
                    },
                    {
                        "text": "Connected",
                        "icon": "line_curve"
                    },
                    {
                        "text": "Transparent",
                        "icon": "layers_clear"
                    }
                ]
                currentIndex: MatusConfig.bar.mode === "connected" ? 1 : MatusConfig.bar.mode === "transparent" ? 2 : 0
                onSelected: function (index) {
                    const mode = index === 0 ? "float" : index === 1 ? "connected" : "transparent"
                    MatusConfig.bar.mode = mode
                    MatusLogger.log("Set", "Bar mode: " + mode)
                }
            }
        ]
    }

    BarComponents.BarFloatStyleIllustrator {
        visible: MatusConfig.bar.mode === "float" || MatusConfig.bar.mode === "transparent"
        tone: root.tone
        style: MatusConfig.bar.mode === "transparent" ? "free" : MatusConfig.bar.floatStyle
        transparentPreview: MatusConfig.bar.mode === "transparent"
        onStyleSelected: function (style) {
            MatusConfig.bar.floatStyle = style
            MatusLogger.log("Set", "Bar float style: " + style)
        }
    }

    BarComponents.BarConnectedStyleIllustrator {
        visible: MatusConfig.bar.mode === "connected"
        tone: root.tone
        connectedShape: MatusConfig.bar.connectedShape
        onShapeSelected: function (shape) {
            MatusConfig.bar.connectedShape = shape
            MatusLogger.log("Set", "Bar connected shape: " + shape)
        }
    }

    MatusStepperRow {
        id: barConnectedFrameThicknessStepper

        visible: MatusConfig.bar.mode === "connected"
        title: "Connected frame thickness"
        subtitle: "Thickness of the frame around the connected bar"
        iconName: "height"
        configKey: "bar.connectedFrameThickness"
        value: MatusConfig.bar.connectedFrameThickness
        from: 2
        to: 12
        stepSize: 1
        suffix: " px"
    }

    MatusStepperRow {
        id: barHeightStepper

        title: root.isVertical ? "Bar thickness" : "Bar height"
        subtitle: root.isVertical ? "Inner thickness of the status bar" : "Inner height of the status bar"
        iconName: "height"
        configKey: "bar.height"
        defaultValue: 40
        value: MatusConfig.bar.height
        from: 20
        to: 50
        stepSize: 2
        suffix: " px"
    }

    MatusStepperRow {
        id: barWidthStepper

        visible: (MatusConfig.bar.mode === "float" && MatusConfig.bar.floatStyle !== "isolated") || (MatusConfig.bar.mode === "connected" && MatusConfig.bar.connectedShape === "waterdrop")
        title: root.isVertical ? "Bar length" : "Bar width"
        subtitle: root.isVertical ? "Percentage of screen height" : "Percentage of screen width"
        iconName: "unfold_less"
        configKey: "bar.width"
        value: MatusConfig.bar.width
        from: 20
        to: 100
        stepSize: 2
        suffix: "%"
    }

    MatusStepperRow {
        id: barEdgeMarginStepper

        visible: MatusConfig.bar.mode === "float" || MatusConfig.bar.mode === "transparent"
        title: "Edge margin"
        subtitle: "Gap between the bar and its screen edge"
        iconName: "swap_vert"
        configKey: "bar.floatEdgeMargin"
        value: MatusConfig.bar.floatEdgeMargin
        from: 0
        to: 30
        stepSize: 2
        suffix: " px"
    }

    MatusStepperRow {
        id: barSideMarginStepper

        visible: (MatusConfig.bar.mode === "float" && MatusConfig.bar.floatStyle === "isolated") || MatusConfig.bar.mode === "transparent"
        title: "Side margin"
        subtitle: "Gap between isolated islands and screen edges"
        iconName: "swap_horiz"
        configKey: "bar.floatSideMargin"
        value: MatusConfig.bar.floatSideMargin
        from: 0
        to: 100
        stepSize: 2
        suffix: " px"
    }

    MatusStepperRow {
        id: barFloatRadiusStepper

        visible: MatusConfig.bar.mode === "float"
        title: "Corner radius"
        subtitle: "Rounding size of the bar corners"
        iconName: "rounded_corner"
        configKey: "bar.floatRadius"
        value: MatusConfig.bar.floatRadius
        from: 0
        to: 30
        stepSize: 2
        suffix: " px"
    }

    MatusStepperRow {
        id: barRoundCornerSizeStepper

        visible: MatusConfig.bar.mode === "connected" && MatusConfig.bar.connectedShape !== "hugging"
        title: "Round corner size"
        subtitle: "Rounding size of the concaved fillets joining the screen bezel"
        iconName: "rounded_corner"
        configKey: "bar.roundCornerSize"
        value: MatusConfig.bar.roundCornerSize
        from: 0
        to: 40
        stepSize: 2
        suffix: " px"
    }

    MatusToggleRow {
        id: barAdaptiveShadowToggle

        visible: MatusConfig.bar.mode === "transparent"
        iconName: "shadow"
        title: "Bar adaptive shadow"
        subtitle: MatusConfig.bar.adaptiveShadow ? "Soft gradient shadow behind the bar" : "Disabled"
        active: MatusConfig.bar.adaptiveShadow
        checked: MatusConfig.bar.adaptiveShadow
        configKey: "bar.adaptiveShadow"
    }

    MatusStepperRow {
        id: barShadowStrengthStepper

        visible: MatusConfig.bar.mode === "transparent" && MatusConfig.bar.adaptiveShadow
        title: "Shadow strength"
        subtitle: "Opacity percentage of the background gradient"
        iconName: "opacity"
        configKey: "bar.shadowStrength"
        value: MatusConfig.bar.shadowStrength
        from: 10
        to: 100
        stepSize: 5
        suffix: "%"
    }

    HubSectionHeader {
        text: "Dashboard"
    }

    MatusToggleRow {
        iconName: "segment"
        title: "Show navigation tab"
        subtitle: MatusConfig.bar.dashboard.showNav ? "Dashboard popout shows the vertical rail on the right" : "Hidden; reach views from the Home cards"
        checked: MatusConfig.bar.dashboard.showNav
        active: MatusConfig.bar.dashboard.showNav
        configKey: "bar.dashboard.showNav"
    }

    MatusConnectedRow {
        visible: root.isVertical
        interactive: false
        iconName: "page_header"
        title: "Dashboard style"
        active: true
        subtitle: MatusConfig.bar.dashboard.mode === "connected" ? "Connected to the top screen edge" : "Floating top-edge panel"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Float", "Connected"]
                currentIndex: MatusConfig.bar.dashboard.mode === "connected" ? 1 : 0
                onSelected: function (index) {
                    const mode = index === 1 ? "connected" : "float"
                    MatusConfig.bar.dashboard.mode = mode
                    MatusLogger.log("Set", "Dashboard mode: " + mode)
                }
            }
        ]
    }
}

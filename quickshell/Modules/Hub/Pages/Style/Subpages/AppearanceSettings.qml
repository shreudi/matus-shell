pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    property string _selectedTransparencyPreset: ""

    readonly property bool _isLiquidMode: MatusConfig.appearance.surfaceStyle === "liquid"
    readonly property var surfaceStyleOptions: [
        {
            "label": "Material",
            "value": "material",
            "desc": "Tonal surface + compositor blur",
            "icon": "layers",
            "restShape": MaterialShape.Shape.Cookie4Sided,
            "morphShape": MaterialShape.Shape.Cookie9Sided
        },
        {
            "label": "Liquid Glass",
            "value": "liquid",
            "desc": "Refractive lens over wallpaper",
            "icon": "water_drop",
            "restShape": MaterialShape.Shape.Circle,
            "morphShape": MaterialShape.Shape.SoftBurst
        }
    ]
    readonly property var liquidGlassPresets: [
        {
            "label": "Liquid Glass",
            "value": "liquid",
            "desc": "Balanced lens",
            "icon": "water_drop",
            "restShape": MaterialShape.Shape.Circle,
            "morphShape": MaterialShape.Shape.SoftBurst
        },
        {
            "label": "Clear",
            "value": "clear",
            "desc": "Crisp refraction",
            "icon": "lens_blur",
            "restShape": MaterialShape.Shape.Cookie6Sided,
            "morphShape": MaterialShape.Shape.Cookie9Sided
        },
        {
            "label": "Soft",
            "value": "soft",
            "desc": "Dreamy diffusion",
            "icon": "blur_on",
            "restShape": MaterialShape.Shape.Cookie4Sided,
            "morphShape": MaterialShape.Shape.Cookie12Sided
        },
        {
            "label": "Frosted",
            "value": "frosted",
            "desc": "Matte glass",
            "icon": "ac_unit",
            "restShape": MaterialShape.Shape.Cookie9Sided,
            "morphShape": MaterialShape.Shape.Sunny
        },
        {
            "label": "Drop",
            "value": "drop",
            "desc": "Deep bevel",
            "icon": "bubble_chart",
            "restShape": MaterialShape.Shape.Cookie7Sided,
            "morphShape": MaterialShape.Shape.SoftBurst
        }
    ]
    readonly property var liquidGlassRimStyles: [
        {
            "label": "Specular",
            "value": "specular",
            "desc": "Top-lit lip",
            "fullDesc": "Top-lit reflection & glass lip",
            "icon": "flare",
            "restShape": MaterialShape.Shape.Circle,
            "morphShape": MaterialShape.Shape.SoftBurst
        },
        {
            "label": "Hairline",
            "value": "hairline",
            "desc": "Even outline",
            "fullDesc": "Even subtle glass outline",
            "icon": "border_outer",
            "restShape": MaterialShape.Shape.Cookie6Sided,
            "morphShape": MaterialShape.Shape.Cookie9Sided
        },
        {
            "label": "Soft glow",
            "value": "soft",
            "desc": "Gentle catch",
            "fullDesc": "Gentle top edge catch",
            "icon": "light_mode",
            "restShape": MaterialShape.Shape.Cookie4Sided,
            "morphShape": MaterialShape.Shape.Cookie12Sided
        },
        {
            "label": "Crisp lens",
            "value": "prism",
            "desc": "Crystal bevel",
            "fullDesc": "Pronounced cut-crystal bevel",
            "icon": "diamond",
            "restShape": MaterialShape.Shape.Cookie7Sided,
            "morphShape": MaterialShape.Shape.SoftBurst
        },
        {
            "label": "Matte edge",
            "value": "frosted",
            "desc": "Diffused rim",
            "fullDesc": "Diffused frosted rim",
            "icon": "blur_on",
            "restShape": MaterialShape.Shape.Cookie9Sided,
            "morphShape": MaterialShape.Shape.Sunny
        }
    ]
    readonly property var transparencyPresets: [
        {
            "label": "Frosted glass",
            "value": "frosted",
            "desc": "50% base • 35% layers",
            "icon": "water_drop",
            "restShape": MaterialShape.Shape.Circle,
            "morphShape": MaterialShape.Shape.SoftBurst
        },
        {
            "label": "Subtle",
            "value": "subtle",
            "desc": "85% base • 40% layers",
            "icon": "contrast",
            "restShape": MaterialShape.Shape.Cookie6Sided,
            "morphShape": MaterialShape.Shape.Cookie9Sided
        },
        {
            "label": "Opaque",
            "value": "opaque",
            "desc": "100% solid surfaces",
            "icon": "layers",
            "restShape": MaterialShape.Shape.Cookie4Sided,
            "morphShape": MaterialShape.Shape.Cookie12Sided
        },
        {
            "label": "Custom",
            "value": "custom",
            "desc": "Manual slider control",
            "icon": "tune",
            "restShape": MaterialShape.Shape.Cookie9Sided,
            "morphShape": MaterialShape.Shape.Sunny
        }
    ]
    readonly property string currentTransparencyPreset: {
        if (_selectedTransparencyPreset !== "")
            return _selectedTransparencyPreset
        const b = Math.round(MatusConfig.appearance.baseTransparency * 100)
        const l = Math.round(MatusConfig.appearance.layerTransparency * 100)
        if (b === 50 && l === 35)
            return "frosted"
        if (b === 85 && l === 40)
            return "subtle"
        if (b === 100 && l === 100)
            return "opaque"
        return "custom"
    }
    readonly property bool isCustomTransparency: currentTransparencyPreset === "custom"

    function applySurfaceStyle(style) {
        if (style !== "material" && style !== "liquid")
            return
        MatusConfig.appearance.surfaceStyle = style
        // Auto-nudge opaque inner layers down so cards don't appear solid over glass.
        if (style === "liquid" && MatusConfig.appearance.layerTransparency >= 0.999) {
            MatusConfig.appearance.layerTransparency = 0.35
            MatusLogger.log("Set", "Auto-nudged layer transparency to 0.35 for Liquid Glass")
        }
        MatusLogger.log("Set", "Surface style: " + style)
    }

    function applyTransparencyPreset(preset) {
        _selectedTransparencyPreset = preset
        if (preset === "frosted") {
            MatusConfig.appearance.baseTransparency = 0.50
            MatusConfig.appearance.layerTransparency = 0.35
            MatusLogger.log("Set", "Applied transparency preset: Frosted Glass (50/35)")
        } else if (preset === "subtle") {
            MatusConfig.appearance.baseTransparency = 0.85
            MatusConfig.appearance.layerTransparency = 0.40
            MatusLogger.log("Set", "Applied transparency preset: Subtle (85/40)")
        } else if (preset === "opaque") {
            MatusConfig.appearance.baseTransparency = 1.00
            MatusConfig.appearance.layerTransparency = 1.00
            MatusLogger.log("Set", "Applied transparency preset: Opaque (100/100)")
        } else if (preset === "custom") {
            MatusLogger.log("Set", "Custom transparency mode active")
        }
    }

    title: "Appearance"
    isSubPage: true

    // Section 1: Shell Effects
    HubSectionHeader {
        first: true
        text: "Shell Effects"
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Math.round(10 * Theming.spacingMultiplier)
        rowSpacing: Math.round(10 * Theming.spacingMultiplier)

        // Background Blur Card
        HubToggleCard {
            Layout.fillWidth: true
            tone: root.tone
            enabled: !root._isLiquidMode
            opacity: root._isLiquidMode ? Theming.opacityDisabled : 1.0
            iconName: "blur_on"
            restShape: MaterialShape.Shape.Cookie9Sided
            morphShape: MaterialShape.Shape.Cookie12Sided
            title: "Background blur"
            subtitle: root._isLiquidMode ? "Bypassed while Liquid Glass is active" : "Blur shell surfaces (may reduce performance)"
            checked: MatusConfig.appearance.blurEnabled
            onToggled: function (checked) {
                MatusConfig.appearance.blurEnabled = checked
                MatusLogger.log("Set", "Blur enabled: " + checked)
            }
        }

        // Drop Shadows Card
        HubToggleCard {
            Layout.fillWidth: true
            tone: root.tone
            iconName: "shadow"
            restShape: MaterialShape.Shape.Cookie6Sided
            morphShape: MaterialShape.Shape.Sunny
            title: "Drop shadows"
            subtitle: "Depth elevation behind shell surfaces"
            checked: MatusConfig.appearance.shadowsEnabled
            onToggled: function (checked) {
                MatusConfig.appearance.shadowsEnabled = checked
                MatusLogger.log("Set", "Shadows enabled: " + checked)
            }
        }
    }

    // Section 2: OLED Mode
    HubSectionHeader {
        first: false
        text: "OLED Mode"
    }

    // OLED Mode Toggle Row
    MatusToggleRow {
        configKey: "appearance.oledMode"
        iconName: "dark_mode"
        title: "OLED mode"
        enabled: Theming.oledAllowed || MatusConfig.appearance.oledMode
        subtitle: Theming.oledAllowed ? "All-black surfaces with no transparency, locked to dark theme" : "Switch to a dark-capable colour palette to enable OLED mode"
        checked: MatusConfig.appearance.oledMode
    }

    // Surface pill illustrator: turns pure black when OLED mode is on
    MatusConnectedRect {
        tone: root.tone
        Layout.fillWidth: true
        implicitHeight: Math.round(60 * Theming.paddingMultiplier)

        Rectangle {
            id: oledPill

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Math.round(16 * Theming.paddingMultiplier)
            height: Math.round(28 * Theming.paddingMultiplier)
            radius: height / 2
            color: MatusConfig.appearance.oledMode ? Theming.shellSurface : Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

            Behavior on color {
                MatusColorAnim {}
            }

            MatusText {
                anchors.centerIn: parent
                text: MatusConfig.appearance.oledMode ? "Pure Black Surface" : "Theme Surface Color"
                size: Theming.fontSizeSmallest
                weight: MatusText.Weight.Medium
                color: Theming.surfaceOn
            }
        }
    }

    // Surface Override Scope Row
    MatusConnectedRow {
        active: true
        Layout.fillWidth: true
        interactive: false
        iconName: "layers"
        title: "Surface override scope"
        subtitle: MatusConfig.appearance.oledScope === "matugen" ? "Black surface baked into the matugen-generated palette" : "Black surface applied in the shell only"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Shell only", "Matugen"]
                currentIndex: MatusConfig.appearance.oledScope === "shell" ? 0 : 1
                onSelected: function (index) {
                    MatusConfig.appearance.oledScope = index === 0 ? "shell" : "matugen"
                    MatusLogger.log("Set", "OLED surface scope: " + MatusConfig.appearance.oledScope)
                }
            }
        ]
    }

    // Section 3: Screen Corners
    HubSectionHeader {
        first: false
        text: "Screen Corners"
    }

    // Screen Corners Illustrator
    HubScreenCornersIllustrator {
        tone: root.tone
    }

    MatusConnectedRow {
        interactive: false
        iconName: "crop_square"
        title: "Screen corners"
        active: true
        subtitle: {
            switch (MatusConfig.appearance.screenCornerMode) {
            case 0:
                return "Off (sharp display corners)"
            case 1:
                return "Always visible"
            case 2:
                return "Hidden when fullscreen"
            }
            return "Unknown"
        }

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Off", "Always", "Auto"]
                currentIndex: MatusConfig.appearance.screenCornerMode
                onSelected: function (index) {
                    MatusConfig.appearance.screenCornerMode = index
                    MatusLogger.log("Set", "Screen corner mode: " + index)
                }
            }
        ]
    }

    MatusSliderRow {
        id: cornerRadiusSlider

        connected: true
        Layout.fillWidth: true
        visible: MatusConfig.appearance.screenCornerMode !== 0
        title: "Corner radius"
        subtitle: "Rounded screen corner size"
        iconName: "rounded_corner"
        mode: MatusSliderRow.Mode.Title
        revealActive: root.revealActive
        configKey: "appearance.screenCornerRadius"
        value: MatusConfig.appearance.screenCornerRadius
        minValue: 5
        maxValue: 50
        unit: " px"
        defaultValue: 23
    }

    // Section 4: Surface Style & Transparency
    HubSectionHeader {
        first: false
        text: root._isLiquidMode ? "Surface Style" : "Transparency"
    }

    // Material vs Liquid Glass mode chooser
    HubIllustratorCard {
        id: surfaceStyleCard

        Layout.fillWidth: true
        tone: root.tone
        showHeader: false

        HubOptionGrid {
            Layout.fillWidth: true
            tone: surfaceStyleCard.effTone
            columns: 2
            tileHeight: Math.round(96 * Theming.paddingMultiplier)
            currentValue: MatusConfig.appearance.surfaceStyle
            model: root.surfaceStyleOptions
            useShapeIcon: true
            onSelected: function (value) {
                root.applySurfaceStyle(value)
            }
        }
    }

    // Liquid Glass Preset Chooser (visible only in Liquid Glass mode)
    HubIllustratorCard {
        id: liquidPresetCard

        Layout.fillWidth: true
        visible: root._isLiquidMode
        tone: root.tone
        icon: "water_drop"
        title: "Liquid Glass preset"
        subtitle: MatusConfig.appearance.oledMode ? "OLED mode overrides glass with pure black surfaces" : "Tune refraction depth, blur, and bevel sheen"

        HubOptionGrid {
            Layout.fillWidth: true
            tone: liquidPresetCard.effTone
            columns: 5
            tileHeight: Math.round(96 * Theming.paddingMultiplier)
            currentValue: MatusConfig.appearance.liquidGlassPreset
            model: root.liquidGlassPresets
            useShapeIcon: true
            onSelected: function (value) {
                MatusConfig.appearance.liquidGlassPreset = value
                MatusLogger.log("Set", "Liquid glass preset: " + value)
            }
        }
    }

    // Transparency Preset Chooser Grid (Material mode only)
    HubIllustratorCard {
        id: transparencyCard

        Layout.fillWidth: true
        visible: !root._isLiquidMode
        tone: root.tone
        showHeader: false

        HubOptionGrid {
            Layout.fillWidth: true
            tone: transparencyCard.effTone
            columns: 4
            tileHeight: Math.round(104 * Theming.paddingMultiplier)
            currentValue: root.currentTransparencyPreset
            model: root.transparencyPresets
            useShapeIcon: true
            onSelected: function (value) {
                root.applyTransparencyPreset(value)
            }
        }
    }

    // Custom slider rows only visible when "custom" option is active in Material mode
    MatusSliderRow {
        id: baseTransparencySlider

        connected: true
        Layout.fillWidth: true
        visible: !root._isLiquidMode && root.isCustomTransparency
        title: "Base transparency"
        subtitle: "Status bar, launcher, and panel backgrounds"
        iconName: "dashboard"
        mode: MatusSliderRow.Mode.Title
        revealActive: root.revealActive
        updateOnRelease: true
        value: Math.round(MatusConfig.appearance.baseTransparency * 100)
        minValue: 10
        maxValue: 100
        unit: "%"
        defaultValue: 100
        onSliderValueChanged: function (newValue) {
            root._selectedTransparencyPreset = "custom"
            MatusConfig.appearance.baseTransparency = Math.round(newValue) / 100
            MatusLogger.log("Set", "Base transparency: " + MatusConfig.appearance.baseTransparency)
        }
        onResetClicked: {
            root._selectedTransparencyPreset = "custom"
            MatusConfig.appearance.baseTransparency = 1.0
            MatusLogger.log("Set", "Base transparency reset to " + MatusConfig.appearance.baseTransparency)
        }
    }

    MatusSliderRow {
        id: layerTransparencySlider

        connected: true
        Layout.fillWidth: true
        visible: root._isLiquidMode || root.isCustomTransparency
        title: "Layers transparency"
        subtitle: root._isLiquidMode ? "Inner cards, pills, and rows over Liquid Glass" : "Pills, buttons, and row interface backgrounds"
        iconName: "layers"
        mode: MatusSliderRow.Mode.Title
        revealActive: root.revealActive
        updateOnRelease: true
        value: Math.round(MatusConfig.appearance.layerTransparency * 100)
        minValue: 0
        maxValue: 100
        unit: "%"
        defaultValue: 100
        onSliderValueChanged: function (newValue) {
            if (!root._isLiquidMode)
                root._selectedTransparencyPreset = "custom"
            MatusConfig.appearance.layerTransparency = Math.round(newValue) / 100
            MatusLogger.log("Set", "Layers transparency: " + MatusConfig.appearance.layerTransparency)
        }
        onResetClicked: {
            if (!root._isLiquidMode)
                root._selectedTransparencyPreset = "custom"
            MatusConfig.appearance.layerTransparency = root._isLiquidMode ? 0.35 : 1.0
            MatusLogger.log("Set", "Layers transparency reset to " + MatusConfig.appearance.layerTransparency)
        }
    }

    // Section 5: Surface Borders / Liquid Glass Rim & Reflections
    HubSectionHeader {
        first: false
        text: root._isLiquidMode ? "Rim & Reflections" : "Surface Borders"
    }

    MatusToggleRow {
        visible: !root._isLiquidMode
        configKey: "appearance.shellBorderEnabled"
        iconName: "border_outer"
        title: "Shell surface borders"
        subtitle: "Draw an outline around bars, drawers, popouts, and overlays"
        checked: MatusConfig.appearance.shellBorderEnabled
    }

    MatusStepperRow {
        id: borderWidthStepper

        Layout.fillWidth: true
        visible: !root._isLiquidMode && MatusConfig.appearance.shellBorderEnabled
        title: "Border thickness"
        subtitle: "Outline stroke width on shell surfaces"
        iconName: "line_weight"
        configKey: "appearance.shellBorderWidth"
        defaultValue: 2
        value: Math.max(1, Math.min(4, Math.round(MatusConfig.appearance.shellBorderWidth)))
        from: 1
        to: 4
        stepSize: 1
        suffix: " px"
    }

    MatusStepperRow {
        id: borderOpacityStepper

        Layout.fillWidth: true
        visible: !root._isLiquidMode && MatusConfig.appearance.shellBorderEnabled
        title: "Border opacity"
        subtitle: "Transparency of the shell surface outline"
        iconName: "opacity"
        defaultValue: 30
        value: Math.round(MatusConfig.appearance.shellBorderOpacity * 100)
        from: 0
        to: 100
        stepSize: 10
        suffix: "%"
        onValueModified: function (newValue) {
            MatusConfig.appearance.shellBorderOpacity = Math.round(newValue) / 100
            MatusLogger.log("Set", "Shell border opacity: " + MatusConfig.appearance.shellBorderOpacity)
        }
        onResetClicked: {
            MatusConfig.appearance.shellBorderOpacity = 0.3
            MatusLogger.log("Set", "Shell border opacity reset to 0.3")
        }
    }

    HubIllustratorCard {
        id: borderColorCard

        Layout.fillWidth: true
        visible: !root._isLiquidMode && MatusConfig.appearance.shellBorderEnabled
        tone: root.tone
        icon: "palette"
        title: "Border colour"
        subtitle: Theming.shellBorderColorRoles.find(role => role.role === MatusConfig.appearance.shellBorderColor)?.label ?? "Primary"

        // Swatch option grid — every role tile previews its resolved border colour
        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: Math.round(10 * Theming.spacingMultiplier)
            rowSpacing: Math.round(10 * Theming.spacingMultiplier)

            Repeater {
                model: Theming.shellBorderColorRoles

                delegate: GridTile {
                    id: borderSwatchTile

                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(84 * Theming.paddingMultiplier)
                    tone: borderColorCard.effTone
                    active: MatusConfig.appearance.shellBorderColor === modelData.role
                    onClicked: {
                        MatusConfig.appearance.shellBorderColor = modelData.role
                        MatusLogger.log("Set", "Shell border colour: " + modelData.role)
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusColorSwatch {
                            anchors.horizontalCenter: parent.horizontalCenter
                            colors: [Theming.resolveShellBorderColor(borderSwatchTile.modelData.role)]
                        }

                        MatusText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: borderSwatchTile.modelData.label
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.Medium
                            color: borderSwatchTile.active ? borderColorCard.effTone.accOn : borderColorCard.effTone.on

                            Behavior on color {
                                MatusColorAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Liquid Glass Rim & Reflections controls
    MatusToggleRow {
        visible: root._isLiquidMode
        configKey: "appearance.liquidGlassRimEnabled"
        iconName: "flare"
        title: "Glass rim & reflections"
        subtitle: "Specular highlight, hairline edge, and bottom lip on Liquid Glass surfaces"
        checked: MatusConfig.appearance.liquidGlassRimEnabled
    }

    HubIllustratorCard {
        id: liquidRimStyleCard

        Layout.fillWidth: true
        visible: root._isLiquidMode && MatusConfig.appearance.liquidGlassRimEnabled
        tone: root.tone
        icon: "auto_awesome"
        title: "Rim style"
        subtitle: root.liquidGlassRimStyles.find(style => style.value === MatusConfig.appearance.liquidGlassRimStyle)?.fullDesc ?? "Top-lit reflection & glass lip"

        HubOptionGrid {
            Layout.fillWidth: true
            tone: liquidRimStyleCard.effTone
            columns: 5
            tileHeight: Math.round(96 * Theming.paddingMultiplier)
            currentValue: MatusConfig.appearance.liquidGlassRimStyle
            model: root.liquidGlassRimStyles
            useShapeIcon: true
            onSelected: function (value) {
                MatusConfig.appearance.liquidGlassRimStyle = value
                MatusLogger.log("Set", "Liquid glass rim style: " + value)
            }
        }
    }

    MatusStepperRow {
        id: liquidRimWidthStepper

        Layout.fillWidth: true
        visible: root._isLiquidMode && MatusConfig.appearance.liquidGlassRimEnabled
        title: "Rim thickness"
        subtitle: "Specular edge width on Liquid Glass surfaces"
        iconName: "line_weight"
        configKey: "appearance.liquidGlassRimWidth"
        defaultValue: 1
        value: Math.max(1, Math.min(3, Math.round(MatusConfig.appearance.liquidGlassRimWidth)))
        from: 1
        to: 3
        stepSize: 1
        suffix: " px"
    }

    MatusSliderRow {
        id: liquidRimStrengthSlider

        connected: true
        Layout.fillWidth: true
        visible: root._isLiquidMode && MatusConfig.appearance.liquidGlassRimEnabled
        title: "Reflection intensity"
        subtitle: "Strength of the specular rim, hairline, and bottom lip"
        iconName: "brightness_6"
        mode: MatusSliderRow.Mode.Title
        revealActive: root.revealActive
        value: Math.round(MatusConfig.appearance.liquidGlassRimStrength * 100)
        minValue: 0
        maxValue: 200
        unit: "%"
        defaultValue: 100
        onSliderValueChanged: function (newValue) {
            MatusConfig.appearance.liquidGlassRimStrength = Math.round(newValue) / 100
            MatusLogger.log("Set", "Liquid glass rim strength: " + MatusConfig.appearance.liquidGlassRimStrength)
        }
        onResetClicked: {
            MatusConfig.appearance.liquidGlassRimStrength = 1.0
            MatusLogger.log("Set", "Liquid glass rim strength reset to 1.0")
        }
    }

    HubIllustratorCard {
        id: liquidRimColorCard

        Layout.fillWidth: true
        visible: root._isLiquidMode && MatusConfig.appearance.liquidGlassRimEnabled
        tone: root.tone
        icon: "palette"
        title: "Rim colour"
        subtitle: Theming.liquidGlassRimColorRoles.find(role => role.role === MatusConfig.appearance.liquidGlassRimColor)?.label ?? "White"

        // Swatch option grid — every role tile previews its resolved rim colour
        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: Math.round(10 * Theming.spacingMultiplier)
            rowSpacing: Math.round(10 * Theming.spacingMultiplier)

            Repeater {
                model: Theming.liquidGlassRimColorRoles

                delegate: GridTile {
                    id: rimSwatchTile

                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(84 * Theming.paddingMultiplier)
                    tone: liquidRimColorCard.effTone
                    active: MatusConfig.appearance.liquidGlassRimColor === modelData.role
                    onClicked: {
                        MatusConfig.appearance.liquidGlassRimColor = modelData.role
                        MatusLogger.log("Set", "Liquid glass rim colour: " + modelData.role)
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusColorSwatch {
                            anchors.horizontalCenter: parent.horizontalCenter
                            colors: [Theming.resolveLiquidGlassRimColor(rimSwatchTile.modelData.role)]
                        }

                        MatusText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: rimSwatchTile.modelData.label
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.Medium
                            color: rimSwatchTile.active ? liquidRimColorCard.effTone.accOn : liquidRimColorCard.effTone.on

                            Behavior on color {
                                MatusColorAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Section 6: Animation
    HubSectionHeader {
        first: false
        text: "Animation"
    }

    // Animation Illustrator with fast continuous MaterialShape morphing
    HubAnimationIllustrator {
        tone: root.tone
        pageShown: root.revealActive
    }

    MatusToggleRow {
        configKey: "animation.overshootEnabled"
        iconName: "animation"
        title: "M3's Expressive motion"
        subtitle: "Bouncy spatial curves with overshoot"
        active: MatusConfig.animation.overshootEnabled
        checked: MatusConfig.animation.overshootEnabled
    }

    MatusSliderRow {
        id: strengthSlider

        connected: true
        Layout.fillWidth: true
        enabled: MatusConfig.animation.overshootEnabled
        active: MatusConfig.animation.overshootEnabled
        title: "Overshoot strength"
        subtitle: "How bouncy the expressive motion feels"
        iconName: "motion_blur"
        revealActive: root.revealActive
        configKey: "animation.overshootStrength"
        value: MatusConfig.animation.overshootStrength
        minValue: 0
        maxValue: 200
        unit: " %"
        defaultValue: 100
    }

    MatusSliderRow {
        id: durationSlider

        connected: true
        Layout.fillWidth: true
        title: "Duration scale"
        subtitle: "Lower is faster animation, higher is slower animation"
        iconName: "speed"
        revealActive: root.revealActive
        configKey: "animation.speedScale"
        value: MatusConfig.animation.speedScale
        minValue: 50
        maxValue: 200
        unit: " %"
        defaultValue: 100
    }

    // Section 6: Motion
    HubSectionHeader {
        first: false
        text: "Motion"
    }

    HubJellyIllustrator {
        tone: root.tone
        pageShown: root.revealActive
    }

    MatusSliderRow {
        connected: true
        Layout.fillWidth: true
        title: "Deform scale"
        subtitle: "How bouncy the blob jelly effect feels"
        iconName: "waves"
        revealActive: root.revealActive
        configKey: "animation.jellyStrength"
        value: MatusConfig.animation.jellyStrength
        minValue: 0
        maxValue: 200
        unit: " %"
        defaultValue: 100
    }

    // Section 8: Font
    HubSectionHeader {
        first: false
        text: "Font"
    }

    MatusStepperRow {
        title: "Font size"
        subtitle: "Scale all text sizes"
        iconName: "text_fields"
        configKey: "appearance.fontScale"
        defaultValue: 5
        value: MatusConfig.appearance.fontScale
        from: 0
        to: 10
        stepSize: 1
    }

    MatusConnectedRow {
        Layout.fillWidth: true
        interactive: false
        active: true
        iconName: "font_download"
        title: "Font style"
        subtitle: {
            switch (MatusConfig.appearance.fontStyle) {
            case "normal":
                return "Classic clean proportions across all sizes"
            case "thick":
                return "Heavier, bolder letterforms across all sizes"
            default:
                return "Soft rounded headings with crisp body text"
            }
        }

        rightChildren: [
            MatusConnectedButton {
                readonly property var _styles: ["round", "normal", "thick"]

                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Round", "Normal", "Thick"]
                currentIndex: Math.max(0, _styles.indexOf(MatusConfig.appearance.fontStyle))
                onSelected: function (index) {
                    MatusConfig.appearance.fontStyle = _styles[index]
                    MatusLogger.log("Set", "Font style: " + MatusConfig.appearance.fontStyle)
                }
            }
        ]
    }

    // Section 9: Scaling
    HubSectionHeader {
        first: false
        text: "Scaling"
    }

    MatusStepperRow {
        title: "Padding"
        subtitle: "Scale component sizes and heights"
        iconName: "padding"
        configKey: "appearance.paddingScale"
        defaultValue: 5
        value: MatusConfig.appearance.paddingScale
        from: 0
        to: 10
        stepSize: 1
    }

    MatusStepperRow {
        title: "Spacing"
        subtitle: "Scale gaps and margins"
        iconName: "aspect_ratio"
        configKey: "appearance.spacingScale"
        defaultValue: 5
        value: MatusConfig.appearance.spacingScale
        from: 0
        to: 10
        stepSize: 1
    }

    MatusStepperRow {
        title: "Corner roundness"
        subtitle: "Scale border radius (0 = sharp)"
        iconName: "rounded_corner"
        configKey: "appearance.radiusScale"
        defaultValue: 5
        value: MatusConfig.appearance.radiusScale
        from: 0
        to: 10
        stepSize: 1
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    // Scheme presets with fallback swatch triples until matugen responds
    readonly property var schemeTypes: [
        {
            "value": "scheme-tonal-spot",
            "text": "Tonal spot",
            "colors": ["#A8C8FF", "#0B57D0", "#1D2024"]
        },
        {
            "value": "scheme-content",
            "text": "Content",
            "colors": ["#FFB59A", "#8F4C38", "#221A17"]
        },
        {
            "value": "scheme-expressive",
            "text": "Expressive",
            "colors": ["#FFB1C0", "#8E4957", "#231920"]
        },
        {
            "value": "scheme-fidelity",
            "text": "Fidelity",
            "colors": ["#AFC9FF", "#3A6EA5", "#1A2028"]
        },
        {
            "value": "scheme-fruit-salad",
            "text": "Fruit salad",
            "colors": ["#FFC0AE", "#98402F", "#241A16"]
        },
        {
            "value": "scheme-monochrome",
            "text": "Monochrome",
            "colors": ["#E2E2E5", "#5A5B5E", "#1E2021"]
        },
        {
            "value": "scheme-neutral",
            "text": "Neutral",
            "colors": ["#BCC8DC", "#5B5E67", "#1B2025"]
        },
        {
            "value": "scheme-rainbow",
            "text": "Rainbow",
            "colors": ["#FFB4AB", "#633B48", "#211518"]
        },
        {
            "value": "scheme-vibrant",
            "text": "Vibrant",
            "colors": ["#CFBCFF", "#4F378B", "#201B2E"]
        },
        {
            "value": "scheme-smart",
            "text": "Smart",
            "colors": ["#4285F4", "#174EA6", "#1D2024"]
        }
    ]

    // ColorPaletteGrid model, live dry-run trio once the matugen scheme batch
    readonly property var schemeModel: schemeTypes.map(function (t) {
        var s = MatusMatugenService.schemeSwatchFor(t.value)
        return {
            "text": t.text,
            "value": t.value,
            "colors": s.length === 3 ? s : t.colors
        }
    })

    readonly property var _customModel: {
        var _dep = Theming.currentTheme + (Theming.oledMode ? "1" : "0")
        return MatusMatugenService.customSchemes.map(function (item) {
            return {
                "text": item.name,
                "value": item.id,
                "colors": MatusMatugenService.customSwatchFor(item.id),
                "disabled": Theming.oledMode && !item.hasDark
            }
        })
    }

    readonly property bool _storedCustomSupportsDark: {
        var _dep = MatusMatugenService.customSchemes
        var entry = MatusMatugenService.customSchemeById(MatusConfig.theme.customScheme)
        return entry ? entry.hasDark === true : true
    }

    readonly property var _sourceModel: [
        {
            "value": "wallpaper",
            "label": "Dynamic",
            "desc": MatusConfig.wallpaper.enabled ? "Colours from wallpaper" : "Wallpaper manager disabled",
            "icon": "wallpaper",
            "disabled": !MatusConfig.wallpaper.enabled
        },
        {
            "value": "custom",
            "label": "Custom",
            "desc": (Theming.oledMode && !root._storedCustomSupportsDark) ? "Saved palette is light-only (disable OLED)" : "Curated & custom JSON palettes",
            "icon": "palette",
            "disabled": Theming.oledMode && !root._storedCustomSupportsDark
        }
    ]

    function typeLabel(value) {
        for (var i = 0; i < schemeTypes.length; i++) {
            if (schemeTypes[i].value === value)
                return schemeTypes[i].text
        }
        return value
    }

    title: "Colors and Theme"
    isSubPage: true

    pinnedHeader: HubPaletteBarcode {
        tone: root.tone
        transparentBg: false
    }

    // Color Source Selector (Dynamic wallpaper vs Custom palettes)
    MatusConnectedRow {
        tone: root.tone
        active: true
        interactive: false
        iconName: "style"
        title: "Colour source"
        subtitle: Theming.isCustomSource ? "Custom · " + (Theming.customSchemeLabel || MatusConfig.theme.customScheme) : "Dynamic · Wallpaper colours"
    }

    MatusConnectedRect {
        tone: root.tone
        Layout.fillWidth: true
        implicitHeight: sourceOptionGrid.implicitHeight + Math.round(20 * Theming.paddingMultiplier)

        HubOptionGrid {
            id: sourceOptionGrid

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Math.round(12 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(12 * Theming.paddingMultiplier)
            tone: root.tone
            columns: 2
            tileHeight: Math.round(92 * Theming.paddingMultiplier)
            useShapeIcon: true
            model: root._sourceModel
            currentValue: MatusConfig.theme.source
            onSelected: function (value) {
                if (value === "wallpaper")
                    MatusMatugenService.selectDynamicSource()
                else
                    MatusMatugenService.selectCustomScheme(MatusConfig.theme.customScheme)
            }
        }
    }

    MatusConnectedRow {
        enabled: Theming.canRecolor
        active: Theming.canRecolor
        interactive: false
        iconName: "palette"
        title: "Theme mode"
        subtitle: {
            if (Theming.oledMode)
                return "OLED · Dark"
            if (Theming.isCustomSource) {
                if (!Theming.supportsLight)
                    return "Dark · Dark-only palette"
                if (!Theming.supportsDark)
                    return "Light · Light-only palette"
                return Theming.effectiveMode === "light" ? "Light" : "Dark"
            }
            if (MatusConfig.theme.mode === "smart")
                return "Smart · " + (Theming.currentTheme === "dark" ? "Dark" : "Light")
            return MatusConfig.theme.mode === "light" ? "Light" : "Dark"
        }
    }

    // Theme Mode Selector — expressive visual preview tiles
    MatusConnectedRect {
        tone: root.tone
        Layout.fillWidth: true
        implicitHeight: Math.round(165 * Theming.paddingMultiplier)
        enabled: Theming.canRecolor && !Theming.oledMode

        GridLayout {
            anchors.fill: parent
            anchors.margins: Math.round(12 * Theming.paddingMultiplier)
            columns: 3
            columnSpacing: Math.round(8 * Theming.spacingMultiplier)

            // Dark Mode Tile
            GridTile {
                id: darkTile

                Layout.fillWidth: true
                Layout.fillHeight: true
                tone: root.tone
                enabled: Theming.supportsDark
                clickEnabled: Theming.supportsDark
                opacity: Theming.supportsDark ? 1.0 : Theming.opacityDisabled
                active: Theming.isCustomSource ? (Theming.effectiveMode === "dark") : (MatusConfig.theme.mode === "dark")
                onClicked: Theming.setThemeMode("dark")

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(10 * Theming.paddingMultiplier)
                    spacing: Math.round(8 * Theming.spacingMultiplier)

                    ThemePreviewCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        colors: Theming.darkColors
                        iconName: "dark_mode"
                    }

                    // Mode Label
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theming.spacingSm

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            MatusText {
                                text: "Dark"
                                color: darkTile.active ? (root.tone ? root.tone.accOn : Theming.secondaryContainerOn) : (root.tone ? root.tone.on : Theming.surfaceOn)
                                size: Theming.fontSizeNormal
                                weight: MatusText.Weight.DemiBold

                                Behavior on color {
                                    MatusColorAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }
                            }

                            MatusText {
                                text: "Always dark surfaces"
                                color: darkTile.active ? (root.tone ? root.tone.accOn : Theming.secondaryContainerOn) : (root.tone ? root.tone.on : Theming.surfaceVariantOn)
                                size: Theming.fontSizeSmallest
                                weight: MatusText.Weight.Regular
                                opacity: 0.8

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

            // Light Mode Tile
            GridTile {
                id: lightTile

                Layout.fillWidth: true
                Layout.fillHeight: true
                tone: root.tone
                enabled: Theming.supportsLight
                clickEnabled: Theming.supportsLight
                opacity: Theming.supportsLight ? 1.0 : Theming.opacityDisabled
                active: Theming.isCustomSource ? (Theming.effectiveMode === "light") : (MatusConfig.theme.mode === "light")
                onClicked: Theming.setThemeMode("light")

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(10 * Theming.paddingMultiplier)
                    spacing: Math.round(8 * Theming.spacingMultiplier)

                    ThemePreviewCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        colors: Theming.lightColors
                        iconName: "light_mode"
                        fallbackSurface: Theming.inverseSurface
                        fallbackPrimary: Theming.inversePrimary
                        fallbackOnPrimary: Theming.surface
                        fallbackSurfaceContainerHigh: Theming.surface
                    }

                    // Mode Label
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theming.spacingSm

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            MatusText {
                                text: "Light"
                                color: lightTile.active ? (root.tone ? root.tone.accOn : Theming.secondaryContainerOn) : (root.tone ? root.tone.on : Theming.surfaceOn)
                                size: Theming.fontSizeNormal
                                weight: MatusText.Weight.DemiBold

                                Behavior on color {
                                    MatusColorAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }
                            }

                            MatusText {
                                text: "Always light surfaces"
                                color: lightTile.active ? (root.tone ? root.tone.accOn : Theming.secondaryContainerOn) : (root.tone ? root.tone.on : Theming.surfaceVariantOn)
                                size: Theming.fontSizeSmallest
                                weight: MatusText.Weight.Regular
                                opacity: 0.8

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

            // Smart Mode Tile
            GridTile {
                id: smartTile

                Layout.fillWidth: true
                Layout.fillHeight: true
                tone: root.tone
                enabled: !Theming.isCustomSource
                clickEnabled: !Theming.isCustomSource
                opacity: !Theming.isCustomSource ? 1.0 : Theming.opacityDisabled
                active: !Theming.isCustomSource && MatusConfig.theme.mode === "smart"
                onClicked: Theming.setThemeMode("smart")

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(10 * Theming.paddingMultiplier)
                    spacing: Math.round(8 * Theming.spacingMultiplier)

                    // Miniature Split Dark/Light Theme Preview
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Math.round(12 * Theming.radiusMultiplier)
                        color: Theming.darkColors.surface || Theming.surface
                        clip: true

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            // Left half: Dark Preview
                            ThemePreviewCard {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: Math.round(12 * Theming.radiusMultiplier)
                                compact: true
                                colors: Theming.darkColors
                                iconName: "dark_mode"
                            }

                            // Center hairline divider with floating "auto_mode" pill / badge
                            Rectangle {
                                Layout.fillHeight: true
                                width: 1
                                color: Theming.withAlpha(Theming.outlineVariant, 0.3)
                                z: 2

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.round(24 * Theming.paddingMultiplier)
                                    height: width
                                    radius: width / 2
                                    color: root.tone ? root.tone.acc : Theming.primary

                                    MatusIcon {
                                        anchors.centerIn: parent
                                        text: "auto_mode"
                                        font.pixelSize: Math.round(13 * Theming.fontMultiplier)
                                        color: root.tone ? root.tone.accOn : Theming.primaryOn
                                    }
                                }
                            }

                            // Right half: Light Preview
                            ThemePreviewCard {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                topLeftRadius: 0
                                bottomLeftRadius: 0
                                topRightRadius: Math.round(12 * Theming.radiusMultiplier)
                                bottomRightRadius: Math.round(12 * Theming.radiusMultiplier)
                                compact: true
                                colors: Theming.lightColors
                                iconName: "light_mode"
                                fallbackSurface: Theming.inverseSurface
                                fallbackPrimary: Theming.inversePrimary
                                fallbackOnPrimary: Theming.surface
                                fallbackSurfaceContainerHigh: Theming.surface
                            }
                        }
                    }

                    // Mode Label
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theming.spacingSm

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            MatusText {
                                text: "Smart"
                                color: smartTile.active ? (root.tone ? root.tone.accOn : Theming.secondaryContainerOn) : (root.tone ? root.tone.on : Theming.surfaceOn)
                                size: Theming.fontSizeNormal
                                weight: MatusText.Weight.DemiBold

                                Behavior on color {
                                    MatusColorAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }
                            }

                            MatusText {
                                text: "Auto based on wallpaper lightness"
                                color: smartTile.active ? (root.tone ? root.tone.accOn : Theming.secondaryContainerOn) : (root.tone ? root.tone.on : Theming.surfaceVariantOn)
                                size: Theming.fontSizeSmallest
                                weight: MatusText.Weight.Regular
                                opacity: 0.8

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
    }

    // Source Color Selector (Dynamic mode only)
    MatusConnectedRow {
        tone: root.tone
        visible: !Theming.isCustomSource
        enabled: MatusConfig.wallpaper.enabled
        active: MatusConfig.wallpaper.enabled
        interactive: false
        iconName: "colorize"
        title: "Source color"
        subtitle: "Color " + (MatusMatugenService.sourceIndex + 1)
    }

    MatusConnectedRect {
        tone: root.tone
        visible: !Theming.isCustomSource
        Layout.fillWidth: true
        implicitHeight: Math.round(122 * Theming.paddingMultiplier)
        enabled: MatusConfig.wallpaper.enabled

        Component.onCompleted: MatusMatugenService.ensureSourceColors()

        RowLayout {
            anchors.fill: parent
            anchors.margins: Math.round(12 * Theming.paddingMultiplier)
            spacing: Math.round(8 * Theming.spacingMultiplier)

            Repeater {
                model: MatusMatugenService.sourceColors.length

                GridTile {
                    id: srcTile

                    required property int index

                    readonly property var swatch: {
                        var _dep = Theming.currentTheme + MatusConfig.theme.matugenType + MatusMatugenService.sourceTriosType + (MatusMatugenService.sourceTrios ? "" : "")
                        return MatusMatugenService.sourceSwatchFor(srcTile.index)
                    }

                    tone: root.tone
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: MatusMatugenService.sourceIndex === index
                    clickEnabled: swatch.length > 0
                    onClicked: {
                        MatusMatugenService.setSourceIndex(index)
                        MatusLogger.log("Set", "Source color: " + index)
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusColorSwatch {
                            anchors.horizontalCenter: parent.horizontalCenter
                            colors: srcTile.swatch
                        }

                        MatusText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Color " + (srcTile.index + 1)
                            color: srcTile.active ? (root.tone ? root.tone.accOn : Theming.secondaryContainerOn) : (root.tone ? root.tone.on : Theming.surfaceOn)
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.Medium

                            Behavior on color {
                                MatusColorAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }
                        }

                        MatusText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: (MatusMatugenService.sourceColors[srcTile.index] || "").toUpperCase()
                            color: srcTile.active ? (root.tone ? root.tone.accOn : Theming.secondaryContainerOn) : (root.tone ? root.tone.on : Theming.surfaceVariantOn)
                            size: Math.round(10 * Theming.fontMultiplier)
                            weight: MatusText.Weight.Regular
                            opacity: 0.75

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

        MatusSpinner {
            anchors.centerIn: parent
            running: MatusConfig.wallpaper.enabled && !MatusMatugenService.sourceColorsSettled && MatusMatugenService.sourceColors.length === 0
            visible: running
        }

        MaterialWatermark {
            anchors.centerIn: parent
            visible: MatusMatugenService.sourceColors.length === 0 && (MatusMatugenService.sourceColorsSettled || !MatusConfig.wallpaper.enabled)
        }
    }

    // Scheme Type Preview (Dynamic mode only)
    ColorPaletteGrid {
        tone: root.tone
        visible: !Theming.isCustomSource
        enabled: MatusConfig.wallpaper.enabled
        last: !Theming.isCustomSource
        iconName: "invert_colors"
        title: "Scheme type"
        subtitle: root.typeLabel(MatusConfig.theme.matugenType)
        columns: 5
        model: root.schemeModel
        currentKey: MatusConfig.theme.matugenType
        onPicked: function (value) {
            MatusConfig.theme.matugenType = value
            MatusLogger.log("Set", "Scheme type: " + value)
            Theming.recolorRequested()
        }

        Component.onCompleted: MatusMatugenService.ensureSchemePreviews()
    }

    // Custom Colour Palettes (Custom mode only)
    ColorPaletteGrid {
        tone: root.tone
        visible: Theming.isCustomSource
        last: Theming.isCustomSource
        iconName: "palette"
        title: "Custom colours"
        subtitle: Theming.customSchemeLabel || MatusConfig.theme.customScheme
        columns: 5
        model: root._customModel
        currentKey: MatusConfig.theme.customScheme
        onPicked: function (value) {
            MatusMatugenService.selectCustomScheme(value)
        }

        Component.onCompleted: MatusMatugenService.refreshCustomSchemes()
    }

    // Icon Theme Section
    IconThemeSettings {
        tone: root.tone
    }

    // Inline reusable theme mode preview card
    component ThemePreviewCard: Rectangle {
        id: cardRoot

        property var colors: null
        property string iconName: "dark_mode"
        property color fallbackSurface: Theming.surface
        property color fallbackPrimaryContainer: Theming.primaryContainer
        property color fallbackOnPrimaryContainer: Theming.primaryContainerOn
        property color fallbackPrimary: Theming.primary
        property color fallbackOnPrimary: Theming.primaryOn
        property color fallbackSurfaceContainerHigh: Theming.surfaceContainerHigh
        property color fallbackSecondary: Theming.secondary
        property color fallbackTertiary: Theming.tertiary
        property bool compact: false

        radius: Math.round(12 * Theming.radiusMultiplier)
        color: (cardRoot.colors && cardRoot.colors.surface) || cardRoot.fallbackSurface
        clip: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.round(10 * Theming.paddingMultiplier)
            spacing: Math.round(8 * Theming.spacingMultiplier)

            // Top Row: Theme Icon Container + Action Pill
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * Theming.spacingMultiplier)

                Rectangle {
                    width: Math.round(28 * Theming.paddingMultiplier)
                    height: width
                    radius: Math.round(8 * Theming.radiusMultiplier)
                    color: (cardRoot.colors && cardRoot.colors.primary_container) || cardRoot.fallbackPrimaryContainer

                    MatusIcon {
                        anchors.centerIn: parent
                        text: cardRoot.iconName
                        font.pixelSize: Theming.iconSizeSm
                        color: (cardRoot.colors && cardRoot.colors.on_primary_container) || cardRoot.fallbackOnPrimaryContainer
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: !cardRoot.compact
                    height: Math.round(22 * Theming.paddingMultiplier)
                    width: Math.round(48 * Theming.paddingMultiplier)
                    radius: height / 2
                    color: (cardRoot.colors && cardRoot.colors.primary) || cardRoot.fallbackPrimary

                    MatusText {
                        anchors.centerIn: parent
                        text: "Aa"
                        size: Theming.fontSizeSmallest
                        weight: MatusText.Weight.DemiBold
                        color: (cardRoot.colors && cardRoot.colors.on_primary) || cardRoot.fallbackOnPrimary
                    }
                }
            }

            // Bottom: M3 Surface Container card with secondary accent bar & tertiary dot
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Math.round(8 * Theming.radiusMultiplier)
                color: (cardRoot.colors && cardRoot.colors.surface_container_high) || cardRoot.fallbackSurfaceContainerHigh

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round((cardRoot.compact ? 8 : 10) * Theming.paddingMultiplier)
                    anchors.rightMargin: Math.round((cardRoot.compact ? 8 : 10) * Theming.paddingMultiplier)
                    spacing: Math.round(8 * Theming.spacingMultiplier)

                    Rectangle {
                        width: Math.round((cardRoot.compact ? 28 : 44) * Theming.paddingMultiplier)
                        height: Math.round(6 * Theming.paddingMultiplier)
                        radius: height / 2
                        color: (cardRoot.colors && cardRoot.colors.secondary) || cardRoot.fallbackSecondary
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        visible: !cardRoot.compact
                        width: Math.round(8 * Theming.paddingMultiplier)
                        height: width
                        radius: width / 2
                        color: (cardRoot.colors && cardRoot.colors.tertiary) || cardRoot.fallbackTertiary
                    }
                }
            }
        }
    }
}

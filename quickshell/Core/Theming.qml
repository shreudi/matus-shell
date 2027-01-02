pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell.Io
import qs.Services

// Design token singleton: colors, typography, scale multipliers, and dimensions.
Item {
    id: root

    // Active mode ("dark"/"light"), locked to "dark" in OLED mode.
    property string currentTheme: "dark"
    readonly property bool isDark: currentTheme === "dark"

    readonly property bool oledMode: MatusConfig.appearance.oledMode
    // "shell" patches shell tokens only; "matugen" also bakes black into palette generation.
    readonly property bool oledMatugenScope: oledMode && MatusConfig.appearance.oledScope === "matugen"

    readonly property bool isCustomSource: MatusConfig.theme.source === "custom"
    readonly property bool canRecolor: isCustomSource || MatusConfig.wallpaper.enabled

    // Synced by MatusMatugenService for the active custom palette.
    property bool customSupportsDark: true
    property bool customSupportsLight: true
    property string customSchemeLabel: ""

    readonly property bool supportsDark: !isCustomSource || customSupportsDark
    readonly property bool supportsLight: !isCustomSource || customSupportsLight
    readonly property bool oledAllowed: !isCustomSource || customSupportsDark

    // Mode passed to matugen (OLED forces dark; single-mode custom locks to its mode).
    readonly property string effectiveMode: {
        if (oledMode)
            return "dark"
        if (isCustomSource) {
            if (!customSupportsDark && customSupportsLight)
                return "light"
            if (customSupportsDark && !customSupportsLight)
                return "dark"
            const chosen = overrideMode.length > 0 ? overrideMode : MatusConfig.theme.mode
            return chosen === "smart" ? currentTheme : chosen
        }
        return overrideMode.length > 0 ? overrideMode : MatusConfig.theme.mode
    }

    // 1:1 mapping of M3 palette JSON roles; do not consume Theming.colors.* directly.
    readonly property color primary: colors.primary
    readonly property color primaryOn: colors.on_primary
    readonly property color primaryContainer: adaptContainer(colors.primary_container)
    readonly property color primaryContainerOn: colors.on_primary_container
    readonly property color primaryFixed: colors.primary_fixed
    readonly property color primaryFixedDim: colors.primary_fixed_dim
    readonly property color onPrimaryFixed: colors.on_primary_fixed
    readonly property color onPrimaryFixedVariant: colors.on_primary_fixed_variant

    readonly property color secondary: colors.secondary
    readonly property color secondaryOn: colors.on_secondary
    readonly property color secondaryContainer: adaptContainer(colors.secondary_container)
    readonly property color secondaryContainerOn: colors.on_secondary_container
    readonly property color secondaryFixed: colors.secondary_fixed
    readonly property color secondaryFixedDim: colors.secondary_fixed_dim
    readonly property color onSecondaryFixed: colors.on_secondary_fixed
    readonly property color onSecondaryFixedVariant: colors.on_secondary_fixed_variant

    readonly property color tertiary: colors.tertiary
    readonly property color tertiaryOn: colors.on_tertiary
    readonly property color tertiaryContainer: adaptContainer(colors.tertiary_container)
    readonly property color tertiaryContainerOn: colors.on_tertiary_container
    readonly property color tertiaryFixed: colors.tertiary_fixed
    readonly property color tertiaryFixedDim: colors.tertiary_fixed_dim
    readonly property color onTertiaryFixed: colors.on_tertiary_fixed
    readonly property color onTertiaryFixedVariant: colors.on_tertiary_fixed_variant

    // Force surface to pure black shell-side so OLED toggle is instant.
    readonly property color surface: oledMode ? "#000000" : colors.surface
    readonly property color surfaceOn: colors.on_surface
    readonly property color surfaceVariant: colors.surface_variant
    readonly property color surfaceVariantOn: colors.on_surface_variant

    readonly property color surfaceContainerLowest: colors.surface_container_lowest
    readonly property color surfaceContainerLow: colors.surface_container_low
    readonly property color surfaceContainer: colors.surface_container
    readonly property color surfaceContainerHigh: colors.surface_container_high
    readonly property color surfaceContainerHighest: colors.surface_container_highest

    readonly property color surfaceBright: colors.surface_bright
    readonly property color surfaceDim: colors.surface_dim
    readonly property color surfaceTint: colors.surface_tint

    readonly property color inversePrimary: colors.inverse_primary
    readonly property color inverseSurface: colors.inverse_surface
    readonly property color inverseOnSurface: colors.inverse_on_surface

    readonly property color outline: colors.outline
    readonly property color outlineVariant: colors.outline_variant

    readonly property color error: colors.error
    readonly property color errorOn: colors.on_error
    readonly property color errorContainer: colors.error_container
    readonly property color errorContainerOn: colors.on_error_container

    readonly property color scrim: colors.scrim
    readonly property color shadow: colors.shadow
    readonly property color background: colors.background
    readonly property color backgroundOn: colors.on_background

    readonly property color barGroupColor: resolveBarGroupColor(MatusConfig.bar.groupColor)

    // Liquid Glass surface mode and lens recipe tokens (OLED always overrides to solid black).
    readonly property bool liquidGlassActive: !oledMode && MatusConfig.appearance.surfaceStyle === "liquid"
    readonly property string liquidGlassPreset: MatusConfig.appearance.liquidGlass.preset
    readonly property var _liquidFactory: ({
            "blur": 13,
            "tint": 0,
            "bevel": 64,
            "depth": 210,
            "ior": 152,
            "dispersion": 40,
            "bulge": 5,
            "adapt": 35,
            "rim": 100
        })
    readonly property var _liquidPresets: ({
            "liquid": ({}),
            "clear": {
                "blur": 4,
                "tint": 16,
                "adapt": 60
            },
            "soft": {
                "blur": 30,
                "tint": 44,
                "dispersion": 20
            },
            "frosted": {
                "blur": 48,
                "tint": 54,
                "depth": 140,
                "dispersion": 0,
                "bulge": 0
            },
            "drop": {
                "blur": 8,
                "bevel": 96,
                "depth": 260,
                "ior": 170,
                "bulge": 9
            }
        })
    readonly property var _liquidRecipe: Object.assign({}, _liquidFactory, _liquidPresets[liquidGlassPreset] ?? ({}))
    readonly property real liquidBlur: _liquidRecipe.blur
    readonly property int liquidAutoTintPercent: isDark ? 30 : 36
    readonly property int liquidTintPercent: _liquidRecipe.tint > 0 ? _liquidRecipe.tint : liquidAutoTintPercent
    readonly property real liquidTint: liquidTintPercent / 100.0
    readonly property real liquidBevel: _liquidRecipe.bevel
    readonly property real liquidDepth: _liquidRecipe.depth
    readonly property real liquidIor: _liquidRecipe.ior / 100.0
    readonly property real liquidStrength: 1.0 - 1.0 / liquidIor
    readonly property real liquidDispersion: _liquidRecipe.dispersion / 100.0
    readonly property real liquidBulge: _liquidRecipe.bulge / 100.0
    readonly property real liquidAdapt: _liquidRecipe.adapt / 100.0
    readonly property var liquidGlassRimColorRoles: [
        {
            "role": "white",
            "label": "White"
        },
        {
            "role": "primary",
            "label": "Primary"
        },
        {
            "role": "secondary",
            "label": "Secondary"
        },
        {
            "role": "tertiary",
            "label": "Tertiary"
        }
    ]
    readonly property bool liquidGlassRimEnabled: MatusConfig.appearance.liquidGlass.rimEnabled
    readonly property string liquidGlassRimStyle: MatusConfig.appearance.liquidGlass.rimStyle
    readonly property var _liquidRimStyles: ({
            "specular": {
                "dark": {
                    "light": 0.44,
                    "line": 0.12,
                    "lip": 0.40
                },
                "light": {
                    "light": 0.92,
                    "line": 0.14,
                    "lip": 0.16
                }
            },
            "hairline": {
                "dark": {
                    "light": 0.0,
                    "line": 0.26,
                    "lip": 0.0
                },
                "light": {
                    "light": 0.0,
                    "line": 0.28,
                    "lip": 0.0
                }
            },
            "soft": {
                "dark": {
                    "light": 0.28,
                    "line": 0.0,
                    "lip": 0.0
                },
                "light": {
                    "light": 0.55,
                    "line": 0.0,
                    "lip": 0.0
                }
            },
            "prism": {
                "dark": {
                    "light": 0.70,
                    "line": 0.22,
                    "lip": 0.55
                },
                "light": {
                    "light": 1.0,
                    "line": 0.24,
                    "lip": 0.26
                }
            },
            "frosted": {
                "dark": {
                    "light": 0.22,
                    "line": 0.18,
                    "lip": 0.0
                },
                "light": {
                    "light": 0.40,
                    "line": 0.24,
                    "lip": 0.0
                }
            }
        })
    readonly property var _liquidRimRecipe: (_liquidRimStyles[liquidGlassRimStyle] ?? _liquidRimStyles.specular)[isDark ? "dark" : "light"]
    readonly property real liquidRim: liquidGlassRimEnabled ? (_liquidRecipe.rim / 100.0) * MatusConfig.appearance.liquidGlass.rimStrength : 0.0
    readonly property color liquidRimColor: liquidGlassRimStyle === "hairline" ? liquidEdgeColor : (isDark ? withAlpha(primaryFixed, 0.14) : withAlpha(onPrimaryFixedVariant, 0.14))
    readonly property real liquidEdgeLight: _liquidRimRecipe.light
    readonly property real liquidEdgeLine: _liquidRimRecipe.line
    readonly property real liquidEdgeLip: _liquidRimRecipe.lip
    readonly property color liquidEdgeColor: resolveLiquidGlassRimColor(MatusConfig.appearance.liquidGlass.rimColor)
    readonly property color liquidEdgeLipColor: shadow
    readonly property real liquidEdgeWidth: Math.max(1.0, Math.min(3.0, MatusConfig.appearance.liquidGlass.rimWidth === 1 ? 1.25 : MatusConfig.appearance.liquidGlass.rimWidth))
    readonly property real liquidBlurMax: liquidBlur
    readonly property real liquidBlurAmount: liquidBlur > 0 ? 1.0 : 0.0

    // Item-opacity form for shared shellBackground layer; color-alpha form for standalone surfaces.
    readonly property real shellSurfaceOpacity: (oledMode || liquidGlassActive) ? 1.0 : MatusConfig.appearance.baseTransparency
    readonly property color shellSurface: withAlpha(surface, shellSurfaceOpacity)

    readonly property var shellBorderColorRoles: [
        {
            "role": "outline",
            "label": "Outline"
        },
        {
            "role": "primary",
            "label": "Primary"
        },
        {
            "role": "surfaceOn",
            "label": "On surface"
        },
        {
            "role": "white",
            "label": "White"
        }
    ]
    readonly property bool shellBorderEnabled: MatusConfig.appearance.shellBorder.enabled
    readonly property int shellBorderWidth: shellBorderEnabled ? MatusConfig.appearance.shellBorder.width : 0
    readonly property color shellBorderBaseColor: resolveShellBorderColor(MatusConfig.appearance.shellBorder.color)
    readonly property real shellBorderOpacity: shellBorderEnabled ? MatusConfig.appearance.shellBorder.opacity : 0.0
    readonly property color shellBorderColor: withAlpha(shellBorderBaseColor, shellBorderOpacity)
    // Compensated opacity for surfaces inside group-opacity FBOs (e.g. shellBackground) so the
    // final border alpha matches standalone surfaces like DesktopMenuCard.
    readonly property real shellBorderLayerOpacity: shellBorderEnabled ? Math.min(1.0, shellBorderOpacity / Math.max(0.25, shellSurfaceOpacity)) : 0.0
    readonly property color shellBorderLayerColor: withAlpha(shellBorderBaseColor, shellBorderLayerOpacity)

    readonly property string fontFamily: flexLoader.name
    readonly property string fontFamilyDisplay: titanOneLoader.name
    readonly property string fontFamilyMono: "Google Sans Code"
    readonly property string fontFamilyNerd: "JetBrainsMono Nerd Font"
    readonly property string fontFamilyIcon: "Material Symbols Rounded"

    // Weights for non-variable fonts (mono, nerd); Flex text uses fontAxes*.
    readonly property int fontWeightLight: Font.Light
    readonly property int fontWeightNormal: Font.Normal
    readonly property int fontWeightMedium: Font.Medium
    readonly property int fontWeightDemiBold: Font.DemiBold
    readonly property int fontWeightBold: Font.Bold

    // Variable axis mappings for Google Sans Flex (driven by appearance.fontStyle).
    readonly property string fontStyle: MatusConfig.appearance?.fontStyle ?? "round"
    readonly property var fontAxesLight: fontAxes(18, fontAxisWeight("light"), 0)
    readonly property var fontAxesRegular: fontAxes(18, fontAxisWeight("regular"), 0)
    readonly property var fontAxesMedium: fontAxes(18, fontAxisWeight("medium"), 0)
    readonly property var fontAxesDemiBold: fontAxes(18, fontAxisWeight("demibold"), 0)
    readonly property var fontAxesBold: fontAxes(18, fontAxisWeight("bold"), 0)

    // Darker-bg icons need lighter grade for equal visual weight.
    readonly property int fontIconGrad: currentTheme === "dark" ? -25 : 0

    readonly property real fontMultiplier: 0.6 + ((MatusConfig.appearance?.fontScale ?? 5) * 0.08)
    readonly property real paddingMultiplier: 0.6 + ((MatusConfig.appearance?.paddingScale ?? 5) * 0.08)
    readonly property real spacingMultiplier: 0.6 + ((MatusConfig.appearance?.spacingScale ?? 5) * 0.08)
    readonly property real radiusMultiplier: (MatusConfig.appearance?.radiusScale ?? 5) / 5.0

    readonly property int fontSizeSmallest: Math.round(10 * fontMultiplier)
    readonly property int fontSizeSmaller: Math.round(12 * fontMultiplier)
    readonly property int fontSizeSmallie: Math.round(13 * fontMultiplier)
    readonly property int fontSizeMedium: Math.round(14 * fontMultiplier)
    readonly property int fontSizeSmall: Math.round(15 * fontMultiplier)
    readonly property int fontSizeNormal: Math.round(16 * fontMultiplier)
    readonly property int fontSizeLarge: Math.round(17 * fontMultiplier)
    readonly property int fontSizeLarger: Math.round(19 * fontMultiplier)
    readonly property int fontSizeHuge: Math.round(22 * fontMultiplier)
    readonly property int fontSizeHugeass: Math.round(23 * fontMultiplier)
    readonly property int fontSizeTitle: Math.round(26 * fontMultiplier)
    readonly property int fontSizeDisplay: Math.round(30 * fontMultiplier)

    readonly property int iconSizeSm: Math.round(16 * fontMultiplier)
    readonly property int iconSize: Math.round(18 * fontMultiplier)
    readonly property int iconSizeMd: Math.round(20 * fontMultiplier)
    readonly property int iconSizeLg: Math.round(22 * fontMultiplier)
    readonly property int iconSizeXl: Math.round(24 * fontMultiplier)
    readonly property int iconSizeXXl: Math.round(28 * fontMultiplier)

    readonly property int spacingXs: Math.round(2 * spacingMultiplier)
    readonly property int spacingSm: Math.round(4 * spacingMultiplier)
    readonly property int spacing: Math.round(8 * spacingMultiplier)
    readonly property int spacingMd: Math.round(12 * spacingMultiplier)
    readonly property int spacingLg: Math.round(16 * spacingMultiplier)
    readonly property int spacingXl: Math.round(20 * spacingMultiplier)

    readonly property int radiusTrack: Math.round(4 * radiusMultiplier)
    readonly property int radiusHandle: Math.round(5 * radiusMultiplier)
    readonly property int radiusSm: Math.round(10 * radiusMultiplier)
    readonly property int radius: Math.round(16 * radiusMultiplier)
    readonly property int radiusMd: Math.round(21 * radiusMultiplier)
    readonly property int radiusLg: Math.round(26 * radiusMultiplier)
    readonly property int bulgeSize: Math.round(24 * radiusMultiplier)
    readonly property int bulgeSizeSm: Math.round(22 * radiusMultiplier)
    readonly property int radiusLockCard: 75
    readonly property int radiusPill: 999

    readonly property int rowHeight: Math.round(48 * paddingMultiplier)
    readonly property int rowHeightSlim: Math.round(40 * paddingMultiplier)
    readonly property int rowHeightTall: Math.round(56 * paddingMultiplier)
    readonly property int rowHeightXtall: Math.round(72 * paddingMultiplier)
    readonly property int rowHeightSliderTall: Math.round(60 * paddingMultiplier)
    readonly property int rowHeightSliderXtall: Math.round(82 * paddingMultiplier)
    readonly property int iconCircleSize: Math.round(32 * paddingMultiplier)
    readonly property int toggleWidth: Math.round(47 * paddingMultiplier)
    readonly property int toggleHeight: Math.round(29 * paddingMultiplier)
    readonly property int toggleOutlineWidth: 2
    readonly property int barHeight: Math.round(MatusConfig.bar.height * paddingMultiplier)
    readonly property int islandHeight: Math.round(MatusConfig.bar.island.height * paddingMultiplier)
    readonly property int barPillHeight: Math.round(MatusConfig.bar.pillHeight * paddingMultiplier)
    readonly property int barPadding: Math.round(8 * paddingMultiplier)
    readonly property int panelPaddingSm: Math.round(10 * paddingMultiplier)
    readonly property int panelPadding: Math.round(14 * paddingMultiplier)
    readonly property int panelPaddingLg: Math.round(18 * paddingMultiplier)
    readonly property int progressSize: Math.round(48 * paddingMultiplier)
    readonly property int progressThickness: Math.round(4 * paddingMultiplier)

    readonly property int dockIconSize: Math.round(MatusConfig.dock.iconSize * paddingMultiplier)
    readonly property int dockIconSpacing: Math.round(MatusConfig.dock.iconSpacing * spacingMultiplier)
    // Material dock style: icons sit inside Material shape containers
    readonly property bool dockMaterial: MatusConfig.dock.style === "material"
    readonly property int dockContainerSize: dockIconSize + Math.round(8 * paddingMultiplier)
    // Dock dot strip/overhang only applies when the dock and bar is connected, which renders the frame strip
    readonly property bool dockConnected: MatusConfig.bar.mode === "connected" && MatusConfig.dock.mode === "connected"
    readonly property int dockDotStripBase: dockConnected ? Math.round(MatusConfig.bar.connectedFrameThickness / 4 + 1) : 0
    // Grows past the 58px base so large icons never clip
    readonly property int dockBaseHeight: Math.max(58, MatusConfig.dock.iconSize + 26)
    readonly property int dockHeight: Math.round((dockConnected ? dockBaseHeight - MatusConfig.bar.connectedFrameThickness + dockDotStripBase : dockBaseHeight) * paddingMultiplier)
    readonly property int dockPanelWidth: Math.round(520 * paddingMultiplier)
    readonly property int dockMinWidth: Math.round(160 * paddingMultiplier)
    readonly property int dockConnectedYOffset: Math.round(dockDotStripBase * paddingMultiplier)
    readonly property int launcherRowHeight: Math.round(52 * paddingMultiplier)

    readonly property real opacityHover: 0.05
    readonly property real opacityPress: 0.12
    readonly property real opacityDisabled: 0.38
    readonly property real opacityHint: 0.6
    readonly property real opacitySecondary: 0.7
    readonly property real opacityNearFull: 0.9
    readonly property real opacityScrim: 0.4
    readonly property real opacityScrimHeavy: 0.5
    readonly property real opacityScrimModal: 0.45

    readonly property color shellShadowColor: shadow
    readonly property real shellShadowOpacity: Math.max(0, Math.min(1, MatusConfig.appearance.shadows.opacity))
    readonly property int shellShadowBlurMax: Math.max(0, Math.min(40, Math.round(MatusConfig.appearance.shadows.blur)))

    // Adaptive contrast scrim gradient stops (scaled by bar.shadowStrength).
    readonly property real scrimAlphaNear: 0.7
    readonly property real scrimAlphaMid: 0.35
    readonly property real scrimAlphaSoft: 0.12
    readonly property real scrimAlphaFade: 0.03

    readonly property var pickableRoles: [
        // Singles — clock digit/label colors
        {
            "text": "Primary",
            "value": "primary",
            "colors": [primary]
        },
        {
            "text": "Primary Container",
            "value": "primaryContainer",
            "colors": [primaryContainer]
        },
        {
            "text": "Surface",
            "value": "surface",
            "colors": [surface]
        },
        {
            "text": "Inverse Surface",
            "value": "inverseSurface",
            "colors": [inverseSurface]
        },
        // Pairs — visualiser gradients (base -> tip)
        {
            "text": "Primary",
            "value": "primary",
            "colors": [primaryContainer, primary]
        },
        {
            "text": "Secondary",
            "value": "secondary",
            "colors": [secondaryContainer, secondary]
        },
        {
            "text": "Tertiary",
            "value": "tertiary",
            "colors": [tertiaryContainer, tertiary]
        },
        {
            "text": "Vivid",
            "value": "inverse",
            "colors": [primary, tertiary]
        },
        {
            "text": "Warm",
            "value": "warm",
            "colors": [errorContainer, error]
        }
    ]

    readonly property var singleRoles: pickableRoles.filter(r => r.colors.length === 1)
    readonly property var pairRoles: pickableRoles.filter(r => r.colors.length === 2)

    // Session-only override set by ThemeToggle; cleared by clearModeOverride()/setThemeMode().
    property string overrideMode: ""
    property var appliedPalette: fallbackPalette
    // Dry-run preview palette (never persisted); null when inactive.
    property var previewPalette: null
    property bool _initialColorsLoaded: false
    property bool _revertingOled: false
    readonly property var _opszStops: [9, 13, 18, 28, 48, 96]

    readonly property var paletteData: root.previewPalette !== null ? root.previewPalette : root.appliedPalette
    readonly property var darkColors: paletteData.colors ? paletteData.colors.dark : ({})
    readonly property var lightColors: paletteData.colors ? paletteData.colors.light : ({})
    readonly property var colors: currentTheme === "dark" ? darkColors : lightColors
    readonly property color currentColor: paletteData.current

    // Baked-in fallback matching ~/.cache/matushell/colors.json shape.
    readonly property var fallbackPalette: ({
            "current": "#1a1110",
            "colors": {
                "dark": {
                    "background": "#1a1110",
                    "error": "#ffb4ab",
                    "error_container": "#93000a",
                    "inverse_on_surface": "#392e2d",
                    "inverse_primary": "#904a45",
                    "inverse_surface": "#f1dedc",
                    "on_background": "#f1dedc",
                    "on_error": "#690005",
                    "on_error_container": "#ffdad6",
                    "on_primary": "#571e1b",
                    "on_primary_container": "#ffdad6",
                    "on_primary_fixed": "#3b0908",
                    "on_primary_fixed_variant": "#73332f",
                    "on_secondary": "#442927",
                    "on_secondary_container": "#ffdad6",
                    "on_secondary_fixed": "#2c1513",
                    "on_secondary_fixed_variant": "#5d3f3c",
                    "on_surface": "#f1dedc",
                    "on_surface_variant": "#d8c2bf",
                    "on_tertiary": "#402d04",
                    "on_tertiary_container": "#fedea6",
                    "on_tertiary_fixed": "#261900",
                    "on_tertiary_fixed_variant": "#584419",
                    "outline": "#a08c8a",
                    "outline_variant": "#534342",
                    "primary": "#ffb3ad",
                    "primary_container": "#73332f",
                    "primary_fixed": "#ffdad6",
                    "primary_fixed_dim": "#ffb3ad",
                    "scrim": "#000000",
                    "secondary": "#e7bdb9",
                    "secondary_container": "#5d3f3c",
                    "secondary_fixed": "#ffdad6",
                    "secondary_fixed_dim": "#e7bdb9",
                    "shadow": "#000000",
                    "source_color": "#b78c88",
                    "surface": "#1a1110",
                    "surface_bright": "#423735",
                    "surface_container": "#271d1c",
                    "surface_container_high": "#322827",
                    "surface_container_highest": "#3d3231",
                    "surface_container_low": "#231918",
                    "surface_container_lowest": "#140c0b",
                    "surface_dim": "#1a1110",
                    "surface_tint": "#ffb3ad",
                    "surface_variant": "#534342",
                    "tertiary": "#e1c28c",
                    "tertiary_container": "#584419",
                    "tertiary_fixed": "#fedea6",
                    "tertiary_fixed_dim": "#e1c28c"
                },
                "light": {
                    "background": "#fff8f7",
                    "error": "#ba1a1a",
                    "error_container": "#ffdad6",
                    "inverse_on_surface": "#ffedeb",
                    "inverse_primary": "#ffb3ad",
                    "inverse_surface": "#392e2d",
                    "on_background": "#231918",
                    "on_error": "#ffffff",
                    "on_error_container": "#410002",
                    "on_primary": "#ffffff",
                    "on_primary_container": "#3b0908",
                    "on_primary_fixed": "#3b0908",
                    "on_primary_fixed_variant": "#73332f",
                    "on_secondary": "#ffffff",
                    "on_secondary_container": "#2c1513",
                    "on_secondary_fixed": "#2c1513",
                    "on_secondary_fixed_variant": "#5d3f3c",
                    "on_surface": "#231918",
                    "on_surface_variant": "#534342",
                    "on_tertiary": "#ffffff",
                    "on_tertiary_container": "#261900",
                    "on_tertiary_fixed": "#261900",
                    "on_tertiary_fixed_variant": "#584419",
                    "outline": "#857371",
                    "outline_variant": "#d8c2bf",
                    "primary": "#904a45",
                    "primary_container": "#ffdad6",
                    "primary_fixed": "#ffdad6",
                    "primary_fixed_dim": "#ffb3ad",
                    "scrim": "#000000",
                    "secondary": "#775653",
                    "secondary_container": "#ffdad6",
                    "secondary_fixed": "#ffdad6",
                    "secondary_fixed_dim": "#e7bdb9",
                    "shadow": "#000000",
                    "source_color": "#b78c88",
                    "surface": "#fff8f7",
                    "surface_bright": "#fff8f7",
                    "surface_container": "#fceae8",
                    "surface_container_high": "#f6e4e2",
                    "surface_container_highest": "#f1dedc",
                    "surface_container_low": "#fff0ef",
                    "surface_container_lowest": "#ffffff",
                    "surface_dim": "#e8d6d4",
                    "surface_tint": "#904a45",
                    "surface_variant": "#f5dddb",
                    "tertiary": "#725b2e",
                    "tertiary_container": "#fedea6",
                    "tertiary_fixed": "#fedea6",
                    "tertiary_fixed_dim": "#e1c28c"
                }
            }
        })

    signal recolorRequested
    signal themeModeChanged
    signal themeChangeBlocked(string reason)

    function _snapOpsz(px: real): int {
        const v = Math.max(6, Math.min(144, px))
        let best = _opszStops[0]
        for (let i = 1; i < _opszStops.length; i++) {
            if (Math.abs(_opszStops[i] - v) < Math.abs(best - v))
                best = _opszStops[i]
        }
        return best
    }

    function fontAxisWeight(role: string): int {
        const thick = fontStyle === "thick"
        switch (role) {
        case "light":
            return thick ? 400 : 300
        case "regular":
            return thick ? 500 : (fontStyle === "round" ? 425 : 400)
        case "medium":
            return thick ? 600 : 500
        case "demibold":
            return thick ? 700 : 550
        case "bold":
            return thick ? 700 : (fontStyle === "normal" ? 600 : 650)
        default:
            return thick ? 500 : (fontStyle === "round" ? 425 : 400)
        }
    }

    function fontRoundForSize(px: real): int {
        if (fontStyle !== "round")
            return 0
        const base = px / Math.max(0.1, fontMultiplier)
        if (base >= 42)
            return 100
        if (base >= 32)
            return 60
        if (base >= 30)
            return 40
        if (base >= 26)
            return 30
        if (base >= 22)
            return 20
        return 0
    }

    function fontAxes(px: real, wght: real, rond: real): var {
        if (fontStyle === "normal") {
            return ({
                    "wght": wght || 400,
                    "wdth": 100
                })
        }
        if (fontStyle === "thick") {
            return ({
                    "wght": Math.round((wght || 500) / 25) * 25,
                    "opsz": _snapOpsz(px),
                    "ROND": 0
                })
        }
        return ({
                "wght": Math.round((wght || 400) / 25) * 25,
                "opsz": _snapOpsz(px),
                "ROND": Math.round((rond || 0) / 10) * 10
            })
    }

    // Re-derive currentTheme from palette output; preserve persisted "smart" preference.
    function updateAutoTheme(suppressPersist) {
        var detected = oledMode ? "dark" : (Qt.colorEqual(currentColor, lightColors.background) ? "light" : "dark")
        if (currentTheme !== detected) {
            currentTheme = detected
            MatusLogger.log("Theme", "Synced to " + detected + " (from palette output)")
        }
        // Skip persisting during preview, OLED, or stale post-OLED-exit palettes.
        const persistableCustom = !isCustomSource || (customSupportsDark && customSupportsLight)
        if (!suppressPersist && !oledMode && previewPalette === null && persistableCustom && MatusConfig.theme.mode !== "smart" && MatusConfig.theme.mode !== detected)
            MatusConfig.theme.mode = detected
    }

    function setPreviewPalette(palette) {
        root.previewPalette = palette
    }

    // Returns "" on success or rejection reason (OLED lock / single-mode custom).
    function setThemeMode(mode): string {
        if (oledMode) {
            const reason = "Blocked by OLED mode (dark theme locked)"
            MatusLogger.warn("Theme", reason)
            themeChangeBlocked(reason)
            return reason
        }
        const blocked = _checkCustomModeAllowed(mode)
        if (blocked.length > 0) {
            MatusLogger.warn("Theme", blocked)
            themeChangeBlocked(blocked)
            return blocked
        }
        if (MatusConfig.theme.mode === mode && overrideMode.length === 0)
            return ""
        overrideMode = ""
        MatusConfig.theme.mode = mode
        if (mode !== "smart")
            currentTheme = mode
        MatusLogger.log("Theme", "Recoloring to " + mode)
        if (canRecolor)
            recolorRequested()
        if (mode !== "smart")
            themeModeChanged()
        return ""
    }

    function _checkCustomModeAllowed(mode: string): string {
        if (!isCustomSource)
            return ""
        if (mode === "smart")
            return "Smart mode requires Dynamic wallpaper colours"
        if (mode === "dark" && !customSupportsDark)
            return "Current custom palette is light-only"
        if (mode === "light" && !customSupportsLight)
            return "Current custom palette is dark-only"
        return ""
    }

    // Session-only toggle; does not persist to theme.mode.
    function toggleTheme(): string {
        if (oledMode) {
            const reason = "Blocked by OLED mode (dark theme locked)"
            MatusLogger.warn("Theme", reason)
            themeChangeBlocked(reason)
            return reason
        }
        var mode = currentTheme === "dark" ? "light" : "dark"
        const blocked = _checkCustomModeAllowed(mode)
        if (blocked.length > 0) {
            MatusLogger.warn("Theme", blocked)
            themeChangeBlocked(blocked)
            return blocked
        }
        overrideMode = mode
        currentTheme = mode
        MatusLogger.log("Theme", "Session override: " + mode)
        if (canRecolor)
            recolorRequested()
        themeModeChanged()
        return ""
    }

    function clearModeOverride() {
        overrideMode = ""
    }

    function resolveBarGroupColor(role) {
        if (role === "surfaceContainerLow")
            return withAlpha(surfaceContainerLow, MatusConfig.appearance.layerTransparency)

        if (role === "surfaceContainerHigh")
            return withAlpha(surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

        if (role === "surfaceContainerHighest")
            return withAlpha(surfaceContainerHighest, MatusConfig.appearance.layerTransparency)

        if (role === "surfaceVariant")
            return withAlpha(surfaceVariant, MatusConfig.appearance.layerTransparency)

        if (role === "primaryContainer")
            return withAlpha(primaryContainer, MatusConfig.appearance.layerTransparency)

        if (role === "secondaryContainer")
            return withAlpha(secondaryContainer, MatusConfig.appearance.layerTransparency)

        if (role === "tertiaryContainer")
            return withAlpha(tertiaryContainer, MatusConfig.appearance.layerTransparency)

        return withAlpha(surfaceContainer, MatusConfig.appearance.layerTransparency)
    }

    // On-color counterpart for bar group chrome roles (marks drawn on the group color)
    function resolveBarGroupOnColor(role) {
        if (role === "surfaceVariant")
            return surfaceVariantOn

        if (role === "primaryContainer")
            return primaryContainerOn

        if (role === "secondaryContainer")
            return secondaryContainerOn

        if (role === "tertiaryContainer")
            return tertiaryContainerOn

        return surfaceOn
    }

    function resolveLiquidRecipe(preset: string): var {
        const recipe = Object.assign({}, root._liquidFactory, root._liquidPresets[preset] ?? ({}))
        const autoTint = root.isDark ? 30 : 36
        const tintPercent = recipe.tint > 0 ? recipe.tint : autoTint
        const ior = recipe.ior / 100.0
        return {
            "blur": recipe.blur,
            "tint": tintPercent / 100.0,
            "bevel": recipe.bevel,
            "depth": recipe.depth,
            "strength": 1.0 - 1.0 / ior,
            "dispersion": recipe.dispersion / 100.0,
            "bulge": recipe.bulge / 100.0,
            "adapt": recipe.adapt / 100.0,
            "rim": recipe.rim / 100.0
        }
    }

    function resolveLiquidRimRecipe(rimStyle: string, rimColorRole: string, rimWidth: int, rimStrength: real, rimEnabled: bool, recipeRim: real): var {
        const style = root._liquidRimStyles[rimStyle] ?? root._liquidRimStyles.specular
        const r = style[root.isDark ? "dark" : "light"]
        const edgeColor = root.resolveLiquidGlassRimColor(rimColorRole)
        const rimColor = rimStyle === "hairline" ? edgeColor : (root.isDark ? root.withAlpha(root.primaryFixed, 0.14) : root.withAlpha(root.onPrimaryFixedVariant, 0.14))
        return {
            "rim": rimEnabled ? recipeRim * rimStrength : 0.0,
            "rimColor": rimColor,
            "edgeLine": r.line,
            "edgeLight": r.light,
            "edgeColor": edgeColor,
            "edgeLip": r.lip,
            "edgeLipColor": root.shadow,
            "edgeWidth": Math.max(1.0, Math.min(3.0, rimWidth === 1 ? 1.25 : rimWidth))
        }
    }

    function resolveLiquidGlassRimColor(role: string): color {
        if (role === "primary")
            return primaryFixed

        if (role === "secondary")
            return secondaryFixed

        if (role === "tertiary")
            return tertiaryFixed

        return Qt.rgba(1, 1, 1, 1)
    }

    function resolveShellBorderColor(role: string): color {
        if (role === "outline")
            return outline

        if (role === "surfaceOn")
            return surfaceOn

        if (role === "white")
            return Qt.rgba(1, 1, 1, 1)

        return primary
    }

    function withAlpha(baseColor, alpha) {
        return Qt.rgba(baseColor.r, baseColor.g, baseColor.b, alpha)
    }

    function transparentize(c, percentage) {
        var col = typeof c === "string" ? Qt.color(c) : c
        return Qt.rgba(col.r, col.g, col.b, col.a * (1 - percentage))
    }

    function mix(c1, c2, ratio) {
        var a = typeof c1 === "string" ? Qt.color(c1) : c1
        var b = typeof c2 === "string" ? Qt.color(c2) : c2
        return Qt.rgba(ratio * a.r + (1 - ratio) * b.r, ratio * a.g + (1 - ratio) * b.g, ratio * a.b + (1 - ratio) * b.b, ratio * a.a + (1 - ratio) * b.a)
    }

    // Registry entry for a MatusConfig.visualiser.color key — pair-role
    // lookup; unknown/stale persisted values fall back to the first pair.
    function visualiserPalette(key) {
        for (let i = 0; i < pairRoles.length; i++) {
            if (pairRoles[i].value === key)
                return pairRoles[i]
        }

        return pairRoles[0]
    }

    // Single lookup table for matugen role colors, on-colors, and adaptive accents
    function _roleEntry(key: string): var {
        if (key === "primary")
            return {
                color: primary,
                on: primaryOn,
                accent: primaryContainer,
                accentOn: primaryContainerOn
            }
        if (key === "primaryContainer")
            return {
                color: primaryContainer,
                on: primaryContainerOn,
                accent: primary,
                accentOn: primaryOn
            }
        if (key === "secondary")
            return {
                color: secondary,
                on: secondaryOn,
                accent: secondaryContainer,
                accentOn: secondaryContainerOn
            }
        if (key === "tertiary")
            return {
                color: tertiary,
                on: tertiaryOn,
                accent: tertiaryContainer,
                accentOn: tertiaryContainerOn
            }
        if (key === "error")
            return {
                color: error,
                on: surfaceOn,
                accent: errorContainer,
                accentOn: errorContainerOn
            }
        if (key === "surface")
            return {
                color: surface,
                on: surfaceOn,
                accent: primary,
                accentOn: primaryOn
            }
        if (key === "inverseSurface")
            return {
                color: inverseSurface,
                on: inverseOnSurface,
                accent: inversePrimary,
                accentOn: primaryContainerOn
            }
        if (key === "outline")
            return {
                color: outline,
                on: surfaceOn,
                accent: surface,
                accentOn: surfaceOn
            }
        if (key === "surfaceOn")
            return {
                color: surfaceOn,
                on: surfaceOn,
                accent: surface,
                accentOn: surfaceOn
            }
        return null
    }

    // Matugen color role by config key
    function roleColor(key: string): color {
        const entry = _roleEntry(key)
        if (entry)
            return entry.color
        MatusLogger.warn("Theme", "Unknown role color key: " + key + ", falling back to primary")
        return primary
    }

    // Readable on-color counterpart for a pickable background role (M3 pairing)
    function roleOnColor(key: string): color {
        const entry = _roleEntry(key)
        if (entry)
            return entry.on
        MatusLogger.warn("Theme", "Unknown role on-color key: " + key + ", falling back to surfaceOn")
        return surfaceOn
    }

    // M3 family-paired accent color for a pickable background role
    function roleAccentColor(key: string): color {
        const entry = _roleEntry(key)
        if (entry)
            return entry.accent
        MatusLogger.warn("Theme", "Unknown role accent color key: " + key + ", falling back to primary")
        return primary
    }

    // Readable on-color counterpart for roleAccentColor(key)
    function roleAccentOnColor(key: string): color {
        const entry = _roleEntry(key)
        if (entry)
            return entry.accentOn
        MatusLogger.warn("Theme", "Unknown role accent on-color key: " + key + ", falling back to primaryOn")
        return primaryOn
    }

    // Encapsulates active or opposite-mode palette roles so callers never touch raw colors.* JSON keys
    function rolePalette(inverted) {
        if (!inverted) {
            return {
                "surfaceOn": surfaceOn,
                "primary": primary,
                "inverseSurface": inverseSurface,
                "shadow": shadow
            }
        }
        const c = isDark ? lightColors : darkColors
        return {
            "surfaceOn": Qt.color(c.on_surface ?? surfaceOn),
            "primary": Qt.color(c.primary ?? primary),
            "inverseSurface": Qt.color(c.inverse_surface ?? inverseSurface),
            "shadow": Qt.color(c.shadow ?? shadow)
        }
    }

    // Darken/saturate containers in light theme so they don't wash out on blur.
    function adaptContainer(c) {
        if (currentTheme === "dark")
            return c

        let colorObj = Qt.color(c)

        // Extract HSL coordinates
        let h = colorObj.hslHue
        let s = colorObj.hslSaturation
        let l = colorObj.hslLightness

        // Boost saturation (e.g., increase by 25%)
        let newSaturation = Math.min(1.0, s * 1.25)

        // Slightly lower the lightness to give the saturation room to breathe
        let newLightness = l * 0.95

        return Qt.hsla(h, newSaturation, newLightness, colorObj.a)
    }

    function parseColors() {
        try {
            var text = colorFile.text()
            if (text)
                root.appliedPalette = JSON.parse(text)
        } catch (e) {
            MatusLogger.error("Theme", "Failed to parse color file: " + e)
        }
    }

    Component.onCompleted: {
        if (!root._initialColorsLoaded) {
            root._initialColorsLoaded = true
            parseColors()
            updateAutoTheme()
        }
    }
    onCurrentColorChanged: updateAutoTheme()

    // Suppress persist on OLED exit until fresh palette loads; disable recolor owned here.
    onOledModeChanged: {
        if (_revertingOled)
            return
        if (oledMode && !oledAllowed) {
            const reason = "Switch to a dark-capable palette to enable OLED mode"
            MatusLogger.warn("Theme", reason)
            _revertingOled = true
            MatusConfig.appearance.oledMode = false
            _revertingOled = false
            themeChangeBlocked(reason)
            return
        }
        MatusLogger.log("Theme", "OLED mode: " + oledMode)
        updateAutoTheme(!oledMode)
        if (!oledMode)
            recolorRequested()
    }

    // Guard against persisted oledMode=true with a light-only custom palette.
    onOledAllowedChanged: {
        if (!oledAllowed && oledMode) {
            const reason = "OLED mode disabled (light-only custom palette)"
            MatusLogger.warn("Theme", reason)
            MatusConfig.appearance.oledMode = false
            themeChangeBlocked(reason)
        }
    }

    onOledMatugenScopeChanged: if (oledMode)
        recolorRequested()

    Timer {
        id: colorReloadTimer

        // Debounce to avoid reading half-written palette JSON after matugen writes.
        interval: 100
        repeat: false
        onTriggered: colorFile.reload()
    }

    FileView {
        id: colorFile

        path: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/matushell/colors.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: colorReloadTimer.restart()
        onLoaded: {
            if (!root._initialColorsLoaded) {
                root._initialColorsLoaded = true
                parseColors()
                updateAutoTheme()
                return
            }
            parseColors()
            updateAutoTheme()
            // ponytail: re-apply dynamic alpha/blur rules wiped by Hyprland's matugen-triggered config reload
            HyprLayerRulesService.updateHyprlandLayerRules()
        }
    }

    FontLoader {
        id: flexLoader

        source: Qt.resolvedUrl("../assets/fonts/GoogleSansFlex.ttf")
    }

    FontLoader {
        id: titanOneLoader

        source: Qt.resolvedUrl("../assets/fonts/TitanOne-Regular.ttf")
    }
}

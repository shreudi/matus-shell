pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations

// Shared root for grid canvas background widgets with clamped supersampled renderScale and unified style tokens
Item {
    id: root

    // Base the scale margin grows around; override when the visual footprint
    // is not width/height (e.g. fixed layout bases on the clock widgets).
    property real marginBaseX: width
    property real marginBaseY: height

    // Standard square tile cell shared by every modular widget (132x132, 12 spacing)
    readonly property real cellWidth: 132
    readonly property real cellHeight: 132
    readonly property real cellSpacing: 12
    readonly property real cellWidth2: root.cellWidth * 2 + root.cellSpacing
    readonly property real cellWidth3: root.cellWidth * 3 + root.cellSpacing * 2
    readonly property real cellHeight2: root.cellHeight * 2 + root.cellSpacing

    // Unified preset style & M3 color roles (override per widget as needed)
    property string style: "material"
    property string backgroundColorRole: "primaryContainer"
    property var styleConfig: null

    // Normalize legacy "glass" config values to "wallpaper"
    readonly property string normalizedStyle: MatusWidgetRegistry.normalizeWidgetStyle(root.style)
    readonly property bool isMaterial: root.normalizedStyle === "material"
    readonly property bool isBlur: root.normalizedStyle === "blur"
    readonly property bool isWallpaper: root.normalizedStyle === "wallpaper"
    readonly property bool isLiquid: root.normalizedStyle === "liquid"

    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height
    readonly property string wallpaperSource: MatusWallpaperService.stillImageUrl

    // Consistent M3 background, ink, and accent tokens
    readonly property color bgColor: (Theming.oledMode && root.isMaterial) ? Theming.surface : Theming.roleColor(root.backgroundColorRole)
    readonly property color bgColorOn: (Theming.oledMode && root.isMaterial) ? Theming.surfaceOn : Theming.roleOnColor(root.backgroundColorRole)
    readonly property color accentColor: root.isMaterial ? (Theming.oledMode ? Theming.primary : Theming.roleAccentColor(root.backgroundColorRole)) : Theming.primary
    readonly property color accentColorOn: root.isMaterial ? (Theming.oledMode ? Theming.primaryOn : Theming.roleAccentOnColor(root.backgroundColorRole)) : Theming.primaryOn
    readonly property color onSurface: root.isMaterial ? root.bgColorOn : Theming.surfaceOn
    readonly property real dimOpacity: 0.65

    // Per-widget border override (falls back to global backgroundWidgets defaults when styleConfig is null)
    readonly property var _borderConfig: (root.styleConfig ?? MatusConfig.backgroundWidgets).border
    readonly property string _borderColorRole: root._borderConfig?.color || "primary"
    readonly property bool showBorders: root._borderConfig?.enabled ?? false
    readonly property real outerBorderWidth: root.isLiquid ? 0 : MatusWidgetRegistry.resolveBorderWidth(root.showBorders, root._borderConfig?.width ?? 2)
    readonly property real cardBorderWidth: (root.showBorders && !root.isLiquid) ? 1 : 0
    readonly property color cardBorderColor: MatusWidgetRegistry.resolveBorderColor(root._borderColorRole, root._borderConfig?.opacity ?? 0.3)

    // Per-widget Liquid Glass lens and specular rim tokens
    readonly property var _liquidConfig: root.styleConfig?.liquidGlass ?? MatusConfig.backgroundWidgets.liquidGlass
    readonly property var _liquidRecipe: Theming.resolveLiquidRecipe(root._liquidConfig?.preset || "liquid")
    readonly property var _liquidRimRecipe: Theming.resolveLiquidRimRecipe(root._liquidConfig?.rimStyle || "specular", root._liquidConfig?.rimColor || "white", root._liquidConfig?.rimWidth ?? 1, root._liquidConfig?.rimStrength ?? 1.0, root._liquidConfig?.rimEnabled ?? true, root._liquidRecipe.rim)
    readonly property real liquidBlur: root._liquidRecipe.blur
    readonly property real liquidTint: root._liquidRecipe.tint
    readonly property real liquidBevel: root._liquidRecipe.bevel
    readonly property real liquidDepth: root._liquidRecipe.depth
    readonly property real liquidStrength: root._liquidRecipe.strength
    readonly property real liquidDispersion: root._liquidRecipe.dispersion
    readonly property real liquidBulge: root._liquidRecipe.bulge
    readonly property real liquidAdapt: root._liquidRecipe.adapt
    readonly property real liquidRim: root._liquidRimRecipe.rim
    readonly property color liquidRimColor: root._liquidRimRecipe.rimColor
    readonly property real liquidEdgeLine: root._liquidRimRecipe.edgeLine
    readonly property real liquidEdgeLight: root._liquidRimRecipe.edgeLight
    readonly property color liquidEdgeColor: root._liquidRimRecipe.edgeColor
    readonly property real liquidEdgeLip: root._liquidRimRecipe.edgeLip
    readonly property color liquidEdgeLipColor: root._liquidRimRecipe.edgeLipColor
    readonly property real liquidEdgeWidth: root._liquidRimRecipe.edgeWidth

    // Global soft drop shadow tokens
    readonly property bool showShadows: MatusConfig.backgroundWidgets.showShadows
    readonly property color shadowColor: Theming.shadow
    readonly property real shadowOpacity: MatusWidgetRegistry.widgetShadowOpacity
    readonly property real shadowBlur: MatusWidgetRegistry.widgetShadowBlur
    readonly property real shadowSpread: MatusWidgetRegistry.widgetShadowSpread
    readonly property real shadowOffsetY: MatusWidgetRegistry.widgetShadowOffsetY
    readonly property real shadowBlurNormalized: MatusWidgetRegistry.widgetShadowBlurNormalized

    // Shared inner surface, chip, and divider tokens across presets
    readonly property color surfaceCardFill: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.08) : ((root.isBlur || root.isLiquid) ? Theming.withAlpha(Theming.surfaceOn, 0.12) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.60))
    readonly property color surfaceCardHover: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.12) : ((root.isBlur || root.isLiquid) ? Theming.withAlpha(Theming.surfaceOn, 0.20) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.85))
    readonly property color surfaceChipFill: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.08) : ((root.isBlur || root.isLiquid) ? Theming.withAlpha(Theming.surfaceOn, 0.12) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.70))
    readonly property color surfaceDivider: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.15) : Theming.withAlpha(root.onSurface, 0.12)

    property real widgetScale: 1.0
    // False on array-backed widgets: every commit recreates them, so the entrance would replay on each move
    property bool popAnimEnabled: true
    readonly property real effectiveScale: root.widgetScale
    readonly property real renderScale: Math.max(1.0, Math.min(3.0, root.effectiveScale))
    readonly property real visualMarginX: root.marginBaseX * (root.effectiveScale - 1.0) / 2.0
    readonly property real visualMarginY: root.marginBaseY * (root.effectiveScale - 1.0) / 2.0
    readonly property real canvasX: {
        const p1 = root.parent
        const p2 = p1 ? p1.parent : null
        const p3 = p2 ? p2.parent : null
        const p4 = p3 ? p3.parent : null
        return (p4 ? p4.x : 0) + (p3 ? p3.x : 0) + (p2 ? p2.x : 0) + (p1 ? p1.x : 0) + root.x
    }
    readonly property real canvasY: {
        const p1 = root.parent
        const p2 = p1 ? p1.parent : null
        const p3 = p2 ? p2.parent : null
        const p4 = p3 ? p3.parent : null
        return (p4 ? p4.y : 0) + (p3 ? p3.y : 0) + (p2 ? p2.y : 0) + (p1 ? p1.y : 0) + root.y
    }
    readonly property real visualCanvasX: root.canvasX - root.visualMarginX
    readonly property real visualCanvasY: root.canvasY - root.visualMarginY

    function _startPopAnim(): void {
        if (root.popAnimEnabled && !MatusOverlays.overviewActive)
            popAnim.start()
    }

    // Pre-entrance state — PopAnim.start() animates both to their final values
    opacity: root.popAnimEnabled ? 0.0 : 1.0
    scale: root.popAnimEnabled ? 0.9 : 1.0

    Component.onCompleted: if (root.popAnimEnabled && !MatusOverlays.overviewActive)
        Qt.callLater(root._startPopAnim)

    Connections {
        function onOverviewActiveChanged() {
            if (!root.popAnimEnabled)
                return
            if (MatusOverlays.overviewActive)
                popAnim.reset()
            else
                Qt.callLater(root._startPopAnim)
        }

        target: MatusOverlays
    }

    PopAnim {
        id: popAnim

        target: root
    }
}

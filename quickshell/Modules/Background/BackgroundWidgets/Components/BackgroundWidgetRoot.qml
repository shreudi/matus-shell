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
    property string accentColorRole: "primary"

    // Normalize legacy "glass" config values to "wallpaper"
    readonly property string normalizedStyle: MatusWidgetRegistry.normalizeWidgetStyle(root.style)
    readonly property bool isMaterial: root.normalizedStyle === "material"
    readonly property bool isBlur: root.normalizedStyle === "blur"
    readonly property bool isWallpaper: root.normalizedStyle === "wallpaper"

    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height
    readonly property string wallpaperSource: MatusWallpaperService.stillImageUrl

    // Consistent M3 background, ink, and accent tokens
    readonly property color bgColor: Theming.roleColor(root.backgroundColorRole)
    readonly property color bgColorOn: Theming.roleOnColor(root.backgroundColorRole)
    readonly property color accentColor: Theming.roleColor(root.accentColorRole)
    readonly property color accentColorOn: Theming.roleOnColor(root.accentColorRole)
    readonly property color onSurface: root.isMaterial ? root.bgColorOn : Theming.surfaceOn
    readonly property real dimOpacity: 0.65

    // Global border override with preset-matched or explicit M3 border colors
    readonly property string _borderColorRole: MatusConfig.backgroundWidgets.borderColorRole || "adaptive"
    readonly property bool _hasExplicitBorderColor: root._borderColorRole === "outline" || root._borderColorRole === "primary" || root._borderColorRole === "secondary" || root._borderColorRole === "tertiary" || root._borderColorRole === "surfaceOn"
    readonly property bool showBorders: MatusConfig.backgroundWidgets.showBorders
    readonly property real outerBorderWidth: root.showBorders ? Math.max(1, Math.min(4, Math.round(MatusConfig.backgroundWidgets.borderWidth))) : 0
    readonly property real cardBorderWidth: root.showBorders ? 1 : 0
    readonly property color cardBorderColor: root._hasExplicitBorderColor ? Theming.withAlpha(Theming.roleColor(root._borderColorRole), root._borderColorRole === "outline" ? 0.45 : 0.55) : (root.isMaterial ? Theming.withAlpha(Theming.outline, 0.45) : (root.isBlur ? Theming.withAlpha(Theming.primary, 0.32) : Theming.withAlpha(Theming.surfaceOn, 0.14)))

    // Global soft drop shadow tokens (Arctic-style elevation)
    readonly property bool showShadows: MatusConfig.backgroundWidgets.showShadows
    readonly property color shadowColor: Theming.shadow
    readonly property real shadowOpacity: 0.5
    readonly property real shadowBlur: 36
    readonly property real shadowSpread: -4
    readonly property real shadowOffsetY: 10
    readonly property real shadowBlurNormalized: 0.8

    // Shared inner surface, chip, and divider tokens across presets
    readonly property color surfaceCardFill: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.08) : (root.isBlur ? Theming.withAlpha(Theming.surfaceOn, 0.12) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.60))
    readonly property color surfaceCardHover: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.12) : (root.isBlur ? Theming.withAlpha(Theming.surfaceOn, 0.20) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.85))
    readonly property color surfaceChipFill: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.08) : (root.isBlur ? Theming.withAlpha(Theming.surfaceOn, 0.12) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.70))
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

    // Pre-entrance state — PopAnim.start() animates both to their final values
    opacity: root.popAnimEnabled ? 0.0 : 1.0
    scale: root.popAnimEnabled ? 0.9 : 1.0

    Component.onCompleted: if (root.popAnimEnabled)
        Qt.callLater(popAnim.start)

    PopAnim {
        id: popAnim

        target: root
    }
}

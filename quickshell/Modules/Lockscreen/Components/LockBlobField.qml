pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.UnifiedShell

// BlobField pre-wired with the shared shell chrome tokens for lockscreen surfaces.
BlobField {
    id: root

    tint: Theming.surface
    floatTint: Theming.surface
    floatAlpha: Theming.shellSurfaceOpacity
    smoothing: 14
    framed: false
    shadowEnabled: MatusConfig.appearance.shadows.enabled
    shadowRadius: Theming.shellShadowBlurMax
    shadowColor: Theming.shellShadowColor
    shadowOpacity: Theming.shellShadowOpacity * 0.35
    borderWidth: Theming.shellBorderWidth
    borderColor: Theming.shellBorderBaseColor
    borderOpacity: Theming.shellBorderLayerOpacity
    liquidGlass: Theming.liquidGlassActive
}

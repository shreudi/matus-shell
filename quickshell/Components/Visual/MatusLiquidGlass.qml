pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services

// Standalone single-pass SDF-clipped Liquid Glass surface matching iNiR's LiquidGlass shader.
ShaderEffect {
    id: root

    property real radius: Theming.radiusLg
    property real topLeftRadius: root.radius
    property real topRightRadius: root.radius
    property real bottomRightRadius: root.radius
    property real bottomLeftRadius: root.radius

    property real screenX: 0
    property real screenY: 0
    property real screenWidth: root.QsWindow?.window?.screen?.width ?? (Quickshell.screens.length > 0 ? Quickshell.screens[0].width : 1920)
    property real screenHeight: root.QsWindow?.window?.screen?.height ?? (Quickshell.screens.length > 0 ? Quickshell.screens[0].height : 1080)
    property string wallpaperUrl: MatusWallpaperService.wallpaperUrlForScreen(root.QsWindow?.window?.screen ?? null)
    property Item backdrop: null

    property bool light: !Theming.isDark
    property color tint: Theming.surface
    property real tintOpacity: Theming.liquidTint
    property bool readable: true
    property real blur: Theming.liquidBlur
    property real bevel: Theming.liquidBevel
    property real depth: Theming.liquidDepth
    property real strength: Theming.liquidStrength
    property real dispersion: Theming.liquidDispersion
    property real bulge: Theming.liquidBulge
    property real adapt: Theming.liquidAdapt
    property real rimStrength: Theming.liquidRim
    property color rimColor: Theming.liquidRimColor
    property real edgeLineStrength: Theming.liquidEdgeLine
    property real edgeLightStrength: Theming.liquidEdgeLight
    property color edgeLightColor: Theming.liquidEdgeColor
    property real edgeLipStrength: Theming.liquidEdgeLip
    property color edgeLipColor: Theming.liquidEdgeLipColor
    property real edgeWidth: Theming.liquidEdgeWidth

    readonly property bool ready: {
        if (root.backdrop !== null)
            return true
        if (root._sharedBackdrop !== null)
            return root._sharedBackdrop.ready
        return localBackdrop.ready
    }

    readonly property Item _windowHost: root.QsWindow?.contentItem ?? null
    readonly property Item _sharedBackdrop: (root.visible && root.backdrop === null) ? MatusGlassBackdrops.find(root._windowHost) : null
    readonly property Item _activeSource: root.backdrop !== null ? root.backdrop : (root._sharedBackdrop !== null ? root._sharedBackdrop : localBackdrop)
    readonly property bool _useSharedClear: root.backdrop === null && root._sharedBackdrop !== null
    readonly property Item _textureItem: root._useSharedClear ? root._sharedBackdrop.clearTexture : (root.backdrop !== null ? root.backdrop : localBackdrop.texture)
    readonly property real _texWidth: root._textureItem && root._textureItem.width > 0 ? root._textureItem.width : root.screenWidth
    readonly property real _texHeight: root._textureItem && root._textureItem.height > 0 ? root._textureItem.height : root.screenHeight
    readonly property real _texGrain: (root._activeSource && root._activeSource.grain !== undefined) ? root._activeSource.grain : 1

    readonly property vector4d box: Qt.vector4d(root.width, root.height, 1 / Math.max(0.5, root.QsWindow?.window?.devicePixelRatio ?? Screen.devicePixelRatio), root.bevel)
    readonly property vector4d radii: Qt.vector4d(root.topLeftRadius, root.topRightRadius, root.bottomRightRadius, root.bottomLeftRadius)
    readonly property vector4d lens: Qt.vector4d(root.depth, root.strength, root.dispersion, root.bulge)
    // Stay nearly solid while the backdrop loads so the surface is never a hole.
    readonly property vector4d tone: Qt.vector4d(root.tint.r, root.tint.g, root.tint.b, root.ready ? root.tintOpacity : Math.max(0.92, root.tintOpacity))
    readonly property vector4d rim: Qt.vector4d(root.rimColor.r, root.rimColor.g, root.rimColor.b, root.edgeLineStrength * root.rimStrength)
    readonly property vector4d sheen: Qt.vector4d(root.edgeLightColor.r, root.edgeLightColor.g, root.edgeLightColor.b, root.edgeLightStrength * root.rimStrength)
    readonly property vector4d edgeLip: Qt.vector4d(root.edgeLipColor.r, root.edgeLipColor.g, root.edgeLipColor.b, root.edgeLipStrength * root.rimStrength)
    readonly property vector4d edgeGlass: Qt.vector4d(root.edgeWidth, 0, 0, 0)
    readonly property vector4d place: Qt.vector4d(root.screenX, root.screenY, root.screenWidth, root.screenHeight)
    readonly property vector4d back: Qt.vector4d(root.ready ? 1 : 0, root.blur / 3, root._texWidth / Math.max(1, root._texGrain), root._texHeight / Math.max(1, root._texGrain))
    readonly property vector4d read: Qt.vector4d(root.adapt, root.readable ? 1 : 0, root.light ? 1 : 0, 0)
    readonly property var behind: (root.ready && root._textureItem !== null) ? root._textureItem : emptyTexture

    fragmentShader: Qt.resolvedUrl("../../Shaders/qsb/liquidglass.frag.qsb")

    MatusGlassSource {
        id: localBackdrop

        active: root.visible && root.backdrop === null && root._sharedBackdrop === null && root.width > 0 && root.height > 0 && root.wallpaperUrl !== ""
        preblur: false
        screen: root.QsWindow?.window?.screen ?? null
        wallpaperUrl: root.wallpaperUrl
        blurMax: root.blur
    }

    Item {
        id: emptyTexture

        width: 1
        height: 1
        visible: false
        layer.enabled: false
    }
}

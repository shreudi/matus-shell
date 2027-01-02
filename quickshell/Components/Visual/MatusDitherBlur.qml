pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services

// Single-pass frosted bokeh blur backdrop with screen UV tracking
Item {
    id: root

    property real cornerRadius: Math.round(26 * Theming.radiusMultiplier)
    property real blurRadius: 0.024
    property real ditherStrength: 0.015
    property real frostOpacity: 0.18
    property real brightnessBoost: 0.08
    property real saturation: 1.25
    property real rimGlow: 0.70
    property color tintColor: Theming.isDark ? Theming.withAlpha("#ffffff", 0.12) : Theming.withAlpha("#ffffff", 0.28)
    property color highlightColor: Theming.withAlpha("#ffffff", 0.85)
    property color fallbackColor: Theming.surfaceContainer
    property string wallpaperSource: MatusWallpaperService.stillImageUrl
    property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height
    property real canvasX: 0
    property real canvasY: 0
    property real visualScale: 1.0

    // Wallpaper texture for UV mapping
    Image {
        id: blurBgSource

        width: root.screenWidth
        height: root.screenHeight
        source: root.wallpaperSource
        sourceSize: Qt.size(Math.max(1, Math.round(root.screenWidth / 2)), Math.max(1, Math.round(root.screenHeight / 2)))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        // Shared key (url + screenWidth/2 x screenHeight/2) across blur-style background widgets
        cache: true
        visible: false
    }

    // Single-pass GPU Liquid Frosted Bokeh Blur Shader
    ShaderEffect {
        id: ditherGlassShader

        property variant sourceTex: blurBgSource
        property real itemWidth: root.width
        property real itemHeight: root.height
        property real cornerRadius: root.cornerRadius
        property vector2d uvOffset: Qt.vector2d(root.screenWidth > 0 ? root.canvasX / root.screenWidth : 0, root.screenHeight > 0 ? root.canvasY / root.screenHeight : 0)
        property vector2d uvScale: Qt.vector2d(root.screenWidth > 0 ? (root.width * root.visualScale) / root.screenWidth : 1, root.screenHeight > 0 ? (root.height * root.visualScale) / root.screenHeight : 1)
        property real blurRadius: root.blurRadius
        property real ditherStrength: root.ditherStrength
        property real frostOpacity: root.frostOpacity
        property real brightnessBoost: root.brightnessBoost
        property real saturation: root.saturation
        property real rimGlow: root.rimGlow
        property real pad0: 0.0
        property real pad1: 0.0
        property color tintColor: root.tintColor
        property color highlightColor: root.highlightColor

        anchors.fill: parent
        visible: root.wallpaperSource !== "" && blurBgSource.status === Image.Ready
        blending: true
        fragmentShader: Qt.resolvedUrl("../../Shaders/qsb/ditherglass.frag.qsb")
    }

    // Fallback solid surface tint when no wallpaper source or while texture loads
    Rectangle {
        anchors.fill: parent
        visible: !ditherGlassShader.visible
        color: root.fallbackColor
        radius: root.cornerRadius
    }
}

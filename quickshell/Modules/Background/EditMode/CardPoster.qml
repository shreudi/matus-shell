pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Edit-mode card underlay with wallpaper, clipped grid, and sweep band
Item {
    id: root

    property var editTransform: ({
            scale: 1.0,
            x: 0.0,
            y: 0.0
        })
    property bool gridVisible: false
    property bool centerXActive: false
    property bool centerYActive: false
    // Retained poster URL: stillImageUrl briefly empties during refresh
    property string _posterUrl: MatusWallpaperService.stillImageUrl

    readonly property real _safeScale: Math.max(0.1, root.scale)
    readonly property real _cardCornerRadius: MatusEditMode.cardCornerRadiusForScale(root._safeScale)
    // Match WallpaperContent/LockscreenSurface parallax plane 1:1 so exiting edit mode is seamless
    readonly property var _monitor: {
        var targetName = MatusEditMode.monitor !== "" ? MatusEditMode.monitor : (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
        return targetName !== "" ? Hyprland.monitors.values.find(m => m.name === targetName) : null
    }
    readonly property bool _parallaxActive: MatusConfig.configLoaded && MatusConfig.wallpaper.parallaxEnabled && MatusConfig.wallpaper.parallaxZoom > 1.0
    readonly property real _parallaxZoom: _parallaxActive ? MatusConfig.wallpaper.parallaxZoom : 1.0
    readonly property int _parallaxChunkSize: 10
    readonly property int _currentWsId: MatusEditMode.targetWorkspaceId > 0 ? MatusEditMode.targetWorkspaceId : Math.max(1, _monitor?.activeWorkspace?.id ?? 1)
    readonly property real _wsFraction: Math.max(0, Math.min(1, ((_currentWsId - 1) % _parallaxChunkSize) / (_parallaxChunkSize - 1)))
    readonly property real _parallaxFractionX: (_parallaxActive && !MatusConfig.wallpaper.parallaxVertical) ? _wsFraction : 0.5
    readonly property real _parallaxFractionY: (_parallaxActive && MatusConfig.wallpaper.parallaxVertical) ? _wsFraction : 0.5

    x: root.editTransform.x
    y: root.editTransform.y
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    scale: root.editTransform.scale
    transformOrigin: Item.TopLeft
    visible: MatusEditMode.presented

    Component.onCompleted: {
        var p = MatusWallpaperService.resolvedPath()
        if (p && p.length > 0)
            MatusWallpaperService.ensurePoster(p, 0)
    }

    Connections {
        function onStillImageUrlChanged() {
            if (MatusWallpaperService.stillImageUrl !== "")
                root._posterUrl = MatusWallpaperService.stillImageUrl
        }

        target: MatusWallpaperService
    }

    // Floating desktop card shadow
    MatusShellShadow {
        active: MatusEditMode.progress > 0.05
        radius: root._cardCornerRadius
        color: Theming.withAlpha(Theming.shellShadowColor, Theming.shellShadowOpacity * MatusEditMode.progress)
        blur: Math.round(30 * Theming.paddingMultiplier * MatusEditMode.progress / root._safeScale)
        spread: Math.round(10 * Theming.paddingMultiplier * MatusEditMode.progress / root._safeScale)
    }

    // Fixed-size rounded card clip (animates via scale, zero FBO reallocation)
    ClippingRectangle {
        anchors.fill: parent
        radius: root._cardCornerRadius
        color: Theming.surface

        Image {
            id: posterImage

            readonly property url _defaultWallpaper: Qt.resolvedUrl("../../../assets/wallpaper/matushell.png")
            readonly property real _cacheZoom: (MatusConfig.wallpaper.parallaxEnabled && MatusConfig.wallpaper.parallaxZoom > 1.0) ? MatusConfig.wallpaper.parallaxZoom : 1.0
            property bool _loadFailed: false

            width: root._parallaxActive ? (parent.width * root._parallaxZoom) : parent.width
            height: root._parallaxActive ? (parent.height * root._parallaxZoom) : parent.height
            x: root._parallaxActive ? (-(width - parent.width) * root._parallaxFractionX) : 0
            y: root._parallaxActive ? (-(height - parent.height) * root._parallaxFractionY) : 0
            source: (!posterImage._loadFailed && root._posterUrl !== "") ? root._posterUrl : posterImage._defaultWallpaper
            fillMode: Image.PreserveAspectCrop
            cache: true
            // Synchronous decode hits the already-warmed WallpaperContent/Lockscreen cache key without flicker
            asynchronous: false
            sourceSize: Qt.size(Math.round(parent.width * posterImage._cacheZoom * Screen.devicePixelRatio), Math.round(parent.height * posterImage._cacheZoom * Screen.devicePixelRatio))

            onStatusChanged: {
                if (status === Image.Error)
                    posterImage._loadFailed = true
                else if (status === Image.Ready)
                    posterImage._loadFailed = false
            }

            Connections {
                function onStillImageUrlChanged() {
                    posterImage._loadFailed = false
                }

                target: MatusWallpaperService
            }

            Behavior on x {
                enabled: root._parallaxActive && MatusEditMode.presented

                NumberAnimation {
                    duration: MatusMotion.durationLong4
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandardDecel
                }
            }

            Behavior on y {
                enabled: root._parallaxActive && MatusEditMode.presented

                NumberAnimation {
                    duration: MatusMotion.durationLong4
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandardDecel
                }
            }
        }

        // Clipped alignment grid sweeping left-to-right across the card;
        // fades via WidgetGridLines.shown
        WidgetGridLines {
            anchors.fill: parent
            shown: root.gridVisible
            centerXActive: root.centerXActive
            centerYActive: root.centerYActive
            reveal: MatusEditMode.reveal
        }

        // Nebula pass-of-light sweep band clipped inside the desktop card
        Rectangle {
            id: sweepBand

            width: parent.width * MatusMotion.editRevealBand
            height: parent.height
            x: -width + MatusEditMode.reveal * (parent.width + width)
            visible: MatusEditMode.reveal > 0.001 && MatusEditMode.reveal < 0.999
            opacity: Math.min(1, Math.min(MatusEditMode.reveal, 1 - MatusEditMode.reveal) * 8)

            gradient: Gradient {
                orientation: Gradient.Horizontal

                GradientStop {
                    position: 0.0
                    color: "transparent"
                }

                GradientStop {
                    position: 0.55
                    color: Theming.withAlpha(Theming.primary, 0.22)
                }

                GradientStop {
                    position: 1.0
                    color: "transparent"
                }
            }
        }
    }

    // Subtle card boundary ring separating card from frosted backdrop
    Rectangle {
        anchors.fill: parent
        radius: root._cardCornerRadius
        color: "transparent"
        border.width: Math.max(1, 1.2 / root._safeScale)
        border.color: Theming.withAlpha(Theming.outline, Theming.opacityDisabled * MatusEditMode.progress)
        visible: MatusEditMode.progress > 0.05
    }
}

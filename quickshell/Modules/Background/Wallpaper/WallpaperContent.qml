pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Services
import qs.Modules.Background

// Per-screen wallpaper fallback renderer beneath skwd-walld
Variants {
    id: root

    // Anchors MatusWallpaperService at boot so startup matugen + symlink runs
    property string wpServiceAnchor: MatusWallpaperService.currentPath

    model: Quickshell.screens

    PanelWindow {
        id: bgRoot

        required property var modelData

        // Empty until config loads
        property string currentPath: {
            if (!MatusConfig.configLoaded)
                return ""
            var p = MatusWallpaperService.previewPath.length > 0 ? MatusWallpaperService.previewPath : MatusConfig.wallpaper.path
            if (p && p.length > 0)
                return "file://" + MatusWallpaperService.cleanPath(p)
            return defaultWallpaper
        }
        readonly property url defaultWallpaper: Qt.resolvedUrl("../../../assets/wallpaper/matushell.png")
        property var currentLayer: null
        property var appliedLayer: null
        readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
        readonly property bool previewActive: MatusWallpaperService.previewPath.length > 0
        readonly property bool walldRendering: MatusWallpaperService.walldRendering
        property bool delegatedSurfaceHidden: false
        readonly property int transitionDuration: resolvePreviewTransitionMode() === "none" ? 100 : 800
        // True while the current layer's entrance transition runs (parallax pans
        // are covered by WindowBlur's sourceRect refresh, so no flag needed there)
        readonly property bool _layerTransitioning: currentLayer !== null && currentLayer.entranceDone === false

        // The URL for still preview or skwd renderer
        function layerSourceFor(path) {
            const clean = MatusWallpaperService.cleanPath(path)
            return MatusWallpaperService.isAnimated(clean) ? MatusWallpaperService.posterUrlFor(clean) : path
        }

        function resolveMode(pref) {
            if (pref === "none")
                return "none"
            if (pref === "fade")
                return "fade"
            if (pref === "zoomIn")
                return "zoomIn"
            if (pref === "zoomOut")
                return "zoomOut"
            if (pref === "zoom")
                return Math.random() < 0.5 ? "zoomIn" : "zoomOut"
            if (pref === "slide") {
                const dir = MatusWallpaperService.previewDirection
                return dir < 0 ? "slideLeft" : dir > 0 ? "slideRight" : "fade"
            }
            if (pref === "slideLeft" || pref === "slideRight")
                return pref
            if (pref === "random") {
                const choices = ["fade", "zoomIn", "zoomOut", "slideLeft", "slideRight"]
                return choices[Math.floor(Math.random() * choices.length)]
            }
            return "fade"
        }

        function resolveTransitionMode() {
            return resolveMode(MatusConfig.wallpaper.transition)
        }

        function resolvePreviewTransitionMode() {
            return resolveMode(MatusConfig.wallpaper.previewTransition)
        }

        // Entrance for a newly applied layer
        function resolveEntranceMode() {
            return MatusWallpaperService.applyUsesTransition ? resolveTransitionMode() : "none"
        }

        function scaleForMode(mode) {
            return mode === "zoomIn" ? 0.9 : mode === "zoomOut" ? 1.1 : 1.0
        }

        function startXForMode(mode) {
            if (mode === "slideLeft")
                return -Math.round(bgRoot.width > 0 ? bgRoot.width * 0.12 : 200)
            if (mode === "slideRight")
                return Math.round(bgRoot.width > 0 ? bgRoot.width * 0.12 : 200)
            return 0
        }

        // Layer the current wallpaper on a fresh layer, fading in on top once ready.
        function showCurrent() {
            if (currentPath === "" || currentPath === undefined)
                return
            // Skip decoding full-res wallpaper layers while skwd-walld owns the unmapped surface
            if (bgRoot.walldRendering && bgRoot.delegatedSurfaceHidden)
                return
            const previewing = bgRoot.previewActive
            const targetSource = layerSourceFor(currentPath)

            if (previewing) {
                if (appliedLayer === null && currentLayer !== null)
                    appliedLayer = currentLayer

                if (currentLayer && MatusWallpaperService.cleanPath(currentLayer.source) === MatusWallpaperService.cleanPath(targetSource))
                    return
                createStillLayer(true)
                return
            }

            if (appliedLayer !== null && currentLayer !== appliedLayer && MatusWallpaperService.cleanPath(appliedLayer.source) === MatusWallpaperService.cleanPath(targetSource)) {
                const prev = currentLayer
                if (appliedLayer !== currentLayer) {
                    appliedLayer.destroy()
                    appliedLayer = null
                }
                const cancelMode = resolvePreviewTransitionMode()
                createStillLayer(false, cancelMode)
                if (cancelMode === "none" && prev !== null)
                    prev.destroy()
                return
            }

            // Already layered with the target (re-runs while walld owns the
            // hidden surface): just consolidate the applied layer reference.
            // Otherwise retire any held applied layer and stack the new one.
            if (currentLayer && MatusWallpaperService.cleanPath(currentLayer.source) === MatusWallpaperService.cleanPath(targetSource)) {
                if (appliedLayer !== null && appliedLayer !== currentLayer) {
                    appliedLayer.destroy()
                    appliedLayer = currentLayer
                }
                return
            }
            if (appliedLayer !== null && appliedLayer !== currentLayer) {
                appliedLayer.destroy()
                appliedLayer = null
            }
            createStillLayer(false, resolveEntranceMode())
        }

        // Still layers swap immediately, carousel previews use previewTransition
        function createStillLayer(previewing, entranceMode) {
            const animated = MatusWallpaperService.isAnimated(currentPath)
            const sourceUrl = animated ? MatusWallpaperService.posterUrlFor(currentPath) : currentPath
            if (animated)
                MatusWallpaperService.ensurePoster(currentPath, 1920)
            const mode = previewing ? resolvePreviewTransitionMode() : (entranceMode !== undefined ? entranceMode : resolveTransitionMode())
            currentLayer = wallpaperLayerComp.createObject(staticWallpaperContainer, {
                "host": bgRoot,
                "source": sourceUrl,
                "fallbackSource": animated ? MatusWallpaperService.thumbUrl(currentPath) : defaultWallpaper,
                "baseFallback": defaultWallpaper,
                "startScale": scaleForMode(mode),
                "startX": startXForMode(mode),
                "skipEntrance": mode === "none"
            })
            if (!previewing || appliedLayer === null)
                appliedLayer = currentLayer
        }

        screen: modelData
        visible: !delegatedSurfaceHidden || !walldRendering
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "matushell:wallpaper"
        // Input-active so the desktop right-click menu is reachable even with
        // no widget canvas mapped (secondary screens); clicks only ever land
        // here when no higher layer grabs them.
        mask: Region {
            item: desktopInputArea.enabled ? desktopInputArea : null
        }
        color: walldRendering ? "transparent" : "black"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        Component.onCompleted: {
            showCurrent()
            if (walldRendering)
                hideSurfaceTimer.restart()
        }

        onCurrentPathChanged: showCurrent()

        // Swap snapshot; settle handlers above re-refresh for async loads
        onCurrentLayerChanged: wallpaperBlur.refreshCapture()

        onWalldRenderingChanged: {
            if (walldRendering) {
                hideSurfaceTimer.restart()
            } else {
                hideSurfaceTimer.stop()
                delegatedSurfaceHidden = false
                showCurrent()
            }
        }

        Connections {
            function onPreviewPathChanged() {
                showCurrent()
            }

            target: MatusWallpaperService
        }

        Connections {
            function onParallaxEnabledChanged() {
                // Swap the layer stack between the delegated still and the
                // parallax-rendered one
                showCurrent()
            }

            target: MatusConfig.wallpaper
        }

        // Resting-frame snapshot once the current layer settles: covers animated
        // entrances (entranceDone flips) and skip-entrance swaps (ready flips)
        Connections {
            function onEntranceDoneChanged() {
                if (bgRoot.currentLayer && bgRoot.currentLayer.entranceDone)
                    wallpaperBlur.refreshCapture()
            }
            function onLayerReadyChanged() {
                if (bgRoot.currentLayer && bgRoot.currentLayer.layerReady && bgRoot.currentLayer.entranceDone)
                    wallpaperBlur.refreshCapture()
            }

            target: bgRoot.currentLayer
        }

        Connections {
            function onThumbReady(path) {
                if (bgRoot.walldRendering && bgRoot.delegatedSurfaceHidden)
                    return
                if (currentLayer && MatusWallpaperService.cleanPath(path) === MatusWallpaperService.cleanPath(currentPath) && currentLayer.source !== MatusWallpaperService.posterUrlFor(currentPath))
                    currentLayer.retryPoster(MatusWallpaperService.posterUrlFor(currentPath))
            }

            target: MatusWallpaperService
        }

        // Unmaps the bottom layer surface once walld's renderer is confirmed
        Timer {
            id: hideSurfaceTimer

            interval: Math.max(350, bgRoot.transitionDuration)
            onTriggered: {
                if (bgRoot.walldRendering)
                    bgRoot.delegatedSurfaceHidden = true
            }
        }

        WallpaperParallaxState {
            id: parallaxState

            screen: modelData
        }

        // Fallback behind the wallpaper
        Rectangle {
            id: baseColor

            anchors.fill: parent
            color: Theming.surface
            visible: !bgRoot.walldRendering
            z: -1
        }

        // Desktop right-click menu capture (QML-wallpaper screens; walld mode
        // unmaps this window in steady state and the widget canvas covers it).
        MouseArea {
            id: desktopInputArea

            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            enabled: !MatusEditMode.active && !bgRoot.walldRendering
            onClicked: mouse => MatusEditMode.openDesktopMenu(modelData.name, mouse.x, mouse.y)
        }

        // Oversized pannable plane
        Item {
            id: staticWallpaperContainer

            width: parent.width * parallaxState.zoom
            height: parent.height * parallaxState.zoom
            scale: parallaxState.launcherZoom
            x: -(width - parent.width) * parallaxState.fractionX
            y: -(height - parent.height) * parallaxState.fractionY
            z: 1

            // Scale/size animations (launcherZoom, zoom at origin) don't move x/y (sourceRect)
            onScaleChanged: wallpaperBlur.refreshCapture()
            onWidthChanged: wallpaperBlur.refreshCapture()
            onHeightChanged: wallpaperBlur.refreshCapture()

            Behavior on x {
                enabled: parallaxState.active

                NumberAnimation {
                    duration: parallaxState.settlingX ? parallaxState.settleDuration : MatusMotion.durationLong4
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandardDecel
                }
            }

            Behavior on y {
                enabled: parallaxState.active

                NumberAnimation {
                    duration: parallaxState.settlingY ? parallaxState.settleDuration : MatusMotion.durationLong4
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandardDecel
                }
            }

            Behavior on width {
                enabled: parallaxState.active

                NumberAnimation {
                    duration: MatusMotion.durationLong4
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandardDecel
                }
            }

            Behavior on scale {
                enabled: parallaxState.active

                NumberAnimation {
                    duration: MatusMotion.durationLong4
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandardDecel
                }
            }

            Behavior on height {
                enabled: parallaxState.active

                NumberAnimation {
                    duration: MatusMotion.durationLong4
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandardDecel
                }
            }
        }

        // Frost overlay: blurs the wallpaper while windows are open on this monitor.
        // Frozen capture while idle; live only during a layer entrance transition.
        WindowBlur {
            id: wallpaperBlur

            anchors.fill: parent
            z: 2
            liveCapture: bgRoot._layerTransitioning

            sourceItem: staticWallpaperContainer
            // Visible region of the oversized parallax plane, in plane coordinates
            sourceRect: Qt.rect(-staticWallpaperContainer.x, -staticWallpaperContainer.y, bgRoot.width, bgRoot.height)
            // walld owns rendering: the delegated surface beneath can't be captured from here
            blurActive: MatusWindowFrost.shellFrostActive(monitor)
        }

        // createObject() wrapper
        Component {
            id: wallpaperLayerComp

            WallpaperLayer {}
        }
    }

    // One fresh layer per change
    component WallpaperLayer: Image {
        id: wpLayer

        required property var host
        required property url fallbackSource
        required property url baseFallback
        required property real startScale
        property real startX: 0
        property bool skipEntrance: false
        readonly property bool layerReady: status === Image.Ready
        readonly property alias layerTranslate: layerTranslate
        // Entrance finished (or skipped): frost capture may freeze on this layer
        readonly property bool entranceDone: skipEntrance || (layerReady && opacity >= 1 && scale === 1 && layerTranslate.x === 0)

        function fadeOutAndDestroy() {
            lifecycle.fadeOutAndDestroy()
        }

        // Retry a poster frame after its late extraction lands (thumb_ready).
        function retryPoster(url) {
            if (source !== url)
                source = url
        }

        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
        opacity: skipEntrance ? 1 : 0
        transform: Translate {
            id: layerTranslate

            x: wpLayer.startX
        }
        Component.onDestruction: {
            source = ""
        }
        onStatusChanged: {
            if (status === Image.Ready) {
                if (!skipEntrance)
                    lifecycle.enter()
            } else if (status === Image.Error && source !== fallbackSource)
                source = fallbackSource
            else if (status === Image.Error && source !== baseFallback)
                source = baseFallback
        }

        // Entrance/exit crossfade
        WallpaperLayerLifecycle {
            id: lifecycle

            target: wpLayer
            host: wpLayer.host
        }
    }
}

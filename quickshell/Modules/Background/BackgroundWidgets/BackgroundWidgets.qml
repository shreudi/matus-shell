pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Background
import qs.Modules.Background.EditMode as EditMode
import qs.Modules.Background.BackgroundWidgets.Calendar as CalendarWidgets
import qs.Modules.Background.BackgroundWidgets.Clock as ClockWidgets
import qs.Modules.Background.BackgroundWidgets.Components
import qs.Modules.Background.BackgroundWidgets.CustomPersonal as CustomPersonalWidgets
import qs.Modules.Background.BackgroundWidgets.Images as ImageWidgets
import qs.Modules.Background.BackgroundWidgets.Media as MediaWidgets
import qs.Modules.Background.BackgroundWidgets.Productivity as ProductivityWidgets
import qs.Modules.Background.BackgroundWidgets.System as SystemWidgets
import qs.Modules.Background.BackgroundWidgets.Weather as WeatherWidgets

// Unified bottom-layer canvas for desktop widgets and visualiser
Variants {
    id: root

    // Windows always exist once config loads so the canvas stays the desktop
    // right-click surface; per-widget Loaders gate on backgroundWidgets.enabled.
    model: MatusConfig.configLoaded ? Quickshell.screens : []

    PanelWindow {
        id: canvasWindow

        required property var modelData

        readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
        readonly property bool isPrimary: modelData === Quickshell.screens[0]
        readonly property bool fullscreen: MatusHyprlandState.isMonitorFullscreen(monitor)
        // Edit-mode shrink applies only on the screen being edited
        readonly property bool _isEditScreen: isPrimary && MatusEditMode.monitor === modelData.name
        readonly property bool _editPresented: canvasWindow._isEditScreen && MatusEditMode.presented
        readonly property bool _shouldLoadWidgets: isPrimary && MatusOverlays.shellReady && MatusConfig.configLoaded && MatusConfig.backgroundWidgets.enabled && (!fullscreen || _editPresented)
        readonly property var _liquidBlurMaxes: {
            if (!canvasWindow._shouldLoadWidgets)
                return []
            const isLiquid = style => MatusWidgetRegistry.normalizeWidgetStyle(style) === "liquid"
            const anyVariantEnabled = group => group.v1x1?.enabled || group.v1x2?.enabled || group.v1x3?.enabled || group.v2x2?.enabled || group.v2x3?.enabled || group.compact?.enabled || group.times?.enabled || group.arc?.enabled || group.current?.enabled || group.details?.enabled || group.forecast?.enabled || group.hourly?.enabled || group.shape?.enabled || group.capsule?.enabled || group.card?.enabled
            const isNodeActive = group => {
                if (group.enabled === undefined)
                    return Boolean(anyVariantEnabled(group))
                if (group.freePositioning !== undefined)
                    return group.enabled && (!group.freePositioning || group.showCpu || group.showRam || group.showGpu || group.showDisk || group.showBattery)
                return group.enabled
            }
            const seen = {}
            const result = []
            const nodes = MatusWidgetRegistry.styledWidgetNodes()
            for (let i = 0; i < nodes.length; i++) {
                const group = nodes[i]
                if (!isNodeActive(group) || !isLiquid(group.style))
                    continue
                const blurMax = Theming.resolveLiquidRecipe(group.liquidGlass?.preset || "liquid").blur
                if (!seen[blurMax]) {
                    seen[blurMax] = true
                    result.push(blurMax)
                }
            }
            result.sort((a, b) => a - b)
            return result
        }
        readonly property bool _hasLiquidWidget: canvasWindow._liquidBlurMaxes.length > 0
        readonly property string _wallpaperUrl: canvasWindow._hasLiquidWidget ? MatusWallpaperService.wallpaperUrlForScreen(canvasWindow.modelData) : ""
        readonly property var _editTransform: _editPresented ? MatusEditMode.currentTransform : ({
                scale: 1.0,
                x: 0.0,
                y: 0.0
            })

        visible: (!fullscreen || canvasWindow._editPresented) && (isPrimary || visLoader.active)
        screen: modelData
        // Raise to Top while active in edit mode; drop to Bottom on exit or while
        // a yad file picker is open so the Hyprland dialog stays above the canvas.
        WlrLayershell.layer: (canvasWindow._isEditScreen && MatusEditMode.active && !MatusEditMode.suppressedForPicker) ? WlrLayer.Top : WlrLayer.Bottom
        WlrLayershell.namespace: "matushell:bgwidgets"
        // OnDemand while unlocked or while a widget edits text / is focused on primary screen outside edit mode
        // (required so Wayland delivers Shift/Alt modifier state during unlocked-canvas dragging)
        WlrLayershell.keyboardFocus: (canvasWindow.isPrimary && !MatusEditMode.active && (!gridCanvas.locked || MatusState.desktopWidgetEditing || MatusState.desktopWidgetFocused)) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        // Actual edit mode owns widget editing while active; leaving it
        // re-locks the wrapper canvas so the desktop returns to locked mode.
        Connections {
            function onActiveChanged() {
                if (!MatusEditMode.active && canvasWindow._isEditScreen)
                    gridCanvas.locked = true
            }

            target: MatusEditMode
        }

        // Pure hover sink
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            hoverEnabled: true
        }

        // Desktop right-click menu capture. Declared below the widget tree so
        // wrappers receive widget clicks first; empty canvas reaches this.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            enabled: !MatusEditMode.active
            onClicked: mouse => MatusEditMode.openDesktopMenu(modelData.name, mouse.x, mouse.y)
        }

        // Edit mode / focused unlocked canvas: clicking empty canvas clears selection
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            enabled: MatusEditMode.active || MatusState.desktopWidgetFocused
            onClicked: {
                MatusEditMode.closeWidgetMenu()
                MatusEditMode.clearSelection()
            }
        }

        // Pooled pre-blurred wallpaper backdrops keyed by distinct active blurMax values
        Repeater {
            model: canvasWindow._wallpaperUrl !== "" ? canvasWindow._liquidBlurMaxes : []

            delegate: MatusGlassSource {
                id: pooledBackdrop

                required property real modelData

                active: canvasWindow._hasLiquidWidget && canvasWindow._wallpaperUrl !== ""
                preblur: true
                screen: canvasWindow.screen
                wallpaperUrl: canvasWindow._wallpaperUrl
                blurMax: pooledBackdrop.modelData
                cacheSource: MatusWallpaperService.previewPath.length === 0

                Component.onCompleted: MatusGlassBackdrops.register(canvasWindow.contentItem, pooledBackdrop, pooledBackdrop.modelData)
                Component.onDestruction: MatusGlassBackdrops.unregister(canvasWindow.contentItem, pooledBackdrop, pooledBackdrop.modelData)
            }
        }

        // Pre-warmed single-slot wallpaper texture shared by CardPoster and EditModeBackdrop (no QQuickPixmapCache growth)
        MatusWallpaperSource {
            id: posterSource

            readonly property real _cacheZoom: (MatusConfig.wallpaper.parallaxEnabled && MatusConfig.wallpaper.parallaxZoom > 1.0) ? MatusConfig.wallpaper.parallaxZoom : 1.0

            width: canvasWindow.width
            height: canvasWindow.height
            active: canvasWindow.isPrimary
            wallpaperUrl: MatusWallpaperService.wallpaperUrlForScreen(canvasWindow.modelData)
            decodeSize: Qt.size(Math.round(canvasWindow.width * posterSource._cacheZoom * Screen.devicePixelRatio), Math.round(canvasWindow.height * posterSource._cacheZoom * Screen.devicePixelRatio))
        }

        // Fullscreen frosted wallpaper backdrop covering open windows during edit mode
        Loader {
            anchors.fill: parent
            active: canvasWindow._editPresented

            sourceComponent: EditMode.EditModeBackdrop {
                anchors.fill: parent
                wallpaperSource: posterSource
            }
        }

        // Edit-mode card underlay: sharp wallpaper, clipped grid, and sweep band
        Loader {
            anchors.fill: parent
            active: canvasWindow._editPresented

            sourceComponent: EditMode.CardPoster {
                wallpaperSource: posterSource
                editTransform: canvasWindow._editTransform
                gridVisible: gridCanvas.dragging || gridCanvas.nudging || MatusConfig.backgroundWidgets.alwaysShowGrid
                centerXActive: gridCanvas.centerXActive
                centerYActive: gridCanvas.centerYActive
            }
        }

        // Widgets + visualiser, captured by the frost overlay below
        Item {
            id: desktopStack

            // Explicit frame (not anchors) so the edit-mode shrink can move and
            // scale the whole stack into the card rect
            width: parent.width
            height: parent.height
            x: canvasWindow._editTransform.x
            y: canvasWindow._editTransform.y
            scale: canvasWindow._editTransform.scale
            transformOrigin: Item.TopLeft

            // Audio frequency visualiser (single-FBO rounded clip during edit mode)
            ClippingRectangle {
                id: visClip

                readonly property real _editCornerRadius: (canvasWindow._editPresented && MatusEditMode.progress > 0.001) ? MatusEditMode.cardCornerRadiusForScale(canvasWindow._editTransform.scale) : 0

                anchors.fill: parent
                visible: visLoader.active && visLoader.implicitHeight > 0 && visLoader.implicitWidth > 0
                color: "transparent"
                radius: visClip._editCornerRadius

                Loader {
                    id: visLoader

                    anchors.fill: parent
                    // Destroyed in fullscreen unless edit mode presents the shrunken card
                    active: MatusConfig.configLoaded && MatusConfig.backgroundWidgets.enabled && MatusConfig.visualiser.enabled && MatusCavaService.enabled && (!canvasWindow.fullscreen || canvasWindow._editPresented)
                    sourceComponent: MediaWidgets.BackgroundVisualiser {
                        editMode: canvasWindow._editPresented && MatusEditMode.active
                    }
                }
            }

            // Edit-mode hit target and options handle for the edge visualiser (under gridCanvas widgets)
            Loader {
                anchors.fill: parent
                active: canvasWindow.isPrimary && canvasWindow._editPresented && MatusEditMode.active && visLoader.active
                sourceComponent: EditMode.VisualiserEditOverlay {
                    canvasScale: canvasWindow._editTransform.scale
                }
            }

            // Movable desktop widgets canvas (free-form manual positioning)
            Item {
                id: gridCanvas

                readonly property bool isWidgetCanvas: true
                readonly property real canvasScale: canvasWindow._editTransform.scale
                property bool dragging: false
                property bool nudging: false
                property bool locked: true
                property bool centerXActive: false
                property bool centerYActive: false
                property real guideX: -1
                property real guideY: -1
                property var _wrappers: []

                function registerWrapper(w) {
                    if (!w || gridCanvas._wrappers.indexOf(w) !== -1)
                        return
                    var next = gridCanvas._wrappers.slice()
                    next.push(w)
                    gridCanvas._wrappers = next
                }

                function unregisterWrapper(w) {
                    var idx = gridCanvas._wrappers.indexOf(w)
                    if (idx === -1)
                        return
                    var next = gridCanvas._wrappers.slice()
                    next.splice(idx, 1)
                    gridCanvas._wrappers = next
                }

                function otherWrapperRects(excludeWrapper) {
                    var horizontal = []
                    var vertical = []
                    var list = gridCanvas._wrappers
                    for (var i = 0; i < list.length; i++) {
                        var w = list[i]
                        if (!w || w === excludeWrapper || !w.visible || w.width <= 0 || w.height <= 0)
                            continue
                        var r = w.visualRect()
                        horizontal.push([r.x, r.width])
                        vertical.push([r.y, r.height])
                    }
                    return {
                        horizontal: horizontal,
                        vertical: vertical
                    }
                }

                function setSnapGuides(gx, gy) {
                    gridCanvas.guideX = gx
                    gridCanvas.guideY = gy
                }

                function clearSnapGuides() {
                    gridCanvas.guideX = -1
                    gridCanvas.guideY = -1
                }

                function setDragging(active) {
                    gridCanvas.dragging = active
                }

                function setNudging(active) {
                    gridCanvas.nudging = active
                }

                function setCenterActive(xActive, yActive) {
                    gridCanvas.centerXActive = xActive
                    gridCanvas.centerYActive = yActive
                }

                // Array-backed entries (custom images / stickers) live in plain arrays —
                // rewrite the whole array so the config watcher persists every move, resize and drop
                function commitArrayEntry(node, key, id, patch) {
                    var arr = (node[key] || []).slice()
                    for (let i = 0; i < arr.length; i++) {
                        if (arr[i].id === id)
                            arr[i] = Object.assign({}, arr[i], patch)
                    }
                    node[key] = arr
                }

                function commitImageEntry(id, patch) {
                    gridCanvas.commitArrayEntry(MatusConfig.backgroundWidgets.customImage, "images", id, patch)
                }

                function commitStickerEntry(id, patch) {
                    gridCanvas.commitArrayEntry(MatusConfig.backgroundWidgets.sticker, "stickers", id, patch)
                }

                anchors.fill: parent
                visible: canvasWindow.isPrimary

                // Cookie clock widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.clock.cookie.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.clock.cookie
                        settingsRoute: "widgets/cookie-clock"
                        logTag: "Cookie clock"
                        registryId: "clock.cookie"
                        defaultX: Math.round((canvasWindow.width - 230) / 2)
                        defaultY: Math.round((canvasWindow.height - 230) / 2)

                        ClockWidgets.CookieClock {}
                    }
                }

                // Pixel clock widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.clock.pixel.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.clock.pixel
                        settingsRoute: "widgets/pixel-clock"
                        logTag: "Pixel clock"
                        registryId: "clock.pixel"
                        defaultX: Math.round((canvasWindow.width - 276) / 2)
                        defaultY: Math.round((canvasWindow.height - 252) / 2)

                        ClockWidgets.PixelClock {}
                    }
                }

                // Stacked clock widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.clock.stacked.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.clock.stacked
                        settingsRoute: "widgets/stacked-clock"
                        logTag: "Stacked clock"
                        registryId: "clock.stacked"
                        defaultX: Math.round((canvasWindow.width - 230) / 2)
                        defaultY: Math.round((canvasWindow.height - 230) / 2)

                        ClockWidgets.StackedClock {}
                    }
                }

                // Smooth clock widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.clock.smooth.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.clock.smooth
                        settingsRoute: "widgets/smooth-clock"
                        logTag: "Smooth clock"
                        registryId: "clock.smooth"
                        defaultX: Math.round((canvasWindow.width - 400) / 2)
                        defaultY: Math.round((canvasWindow.height - 150) / 2)

                        ClockWidgets.SmoothClock {}
                    }
                }

                // Shape clock widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.clock.shape.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.clock.shape
                        settingsRoute: "widgets/shape-clock"
                        logTag: "Shape clock"
                        registryId: "clock.shape"
                        defaultX: Math.round((canvasWindow.width - 220) / 2)
                        defaultY: Math.round((canvasWindow.height - 220) / 2)

                        ClockWidgets.ShapeClock {}
                    }
                }

                // Oval clock widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.clock.oval.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.clock.oval
                        settingsRoute: "widgets/oval-clock"
                        logTag: "Oval clock"
                        registryId: "clock.oval"
                        defaultX: Math.round((canvasWindow.width - 220) / 2)
                        defaultY: Math.round((canvasWindow.height - 220) / 2)

                        ClockWidgets.OvalClock {}
                    }
                }

                // Stacked card clock widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.clock.stackedCard.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.clock.stackedCard
                        settingsRoute: "widgets/stacked-card-clock"
                        logTag: "Stacked card clock"
                        registryId: "clock.stackedCard"
                        defaultX: Math.round((canvasWindow.width - 220) / 2)
                        defaultY: Math.round((canvasWindow.height - 220) / 2)

                        ClockWidgets.StackedCardClock {}
                    }
                }

                // World clock widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.clock.world.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.clock.world
                        settingsRoute: "widgets/world-clock"
                        logTag: "World clock"
                        registryId: "clock.world"
                        defaultX: Math.round((canvasWindow.width - 276) / 2)
                        defaultY: Math.round((canvasWindow.height - 220) / 2)

                        ClockWidgets.WorldClock {}
                    }
                }

                // At a glance widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.atAGlance.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.atAGlance
                        settingsRoute: "widgets/at-a-glance"
                        logTag: "At a Glance"
                        registryId: "atAGlance"
                        defaultX: 144
                        defaultY: 168

                        CustomPersonalWidgets.AtAGlance {}
                    }
                }

                // Weather Card 1x1 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.card.v1x1.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.card.v1x1
                        settingsRoute: "widgets/weather-card"
                        logTag: "Weather Card 1x1"
                        registryId: "weather.card.1x1"
                        defaultX: Math.round((canvasWindow.width - 420) / 2)
                        defaultY: 144

                        WeatherWidgets.WeatherCard {
                            sizeMode: "1x1"
                            style: MatusConfig.backgroundWidgets.weather.card.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.card.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.card.v1x1.scale ?? 1.0
                        }
                    }
                }

                // Weather Card 1x2 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.card.v1x2.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.card.v1x2
                        settingsRoute: "widgets/weather-card"
                        logTag: "Weather Card 1x2"
                        registryId: "weather.card.1x2"
                        defaultX: Math.round((canvasWindow.width - 420) / 2) + 36
                        defaultY: 180

                        WeatherWidgets.WeatherCard {
                            sizeMode: "1x2"
                            style: MatusConfig.backgroundWidgets.weather.card.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.card.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.card.v1x2.scale ?? 1.0
                        }
                    }
                }

                // Weather Card 1x3 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.card.v1x3.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.card.v1x3
                        settingsRoute: "widgets/weather-card"
                        logTag: "Weather Card 1x3"
                        registryId: "weather.card.1x3"
                        defaultX: Math.round((canvasWindow.width - 420) / 2) + 72
                        defaultY: 216

                        WeatherWidgets.WeatherCard {
                            sizeMode: "1x3"
                            style: MatusConfig.backgroundWidgets.weather.card.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.card.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.card.v1x3.scale ?? 1.0
                        }
                    }
                }

                // Weather Card 2x3 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.card.v2x3.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.card.v2x3
                        settingsRoute: "widgets/weather-card"
                        logTag: "Weather Card 2x3"
                        registryId: "weather.card.2x3"
                        defaultX: Math.round((canvasWindow.width - 420) / 2) + 108
                        defaultY: 252

                        WeatherWidgets.WeatherCard {
                            sizeMode: "2x3"
                            style: MatusConfig.backgroundWidgets.weather.card.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.card.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.card.v2x3.scale ?? 1.0
                        }
                    }
                }

                // Weather pill widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.pill.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.pill
                        settingsRoute: "widgets/weather-pill"
                        logTag: "Weather pill"
                        registryId: "weather.pill"
                        defaultX: Math.round((canvasWindow.width - 240) / 2)
                        defaultY: 144

                        WeatherWidgets.WeatherPill {}
                    }
                }

                // Sun Compact widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.sun.compact.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.sun.compact
                        settingsRoute: "widgets/weather-sun"
                        logTag: "Sun Compact"
                        registryId: "weather.sun.compact"
                        defaultX: Math.round((canvasWindow.width - 276) / 2)
                        defaultY: 144

                        WeatherWidgets.SunWidget {
                            variant: "compact"
                            style: MatusConfig.backgroundWidgets.weather.sun.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.sun.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.sun.compact.scale ?? 1.0
                        }
                    }
                }

                // Sun Times widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.sun.times.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.sun.times
                        settingsRoute: "widgets/weather-sun"
                        logTag: "Sun Times"
                        registryId: "weather.sun.times"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 36
                        defaultY: 180

                        WeatherWidgets.SunWidget {
                            variant: "times"
                            style: MatusConfig.backgroundWidgets.weather.sun.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.sun.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.sun.times.scale ?? 1.0
                        }
                    }
                }

                // Sun Arc widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.sun.arc.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.sun.arc
                        settingsRoute: "widgets/weather-sun"
                        logTag: "Sun Arc"
                        registryId: "weather.sun.arc"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 72
                        defaultY: 216

                        WeatherWidgets.SunWidget {
                            variant: "arc"
                            style: MatusConfig.backgroundWidgets.weather.sun.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.sun.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.sun.arc.scale ?? 1.0
                        }
                    }
                }

                // Weather Compact widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.widget.compact.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.widget.compact
                        settingsRoute: "widgets/weather-widget"
                        logTag: "Weather Compact"
                        registryId: "weather.widget.compact"
                        defaultX: Math.round((canvasWindow.width - 276) / 2)
                        defaultY: 252

                        WeatherWidgets.WeatherWidget {
                            variant: "compact"
                            style: MatusConfig.backgroundWidgets.weather.widget.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.widget.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.widget.compact.scale ?? 1.0
                        }
                    }
                }

                // Weather Current widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.widget.current.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.widget.current
                        settingsRoute: "widgets/weather-widget"
                        logTag: "Weather Current"
                        registryId: "weather.widget.current"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 36
                        defaultY: 288

                        WeatherWidgets.WeatherWidget {
                            variant: "current"
                            style: MatusConfig.backgroundWidgets.weather.widget.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.widget.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.widget.current.scale ?? 1.0
                        }
                    }
                }

                // Weather Details widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.widget.details.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.widget.details
                        settingsRoute: "widgets/weather-widget"
                        logTag: "Weather Details"
                        registryId: "weather.widget.details"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 72
                        defaultY: 324

                        WeatherWidgets.WeatherWidget {
                            variant: "details"
                            style: MatusConfig.backgroundWidgets.weather.widget.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.widget.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.widget.details.scale ?? 1.0
                        }
                    }
                }

                // Weather Forecast widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.widget.forecast.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.widget.forecast
                        settingsRoute: "widgets/weather-widget"
                        logTag: "Weather Forecast"
                        registryId: "weather.widget.forecast"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 108
                        defaultY: 360

                        WeatherWidgets.WeatherWidget {
                            variant: "forecast"
                            style: MatusConfig.backgroundWidgets.weather.widget.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.widget.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.widget.forecast.scale ?? 1.0
                        }
                    }
                }

                // Weather Hourly widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.weather.widget.hourly.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.weather.widget.hourly
                        settingsRoute: "widgets/weather-widget"
                        logTag: "Weather Hourly"
                        registryId: "weather.widget.hourly"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 144
                        defaultY: 396

                        WeatherWidgets.WeatherWidget {
                            variant: "hourly"
                            style: MatusConfig.backgroundWidgets.weather.widget.style
                            backgroundColorRole: MatusConfig.backgroundWidgets.weather.widget.backgroundColor
                            widgetScale: MatusConfig.backgroundWidgets.weather.widget.hourly.scale ?? 1.0
                        }
                    }
                }

                // Custom free-text widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.customText.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.customText
                        settingsRoute: "widgets/custom-text"
                        logTag: "Custom text"
                        registryId: "customText"
                        defaultX: 64
                        defaultY: 200

                        CustomPersonalWidgets.CustomTextWidget {}
                    }
                }

                // Calendar 1x1 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.calendar.v1x1.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.calendar.v1x1
                        settingsRoute: "widgets/calendar"
                        logTag: "Calendar 1x1"
                        registryId: "calendar.1x1"
                        defaultX: Math.round((canvasWindow.width - 276) / 2)
                        defaultY: 144

                        CalendarWidgets.CalendarWidget {
                            sizeMode: "1x1"
                            style: MatusConfig.backgroundWidgets.calendar.style
                            widgetScale: MatusConfig.backgroundWidgets.calendar.v1x1.scale ?? 1.0
                        }
                    }
                }

                // Calendar 1x2 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.calendar.v1x2.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.calendar.v1x2
                        settingsRoute: "widgets/calendar"
                        logTag: "Calendar 1x2"
                        registryId: "calendar.1x2"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 36
                        defaultY: 180

                        CalendarWidgets.CalendarWidget {
                            sizeMode: "1x2"
                            style: MatusConfig.backgroundWidgets.calendar.style
                            widgetScale: MatusConfig.backgroundWidgets.calendar.v1x2.scale ?? 1.0
                        }
                    }
                }

                // Calendar 2x2 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.calendar.v2x2.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.calendar.v2x2
                        settingsRoute: "widgets/calendar"
                        logTag: "Calendar 2x2"
                        registryId: "calendar.2x2"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 72
                        defaultY: 216

                        CalendarWidgets.CalendarWidget {
                            sizeMode: "2x2"
                            style: MatusConfig.backgroundWidgets.calendar.style
                            widgetScale: MatusConfig.backgroundWidgets.calendar.v2x2.scale ?? 1.0
                        }
                    }
                }

                // Calendar 2x3 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.calendar.v2x3.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.calendar.v2x3
                        settingsRoute: "widgets/calendar"
                        logTag: "Calendar 2x3"
                        registryId: "calendar.2x3"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 108
                        defaultY: 252

                        CalendarWidgets.CalendarWidget {
                            sizeMode: "2x3"
                            style: MatusConfig.backgroundWidgets.calendar.style
                            widgetScale: MatusConfig.backgroundWidgets.calendar.v2x3.scale ?? 1.0
                        }
                    }
                }

                // Todo 1x1 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.todo.v1x1.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.todo.v1x1
                        settingsRoute: "widgets/todo"
                        logTag: "Todo 1x1"
                        registryId: "todo.1x1"
                        defaultX: Math.round((canvasWindow.width - 276) / 2)
                        defaultY: 300

                        ProductivityWidgets.TodoWidget {
                            sizeMode: "1x1"
                            style: MatusConfig.backgroundWidgets.todo.style
                            widgetScale: MatusConfig.backgroundWidgets.todo.v1x1.scale ?? 1.0
                        }
                    }
                }

                // Todo 1x2 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.todo.v1x2.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.todo.v1x2
                        settingsRoute: "widgets/todo"
                        logTag: "Todo 1x2"
                        registryId: "todo.1x2"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 36
                        defaultY: 336

                        ProductivityWidgets.TodoWidget {
                            sizeMode: "1x2"
                            style: MatusConfig.backgroundWidgets.todo.style
                            widgetScale: MatusConfig.backgroundWidgets.todo.v1x2.scale ?? 1.0
                        }
                    }
                }

                // Todo 2x2 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.todo.v2x2.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.todo.v2x2
                        settingsRoute: "widgets/todo"
                        logTag: "Todo 2x2"
                        registryId: "todo.2x2"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 72
                        defaultY: 372

                        ProductivityWidgets.TodoWidget {
                            sizeMode: "2x2"
                            style: MatusConfig.backgroundWidgets.todo.style
                            widgetScale: MatusConfig.backgroundWidgets.todo.v2x2.scale ?? 1.0
                        }
                    }
                }

                // Todo 2x3 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.todo.v2x3.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.todo.v2x3
                        settingsRoute: "widgets/todo"
                        logTag: "Todo 2x3"
                        registryId: "todo.2x3"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 108
                        defaultY: 408

                        ProductivityWidgets.TodoWidget {
                            sizeMode: "2x3"
                            style: MatusConfig.backgroundWidgets.todo.style
                            widgetScale: MatusConfig.backgroundWidgets.todo.v2x3.scale ?? 1.0
                        }
                    }
                }

                // Notes 1x1 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.notes.v1x1.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.notes.v1x1
                        settingsRoute: "widgets/notes"
                        logTag: "Notes 1x1"
                        registryId: "notes.1x1"
                        defaultX: Math.round((canvasWindow.width - 276) / 2)
                        defaultY: 440

                        ProductivityWidgets.NotesWidget {
                            sizeMode: "1x1"
                            style: MatusConfig.backgroundWidgets.notes.style
                            widgetScale: MatusConfig.backgroundWidgets.notes.v1x1.scale ?? 1.0
                        }
                    }
                }

                // Notes 1x2 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.notes.v1x2.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.notes.v1x2
                        settingsRoute: "widgets/notes"
                        logTag: "Notes 1x2"
                        registryId: "notes.1x2"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 36
                        defaultY: 476

                        ProductivityWidgets.NotesWidget {
                            sizeMode: "1x2"
                            style: MatusConfig.backgroundWidgets.notes.style
                            widgetScale: MatusConfig.backgroundWidgets.notes.v1x2.scale ?? 1.0
                        }
                    }
                }

                // Notes 2x2 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.notes.v2x2.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.notes.v2x2
                        settingsRoute: "widgets/notes"
                        logTag: "Notes 2x2"
                        registryId: "notes.2x2"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 72
                        defaultY: 512

                        ProductivityWidgets.NotesWidget {
                            sizeMode: "2x2"
                            style: MatusConfig.backgroundWidgets.notes.style
                            widgetScale: MatusConfig.backgroundWidgets.notes.v2x2.scale ?? 1.0
                        }
                    }
                }

                // Productivity timers widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.timers.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.timers
                        settingsRoute: "widgets/timers"
                        logTag: "Timers"
                        registryId: "timers"
                        defaultX: Math.round((canvasWindow.width - 420) / 2)
                        defaultY: 560

                        ProductivityWidgets.TimersWidget {
                            vertical: MatusConfig.backgroundWidgets.timers.vertical
                        }
                    }
                }

                // System resources widget — Grouped / Inline mode
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.resources.enabled && !MatusConfig.backgroundWidgets.resources.freePositioning

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.resources
                        settingsRoute: "widgets/resources"
                        logTag: "Resources"
                        registryId: "resources"
                        defaultX: Math.round((canvasWindow.width - 420) / 2)
                        defaultY: 700

                        SystemWidgets.ResourcesWidget {
                            vertical: MatusConfig.backgroundWidgets.resources.vertical
                        }
                    }
                }

                // CPU Resource Card — Free mode
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.resources.enabled && MatusConfig.backgroundWidgets.resources.freePositioning && MatusConfig.backgroundWidgets.resources.showCpu

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.resources
                        settingsRoute: "widgets/resources"
                        logTag: "CPU card"
                        posXKey: "cpuX"
                        registryId: "resources"
                        posYKey: "cpuY"
                        defaultX: cfg.x >= 0 ? cfg.x : Math.round((canvasWindow.width - 420) / 2)
                        defaultY: cfg.y >= 0 ? cfg.y : 700

                        SystemWidgets.ResourcesWidget {
                            cardType: "cpu"
                        }
                    }
                }

                // RAM Resource Card — Free mode
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.resources.enabled && MatusConfig.backgroundWidgets.resources.freePositioning && MatusConfig.backgroundWidgets.resources.showRam

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.resources
                        settingsRoute: "widgets/resources"
                        logTag: "RAM card"
                        posXKey: "ramX"
                        registryId: "resources"
                        posYKey: "ramY"
                        defaultX: (cfg.x >= 0 ? cfg.x : Math.round((canvasWindow.width - 420) / 2)) + 144
                        defaultY: cfg.y >= 0 ? cfg.y : 700

                        SystemWidgets.ResourcesWidget {
                            cardType: "ram"
                        }
                    }
                }

                // GPU Resource Card — Free mode
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.resources.enabled && MatusConfig.backgroundWidgets.resources.freePositioning && MatusConfig.backgroundWidgets.resources.showGpu

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.resources
                        settingsRoute: "widgets/resources"
                        logTag: "GPU card"
                        posXKey: "gpuX"
                        registryId: "resources"
                        posYKey: "gpuY"
                        defaultX: (cfg.x >= 0 ? cfg.x : Math.round((canvasWindow.width - 420) / 2)) + 288
                        defaultY: cfg.y >= 0 ? cfg.y : 700

                        SystemWidgets.ResourcesWidget {
                            cardType: "gpu"
                        }
                    }
                }

                // Storage / Disk Resource Card — Free mode
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.resources.enabled && MatusConfig.backgroundWidgets.resources.freePositioning && MatusConfig.backgroundWidgets.resources.showDisk

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.resources
                        settingsRoute: "widgets/resources"
                        logTag: "Disk card"
                        posXKey: "diskX"
                        registryId: "resources"
                        posYKey: "diskY"
                        defaultX: (cfg.x >= 0 ? cfg.x : Math.round((canvasWindow.width - 420) / 2)) + 432
                        defaultY: cfg.y >= 0 ? cfg.y : 700

                        SystemWidgets.ResourcesWidget {
                            cardType: "disk"
                        }
                    }
                }

                // Battery Resource Card — Free mode
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.resources.enabled && MatusConfig.backgroundWidgets.resources.freePositioning && MatusConfig.backgroundWidgets.resources.showBattery

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.resources
                        settingsRoute: "widgets/resources"
                        logTag: "Battery card"
                        posXKey: "batteryX"
                        registryId: "resources"
                        posYKey: "batteryY"
                        defaultX: (cfg.x >= 0 ? cfg.x : Math.round((canvasWindow.width - 420) / 2)) + 576
                        defaultY: cfg.y >= 0 ? cfg.y : 700

                        SystemWidgets.ResourcesWidget {
                            cardType: "battery"
                        }
                    }
                }

                // Expressive resources widget — Grouped / Inline mode
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.expressiveResources.enabled && !MatusConfig.backgroundWidgets.expressiveResources.freePositioning

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.expressiveResources
                        settingsRoute: "widgets/expressive-resources"
                        logTag: "Expressive resources"
                        registryId: "expressiveResources"
                        defaultX: Math.round((canvasWindow.width - 496) / 2)
                        defaultY: 700

                        SystemWidgets.ExpressiveResourcesWidget {
                            vertical: MatusConfig.backgroundWidgets.expressiveResources.vertical
                        }
                    }
                }

                // Expressive resource shapes — Free mode
                Repeater {
                    model: [
                        {
                            cardType: "cpu",
                            logTag: "Expressive CPU",
                            showKey: "showCpu",
                            posXKey: "cpuX",
                            posYKey: "cpuY",
                            offsetX: 0
                        },
                        {
                            cardType: "ram",
                            logTag: "Expressive RAM",
                            showKey: "showRam",
                            posXKey: "ramX",
                            posYKey: "ramY",
                            offsetX: 128
                        },
                        {
                            cardType: "gpu",
                            logTag: "Expressive GPU",
                            showKey: "showGpu",
                            posXKey: "gpuX",
                            posYKey: "gpuY",
                            offsetX: 256
                        },
                        {
                            cardType: "disk",
                            logTag: "Expressive Disk",
                            showKey: "showDisk",
                            posXKey: "diskX",
                            posYKey: "diskY",
                            offsetX: 384
                        },
                        {
                            cardType: "battery",
                            logTag: "Expressive Battery",
                            showKey: "showBattery",
                            posXKey: "batteryX",
                            posYKey: "batteryY",
                            offsetX: 512
                        }
                    ]

                    Loader {
                        id: expressiveFreeLoader

                        required property var modelData

                        active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.expressiveResources.enabled && MatusConfig.backgroundWidgets.expressiveResources.freePositioning && Boolean(MatusConfig.backgroundWidgets.expressiveResources[modelData.showKey])

                        sourceComponent: BackgroundWidgetEntry {
                            cfg: MatusConfig.backgroundWidgets.expressiveResources
                            settingsRoute: "widgets/expressive-resources"
                            logTag: expressiveFreeLoader.modelData.logTag
                            posXKey: expressiveFreeLoader.modelData.posXKey
                            registryId: "expressiveResources"
                            posYKey: expressiveFreeLoader.modelData.posYKey
                            defaultX: (cfg.x >= 0 ? cfg.x : Math.round((canvasWindow.width - 496) / 2)) + expressiveFreeLoader.modelData.offsetX
                            defaultY: cfg.y >= 0 ? cfg.y : 700

                            SystemWidgets.ExpressiveResourcesWidget {
                                cardType: expressiveFreeLoader.modelData.cardType
                            }
                        }
                    }
                }

                // User Card 1x2 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.usercard.v1x2.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.usercard.v1x2
                        settingsRoute: "widgets/user-card"
                        logTag: "User Card 1x2"
                        registryId: "usercard.1x2"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 36
                        defaultY: 596

                        CustomPersonalWidgets.UserCardWidget {
                            sizeMode: "1x2"
                            style: MatusConfig.backgroundWidgets.usercard.style
                            widgetScale: MatusConfig.backgroundWidgets.usercard.v1x2.scale ?? 1.0
                        }
                    }
                }

                // User Card 2x2 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.usercard.v2x2.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.usercard.v2x2
                        settingsRoute: "widgets/user-card"
                        logTag: "User Card 2x2"
                        registryId: "usercard.2x2"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 72
                        defaultY: 632

                        CustomPersonalWidgets.UserCardWidget {
                            sizeMode: "2x2"
                            style: MatusConfig.backgroundWidgets.usercard.style
                            widgetScale: MatusConfig.backgroundWidgets.usercard.v2x2.scale ?? 1.0
                        }
                    }
                }

                // User Card 2x3 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.usercard.v2x3.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.usercard.v2x3
                        settingsRoute: "widgets/user-card"
                        logTag: "User Card 2x3"
                        registryId: "usercard.2x3"
                        defaultX: Math.round((canvasWindow.width - 276) / 2) + 108
                        defaultY: 668

                        CustomPersonalWidgets.UserCardWidget {
                            sizeMode: "2x3"
                            style: MatusConfig.backgroundWidgets.usercard.style
                            widgetScale: MatusConfig.backgroundWidgets.usercard.v2x3.scale ?? 1.0
                        }
                    }
                }

                // Media Player 1x1 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.media.v1x1.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.media.v1x1
                        settingsRoute: "widgets/media"
                        logTag: "Media Player 1x1"
                        registryId: "media.1x1"
                        defaultX: Math.round((canvasWindow.width - 420) / 2)
                        defaultY: 700

                        MediaWidgets.MediaWidget {
                            sizeMode: "1x1"
                            style: MatusConfig.backgroundWidgets.media.style
                            backgroundMode: MatusConfig.backgroundWidgets.media.backgroundMode || "art"
                            widgetScale: MatusConfig.backgroundWidgets.media.v1x1.scale ?? 1.0
                        }
                    }
                }

                // Media Player 1x2 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.media.v1x2.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.media.v1x2
                        settingsRoute: "widgets/media"
                        logTag: "Media Player 1x2"
                        registryId: "media.1x2"
                        defaultX: Math.round((canvasWindow.width - 420) / 2) + 36
                        defaultY: 736

                        MediaWidgets.MediaWidget {
                            sizeMode: "1x2"
                            style: MatusConfig.backgroundWidgets.media.style
                            backgroundMode: MatusConfig.backgroundWidgets.media.backgroundMode || "art"
                            widgetScale: MatusConfig.backgroundWidgets.media.v1x2.scale ?? 1.0
                        }
                    }
                }

                // Media Player 2x2 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.media.v2x2.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.media.v2x2
                        settingsRoute: "widgets/media"
                        logTag: "Media Player 2x2"
                        registryId: "media.2x2"
                        defaultX: Math.round((canvasWindow.width - 420) / 2) + 72
                        defaultY: 772

                        MediaWidgets.MediaWidget {
                            sizeMode: "2x2"
                            style: MatusConfig.backgroundWidgets.media.style
                            backgroundMode: MatusConfig.backgroundWidgets.media.backgroundMode || "art"
                            widgetScale: MatusConfig.backgroundWidgets.media.v2x2.scale ?? 1.0
                        }
                    }
                }

                // Media Player 1x3 widget (dragable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.media.v1x3.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.media.v1x3
                        settingsRoute: "widgets/media"
                        logTag: "Media Player 1x3"
                        registryId: "media.1x3"
                        defaultX: Math.round((canvasWindow.width - 420) / 2) + 108
                        defaultY: 808

                        MediaWidgets.MediaWidget {
                            sizeMode: "1x3"
                            style: MatusConfig.backgroundWidgets.media.style
                            backgroundMode: MatusConfig.backgroundWidgets.media.backgroundMode || "art"
                            widgetScale: MatusConfig.backgroundWidgets.media.v1x3.scale ?? 1.0
                        }
                    }
                }

                // Media Player Shape widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.media.shape.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.media.shape
                        settingsRoute: "widgets/media"
                        logTag: "Media Player Shape"
                        registryId: "media.shape"
                        defaultX: Math.round((canvasWindow.width - 248) / 2)
                        defaultY: 500

                        MediaWidgets.MediaWidget {
                            sizeMode: "shape"
                            style: MatusConfig.backgroundWidgets.media.style
                            backgroundMode: MatusConfig.backgroundWidgets.media.backgroundMode || "art"
                            coverShape: MatusConfig.backgroundWidgets.media.shape.shape || "Cookie9Sided"
                            widgetScale: MatusConfig.backgroundWidgets.media.shape.scale ?? 1.0
                        }
                    }
                }

                // Media Player Capsule widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.media.capsule.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.media.capsule
                        settingsRoute: "widgets/media"
                        logTag: "Media Player Capsule"
                        registryId: "media.capsule"
                        defaultX: Math.round((canvasWindow.width - 92) / 2)
                        defaultY: 420

                        MediaWidgets.MediaWidget {
                            sizeMode: "capsule"
                            style: MatusConfig.backgroundWidgets.media.style
                            backgroundMode: MatusConfig.backgroundWidgets.media.backgroundMode || "art"
                            widgetScale: MatusConfig.backgroundWidgets.media.capsule.scale ?? 1.0
                        }
                    }
                }

                // Media Player Card widget (draggable)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.media.card.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        cfg: MatusConfig.backgroundWidgets.media.card
                        settingsRoute: "widgets/media"
                        logTag: "Media Player Card"
                        registryId: "media.card"
                        defaultX: Math.round((canvasWindow.width - 276) / 2)
                        defaultY: 420

                        MediaWidgets.MediaWidget {
                            sizeMode: "card"
                            style: MatusConfig.backgroundWidgets.media.style
                            backgroundMode: MatusConfig.backgroundWidgets.media.backgroundMode || "art"
                            widgetScale: MatusConfig.backgroundWidgets.media.card.scale ?? 1.0
                        }
                    }
                }

                // Lyrics widget (dragable, resize grip targets font size — GPU-scale exception)
                Loader {
                    active: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.lyrics.enabled

                    sourceComponent: BackgroundWidgetEntry {
                        id: lyricsEntry

                        cfg: MatusConfig.backgroundWidgets.lyrics
                        settingsRoute: "widgets/lyrics"
                        logTag: "Lyrics"
                        registryId: "lyrics"
                        scaleToFontSize: true
                        modeKey: "size"
                        defaultMode: "medium"
                        availableModes: ["small", "medium", "large"]
                        defaultX: Math.round((canvasWindow.width - 420) / 2)
                        defaultY: Math.round((canvasWindow.height - 330) / 2)

                        MediaWidgets.LyricsWidget {
                            locked: lyricsEntry.locked && !MatusEditMode.active
                        }
                    }
                }

                // Custom images (draggable): one wrapper per pinned entry
                Repeater {
                    model: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.customImage.enabled ? (MatusConfig.backgroundWidgets.customImage.images || []) : []

                    delegate: BackgroundWidgetEntry {
                        id: imageWrapper

                        required property var modelData

                        cfg: imageWrapper.modelData
                        logTag: "Custom image"
                        registryId: imageWrapper.modelData.id ? ("customImage:" + imageWrapper.modelData.id) : ""
                        settingsRoute: "widgets/images"
                        defaultX: Math.round((gridCanvas.width - 200) / 2)
                        defaultY: 200
                        resizable: true
                        resizeMode: "2x3"

                        onPositionCommitted: (newX, newY) => {
                            if (MatusEditMode.active && imageWrapper.registryId !== "")
                                MatusEditMode.patchWidget(imageWrapper.registryId, {
                                    x: newX,
                                    y: newY
                                }, {
                                    x: imageWrapper.dragStartX,
                                    y: imageWrapper.dragStartY
                                })
                            else
                                gridCanvas.commitImageEntry(imageWrapper.modelData.id, {
                                    x: newX,
                                    y: newY
                                })
                        }

                        onResizeCommitted: (newScale, newX, newY, posChanged) => {
                            var patch = {
                                scale: newScale
                            }
                            var undoPatch = {
                                scale: imageWrapper.resizeStartScale
                            }
                            if (posChanged) {
                                patch.x = newX
                                patch.y = newY
                                undoPatch.x = imageWrapper.dragStartX
                                undoPatch.y = imageWrapper.dragStartY
                            }
                            if (MatusEditMode.active && imageWrapper.registryId !== "")
                                MatusEditMode.patchWidget(imageWrapper.registryId, patch, undoPatch)
                            else
                                gridCanvas.commitImageEntry(imageWrapper.modelData.id, patch)
                        }

                        ImageWidgets.CustomImageWidget {
                            id: imageComp

                            widgetScale: imageWrapper.widgetScale
                            imagePath: imageWrapper.modelData.path || ""
                            widgetSize: imageWrapper.modelData.size || 200
                            shapeName: imageWrapper.modelData.shape || "Rounded"
                            cornerRadius: imageWrapper.modelData.cornerRadius !== undefined ? imageWrapper.modelData.cornerRadius : 24
                            editMode: !gridCanvas.locked || MatusEditMode.active
                            onPathDropped: cleanPath => {
                                gridCanvas.commitImageEntry(imageWrapper.modelData.id, {
                                    path: cleanPath
                                })
                            }
                        }
                    }
                }

                // Sticker widgets (draggable): one wrapper per sticker entry
                Repeater {
                    model: canvasWindow._shouldLoadWidgets && MatusConfig.backgroundWidgets.sticker.enabled ? (MatusConfig.backgroundWidgets.sticker.stickers || []) : []

                    delegate: BackgroundWidgetEntry {
                        id: stickerWrapper

                        required property var modelData

                        cfg: stickerWrapper.modelData
                        logTag: "Sticker"
                        registryId: stickerWrapper.modelData.id ? ("sticker:" + stickerWrapper.modelData.id) : ""
                        settingsRoute: "widgets/stickers"
                        defaultX: Math.round((gridCanvas.width - 200) / 2)
                        defaultY: 300
                        resizable: true
                        resizeMode: "2x3"

                        onPositionCommitted: (newX, newY) => {
                            if (MatusEditMode.active && stickerWrapper.registryId !== "")
                                MatusEditMode.patchWidget(stickerWrapper.registryId, {
                                    x: newX,
                                    y: newY
                                }, {
                                    x: stickerWrapper.dragStartX,
                                    y: stickerWrapper.dragStartY
                                })
                            else
                                gridCanvas.commitStickerEntry(stickerWrapper.modelData.id, {
                                    x: newX,
                                    y: newY
                                })
                        }

                        onResizeCommitted: (newScale, newX, newY, posChanged) => {
                            var patch = {
                                scale: newScale
                            }
                            var undoPatch = {
                                scale: stickerWrapper.resizeStartScale
                            }
                            if (posChanged) {
                                patch.x = newX
                                patch.y = newY
                                undoPatch.x = stickerWrapper.dragStartX
                                undoPatch.y = stickerWrapper.dragStartY
                            }
                            if (MatusEditMode.active && stickerWrapper.registryId !== "")
                                MatusEditMode.patchWidget(stickerWrapper.registryId, patch, undoPatch)
                            else
                                gridCanvas.commitStickerEntry(stickerWrapper.modelData.id, patch)
                        }

                        CustomPersonalWidgets.StickerWidget {
                            id: stickerComp

                            widgetScale: stickerWrapper.widgetScale
                            imagePath: stickerWrapper.modelData.path || ""
                            widgetSize: stickerWrapper.modelData.size || 200
                            outlineWidth: stickerWrapper.modelData.outlineWidth !== undefined ? stickerWrapper.modelData.outlineWidth : 0
                            glowColor: stickerWrapper.modelData.glowColor || "white"
                            tilt: stickerWrapper.modelData.tilt !== undefined ? stickerWrapper.modelData.tilt : 0
                            widgetOpacity: stickerWrapper.modelData.opacity !== undefined ? stickerWrapper.modelData.opacity : 1.0
                            editMode: !gridCanvas.locked || MatusEditMode.active
                            onPathDropped: cleanPath => {
                                gridCanvas.commitStickerEntry(stickerWrapper.modelData.id, {
                                    path: cleanPath
                                })
                            }
                        }
                    }
                }

                // Alignment tile grid lines for normal non-edit dragging and
                // arrow-key nudging (edit mode renders its swept grid clipped
                // inside CardPoster). Fades via WidgetGridLines.shown.
                WidgetGridLines {
                    anchors.fill: parent
                    z: -1
                    shown: canvasWindow.isPrimary && !MatusEditMode.presented && (gridCanvas.dragging || gridCanvas.nudging)
                    centerXActive: gridCanvas.centerXActive
                    centerYActive: gridCanvas.centerYActive
                }

                // Vertical snap alignment guide
                Rectangle {
                    z: 999
                    visible: gridCanvas.dragging && gridCanvas.guideX >= 0
                    width: Math.max(1, 1 / Math.max(0.2, gridCanvas.canvasScale))
                    height: parent.height
                    x: gridCanvas.guideX - width / 2
                    y: 0
                    color: Theming.primary
                }

                // Horizontal snap alignment guide
                Rectangle {
                    z: 999
                    visible: gridCanvas.dragging && gridCanvas.guideY >= 0
                    width: parent.width
                    height: Math.max(1, 1 / Math.max(0.2, gridCanvas.canvasScale))
                    x: 0
                    y: gridCanvas.guideY - height / 2
                    color: Theming.primary
                }
            }
        }

        // Frost overlay: blurs widgets + visualiser while windows are open on this monitor.
        // Skipped in walld mode (matushell:frost handles it) and during edit mode/exit
        // (desktopStack is transformed into CardPoster, so an unscaled capture would duplicate it).
        // Live only for the visualiser; otherwise frozen and refreshed at 1 Hz below
        // (clocks/resources/media behind frost never go stale, at ~1/60 the capture cost).
        WindowBlur {
            id: widgetBlur

            anchors.fill: parent
            liveCapture: visLoader.active
            sourceItem: desktopStack
            blurActive: !canvasWindow._editPresented && (canvasWindow.isPrimary || visLoader.active) && MatusWindowFrost.shellFrostActive(canvasWindow.monitor)
        }

        // 1 Hz frost-refresh tick; no-op while frost is inactive or the visualiser is live
        SystemClock {
            precision: SystemClock.Seconds
            onDateChanged: if (canvasWindow.isPrimary)
                widgetBlur.refreshCapture()
        }
    }
}

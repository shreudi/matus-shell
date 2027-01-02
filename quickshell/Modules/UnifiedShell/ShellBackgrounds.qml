pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Components.Animations
import qs.Modules.Bar
import qs.Modules.Drawers
import qs.Modules.Bar.Background as BarBackgrounds
import qs.Modules.Bar.Island
import qs.Modules.Bar.Popout
import qs.Modules.Bar.Sidebar as BarSidebar
import qs.Modules.Drawers.Dock

Item {
    id: root

    property var targetScreen: null
    property var bar: null
    property var drawers: null
    property real outerClipRadius: 0

    readonly property var deforms: {
        const merged = {}
        for (let i = 0; i < root._feeders.length; i++) {
            const d = root._feeders[i].deforms
            if (!d)
                continue
            for (const key in d)
                merged[key] = d[key]
        }
        return merged
    }

    property HyprlandMonitor _monitor: targetScreen ? Hyprland.monitorFor(targetScreen) : null
    readonly property bool _fullscreen: MatusHyprlandState.isMonitorFullscreen(_monitor)
    readonly property int _baseThickness: MatusConfig.bar.connectedFrameThickness
    readonly property real _fullscreenRevealProgress: {
        const barP = root.bar ? root.bar.state.revealProgress : 0
        const islandP = (root.bar && root.bar.geometry && root.bar.geometry.isVertical && root.bar.geometry.isDynamicIslandActive) ? root.bar.state.dynamicIslandRevealProgress : 0
        const drawerP = root._panelRevealProgress
        const topPopoutP = popoutBg.topRevealProgress
        return Math.max(0, Math.min(1, Math.max(barP, islandP, drawerP, topPopoutP)))
    }
    readonly property bool _frameRingVisible: MatusConfig.bar.mode === "connected" && (!_fullscreen || (root._hasBar && MatusEditMode.presented) || root._fullscreenRevealProgress > 0)
    property real _editFrameProgress: (!(root._hasBar && MatusEditMode.active) || MatusEditMode.showBar || MatusEditMode.showDock) ? 1.0 : 0.0
    readonly property real _hoverProgress: {
        if (!_frameRingVisible)
            return 0
        if (_fullscreen && !(root._hasBar && MatusEditMode.presented))
            return root._fullscreenRevealProgress
        return 1
    }
    readonly property real _frameScale: root._hoverProgress * root._editFrameProgress

    // Hugging-mode bars and sidebars blend directly into the frame strip.
    readonly property real _topThickness: {
        if (root._barOrientation === BarGeometry.Orientation.Horizontal && root._barEdge === BarGeometry.Edge.Start && root._isHugging && root._frameRingVisible)
            return root._barContentHeight * root._barRevealProgress + root._baseThickness * root._frameScale * (1 - root._barRevealProgress)
        return root._baseThickness * root._frameScale
    }
    readonly property real _leftThickness: {
        if (sidebarBg.frameFillActive && sidebarBg.frameFillLeft && root._frameRingVisible)
            return sidebarBg.frameFillWidth + root._baseThickness * root._frameScale * (1 - sidebarBg.frameFillProgress)
        if (root._barOrientation === BarGeometry.Orientation.Vertical && root._barEdge === BarGeometry.Edge.Start && root._isHugging && root._frameRingVisible)
            return root._barContentHeight * root._barRevealProgress + root._baseThickness * root._frameScale * (1 - root._barRevealProgress)
        return root._baseThickness * root._frameScale
    }
    readonly property real _rightThickness: {
        if (sidebarBg.frameFillActive && !sidebarBg.frameFillLeft && root._frameRingVisible)
            return sidebarBg.frameFillWidth + root._baseThickness * root._frameScale * (1 - sidebarBg.frameFillProgress)
        if (root._barOrientation === BarGeometry.Orientation.Vertical && root._barEdge === BarGeometry.Edge.End && root._isHugging && root._frameRingVisible)
            return root._barContentHeight * root._barRevealProgress + root._baseThickness * root._frameScale * (1 - root._barRevealProgress)
        return root._baseThickness * root._frameScale
    }
    readonly property real _bottomThickness: {
        if (root._barOrientation === BarGeometry.Orientation.Horizontal && root._barEdge === BarGeometry.Edge.End && root._isHugging && root._frameRingVisible)
            return root._barContentHeight * root._barRevealProgress + root._baseThickness * root._frameScale * (1 - root._barRevealProgress)
        return root._baseThickness * root._frameScale
    }
    readonly property real _innerRadius: {
        if (_fullscreen && !(root._hasBar && MatusEditMode.presented))
            return MatusConfig.appearance.screenCorners.radius * root._fullscreenRevealProgress
        return MatusConfig.appearance.screenCorners.radius * root._editFrameProgress
    }
    readonly property int _barOrientation: bar && bar.geometry ? bar.geometry.orientation : ((MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right") ? BarGeometry.Orientation.Vertical : BarGeometry.Orientation.Horizontal)
    readonly property int _barEdge: bar && bar.geometry ? bar.geometry.edge : ((MatusConfig.bar.position === "bottom" || MatusConfig.bar.position === "right") ? BarGeometry.Edge.End : BarGeometry.Edge.Start)
    readonly property real _barRevealProgress: bar ? bar.state.revealProgress : 1
    readonly property bool _hasBar: {
        if (!bar)
            return false
        if (!bar.screen)
            return true
        return bar.screen === targetScreen
    }
    readonly property real _barContentHeight: bar ? bar.geometry.thickness : 0
    readonly property bool _isHugging: bar && bar.geometry.isHugging
    readonly property real _panelRevealProgress: drawerBg.panelRevealProgress
    readonly property var _feeders: [barBg.fieldFeed, popoutBg.fieldFeed, drawerBg.fieldFeed, sidebarBg.fieldFeed, islandBg.fieldFeed]

    function _insertStrongestDent(strongest: var, dent: var): void {
        if (!dent)
            return
        let insertAt = strongest.length
        for (let j = 0; j < strongest.length; j++) {
            if (Math.abs(dent.depth) > Math.abs(strongest[j].depth)) {
                insertAt = j
                break
            }
        }
        strongest.splice(insertAt, 0, dent)
        if (strongest.length > 3)
            strongest.pop()
    }

    function _strongestDents() {
        const strongest = []
        for (let i = 0; i < root._feeders.length; i++) {
            const feeder = root._feeders[i]
            if (!feeder)
                continue
            if (feeder.dent)
                root._insertStrongestDent(strongest, feeder.dent)
            if (feeder.dents) {
                for (let k = 0; k < feeder.dents.length; k++)
                    root._insertStrongestDent(strongest, feeder.dents[k])
            }
        }
        return strongest
    }

    Behavior on _editFrameProgress {
        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    Item {
        id: shellBackground

        // Single group-opacity fade; opaque 1.0 and Liquid Glass allocate zero FBOs.
        opacity: Theming.liquidGlassActive ? 1.0 : Theming.shellSurfaceOpacity
        layer.enabled: !Theming.liquidGlassActive && Theming.shellSurfaceOpacity < 0.999
        anchors.fill: parent

        BarBackgrounds.BarBackground {
            id: barBg

            bar: root.bar
            targetScreen: root.targetScreen
            frameRingVisible: root._frameRingVisible
            popoutMotion: popoutBg.barMotion
        }

        DrawerBackground {
            id: drawerBg

            drawers: root.drawers
            frameActive: root._frameRingVisible
        }

        BarPopoutBackground {
            id: popoutBg

            hasBar: root._hasBar
            frameActive: root._frameRingVisible
        }

        BarSidebar.SidebarBackground {
            id: sidebarBg

            bar: root.bar
            targetScreen: root.targetScreen
            frameActive: root._frameRingVisible
        }

        DockPreviewBackground {
            id: dockPreviewBg

            drawers: root.drawers
        }

        IslandConnectedBackground {
            id: islandBg

            bar: root.bar
            frameActive: root._frameRingVisible
        }

        // Single SDF field for frame ring and all connected feeder silhouettes
        BlobField {
            id: shellField

            anchors.fill: parent
            tint: Theming.surface
            floatTint: Theming.surface
            smoothing: 14
            outerRadius: root.outerClipRadius
            framed: root._frameRingVisible
            frameLeft: root._leftThickness
            frameTop: root._topThickness
            frameRight: root._rightThickness
            frameBottom: root._bottomThickness
            frameRadius: root._innerRadius
            shadowEnabled: MatusConfig.appearance.shadows.enabled
            shadowRadius: Theming.shellShadowBlurMax
            shadowColor: Theming.shellShadowColor
            shadowOpacity: Theming.shellShadowOpacity
            borderWidth: Theming.shellBorderWidth
            borderColor: Theming.shellBorderBaseColor
            borderOpacity: Theming.shellBorderLayerOpacity
            liquidGlass: Theming.liquidGlassActive
            providesBackdrop: true
            dents: root._strongestDents()
            shapeDent: popoutBg.fieldFeed.shapeDent
            shapes: {
                const out = []
                const feeders = root._feeders
                for (let i = 0; i < feeders.length; i++) {
                    const list = feeders[i].shapes
                    if (!list)
                        continue
                    for (let j = 0; j < list.length; j++)
                        out.push(list[j])
                }
                return out
            }
        }
    }
}

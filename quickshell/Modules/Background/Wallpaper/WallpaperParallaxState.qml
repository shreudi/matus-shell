pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Modules.Bar

// Per-screen parallax state for the wallpaper fallback plane
Item {
    id: root

    required property var screen

    readonly property bool active: MatusConfig.wallpaper.parallaxEnabled && MatusConfig.wallpaper.parallaxZoom > 1.0
    readonly property real zoom: active ? MatusConfig.wallpaper.parallaxZoom : 1.0
    readonly property int chunkSize: 10
    readonly property real openNudge: 1 / (chunkSize - 1) / 2
    readonly property int wsId: {
        if (MatusEditMode.focusBounceActive && MatusEditMode.targetWorkspaceId > 0 && screen && screen.name === MatusEditMode.monitor)
            return MatusEditMode.targetWorkspaceId
        return Math.max(1, Hyprland.monitorFor(screen)?.activeWorkspace?.id ?? 1)
    }
    readonly property real workspaceFraction: ((wsId - 1) % chunkSize) / (chunkSize - 1)
    readonly property bool isBarScreen: MatusOverlays.barContent?.screen === screen
    readonly property bool panelEngaged: MatusConfig.wallpaper.parallaxPanel && isBarScreen && MatusOverlays.activeOverlay !== null && MatusOverlays.activeOverlay.isOpen === true
    readonly property var panelOverlay: panelEngaged ? MatusOverlays.activeOverlay : null
    readonly property bool panelIsMiddle: panelOverlay ? (panelOverlay.fixedMiddlePan === true) : false
    readonly property bool launcherActive: isBarScreen && MatusOverlays.drawersContent?.launcherActive === true
    readonly property real nudgeX: {
        if (!panelOverlay || panelIsMiddle)
            return 0
        // Edge-docked sidebar: opens on right edge by default, or left when bar is on right.
        if (panelOverlay.isSidebar === true)
            return (panelOverlay.isLeft === true) ? -openNudge : openNudge
        // Vertical bar: side panels always open towards the bar, fixed nudge.
        if (MatusOverlays.barContent?.geometry?.orientation === BarGeometry.Orientation.Vertical)
            return MatusOverlays.barContent?.geometry?.edge === BarGeometry.Edge.Start ? -openNudge : openNudge
        return (!screen || screen.width <= 0) ? 0 : clampSigned1((panelOverlay.parallaxPanX / screen.width - 0.5) * 2) * openNudge
    }
    readonly property real nudgeY: {
        const launcher = launcherActive ? -openNudge : 0
        if (!panelOverlay || !panelIsMiddle)
            return launcher
        const isBarBottom = (MatusOverlays.barContent?.geometry?.orientation === BarGeometry.Orientation.Horizontal && MatusOverlays.barContent?.geometry?.edge === BarGeometry.Edge.End)
        return (isBarBottom ? -openNudge : openNudge) + launcher
    }
    readonly property real launcherZoom: (active && MatusConfig.wallpaper.launcherZoom && launcherActive) ? MatusConfig.wallpaper.launcherZoomAmount : 1.0
    property real fractionX: clamp01((MatusConfig.wallpaper.parallaxVertical ? 0.5 : workspaceFraction) + nudgeX)
    property real fractionY: clamp01((MatusConfig.wallpaper.parallaxVertical ? workspaceFraction : 0.5) + nudgeY)
    property bool settlingX: false
    property bool settlingY: false
    property real prevNudgeX: 0
    property real prevNudgeY: 0
    readonly property int settleDuration: MatusMotion.durationExtraLong3

    function clamp01(value) {
        return Math.max(0, Math.min(1, value))
    }

    function clampSigned1(value) {
        return Math.max(-1, Math.min(1, value))
    }

    onNudgeXChanged: {
        settlingX = Math.abs(nudgeX) < Math.abs(prevNudgeX)
        prevNudgeX = nudgeX
        fractionX = clamp01((MatusConfig.wallpaper.parallaxVertical ? 0.5 : workspaceFraction) + nudgeX)
    }

    onNudgeYChanged: {
        settlingY = Math.abs(nudgeY) < Math.abs(prevNudgeY)
        prevNudgeY = nudgeY
        fractionY = clamp01((MatusConfig.wallpaper.parallaxVertical ? workspaceFraction : 0.5) + nudgeY)
    }

    onWorkspaceFractionChanged: {
        if (MatusConfig.wallpaper.parallaxVertical) {
            settlingY = false
            fractionY = clamp01(workspaceFraction + nudgeY)
        } else {
            settlingX = false
            fractionX = clamp01(workspaceFraction + nudgeX)
        }
    }

    Component.onCompleted: {
        prevNudgeX = nudgeX
        prevNudgeY = nudgeY
    }

    Connections {
        function onParallaxVerticalChanged() {
            root.settlingX = false
            root.settlingY = false
            root.fractionX = root.clamp01((MatusConfig.wallpaper.parallaxVertical ? 0.5 : root.workspaceFraction) + root.nudgeX)
            root.fractionY = root.clamp01((MatusConfig.wallpaper.parallaxVertical ? root.workspaceFraction : 0.5) + root.nudgeY)
        }

        target: MatusConfig.wallpaper
    }
}

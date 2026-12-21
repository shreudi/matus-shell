pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Services

Item {
    id: root

    property var screen: null
    property var geometry: null
    readonly property HyprlandMonitor monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property bool fullscreen: MatusHyprlandState.isMonitorFullscreen(monitor)
    readonly property string visibleSpecialWsName: {
        if (!monitor || !monitor.lastIpcObject)
            return ""

        const sp = monitor.lastIpcObject.specialWorkspace
        return (sp && sp.name) ? sp.name : ""
    }
    readonly property var specialWorkspace: {
        if (visibleSpecialWsName === "")
            return null

        return Hyprland.workspaces.values.find(ws => ws.name === visibleSpecialWsName) || null
    }
    readonly property bool hasWindows: {
        if (specialWorkspace)
            return specialWorkspace.toplevels.values.length > 0

        return (monitor && monitor.activeWorkspace) ? monitor.activeWorkspace.toplevels.values.length > 0 : false
    }
    readonly property bool effectiveAutoHide: (fullscreen && !MatusEditMode.presented) || MatusConfig.bar.autoHide === "always" || (MatusConfig.bar.autoHide === "smart" && hasWindows)
    // Vertical island follows its own IslandSettings auto-hide, not the bar's.
    readonly property bool dynamicIslandEffectiveAutoHide: (fullscreen && !MatusEditMode.presented) || MatusConfig.bar.island.autoHide === "always" || (MatusConfig.bar.island.autoHide === "smart" && hasWindows)
    readonly property bool hoverZoneActive: effectiveAutoHide && !fullscreen && !MatusEditMode.presented
    readonly property bool dynamicIslandHoverZoneActive: dynamicIslandEffectiveAutoHide && !fullscreen && !MatusEditMode.presented

    // Derived from BarGeometry (injected via geometry).
    readonly property int orientation: geometry ? geometry.orientation : BarGeometry.Orientation.Horizontal
    readonly property int edge: geometry ? geometry.edge : BarGeometry.Edge.Start
    property bool topHovered: false
    property bool contentHovered: false
    property bool bottomHovered: false
    property bool dynamicIslandBridgeHovered: false
    property bool dynamicIslandHovered: false
    property bool dynamicIslandTopHovered: false
    property bool dashboardTopHovered: false
    property bool dynamicIslandExpanded: false
    property var dynamicIsland: null
    readonly property real thickness: geometry ? geometry.thickness : 0
    readonly property real edgePadStart: geometry ? geometry.padStart : 0
    readonly property real edgePadEnd: geometry ? geometry.padEnd : 0
    readonly property real dynamicIslandFarEdge: geometry ? geometry.dynamicIslandFarEdge : 0
    readonly property bool isDynamicIslandPill: geometry ? geometry.isDynamicIslandPill : false
    readonly property bool isDynamicIslandActive: geometry ? geometry.isDynamicIslandActive : false
    readonly property bool _isFloatMode: geometry ? geometry.isFloat : (MatusConfig.bar.mode === "float")
    // Vertical top-centered island/dashboard do not pull the side bar in; pendingBarReveals still does.
    readonly property bool barReveal: {
        if (MatusLockService.locked || MatusLockService.lockPending)
            return false
        if (MatusEditMode.active)
            return MatusEditMode.showBar
        return !effectiveAutoHide || (hoverZoneActive && (topHovered || contentHovered || bottomHovered || dynamicIslandBridgeHovered || (orientation !== BarGeometry.Orientation.Vertical && dynamicIslandHovered))) || (MatusOverlays.activePopups > 0 && !(orientation === BarGeometry.Orientation.Vertical && MatusOverlays.activeOverlay && (MatusOverlays.activeOverlay === dynamicIsland || MatusOverlays.activeOverlay.isEdgeAnchored === true) && MatusOverlays.pendingBarReveals === 0)) || (orientation !== BarGeometry.Orientation.Vertical && isDynamicIslandActive && MatusConfig.bar.island.osd && (MatusOsdModel.progressActive || MatusOsdModel.textActive)) || (orientation !== BarGeometry.Orientation.Vertical && isDynamicIslandActive && MatusConfig.bar.island.notificationsPopup && MatusNotificationService.popups.length > 0)
    }
    // Vertical pill island uses its own top-edge trigger independent of the side bar.
    readonly property bool dynamicIslandReveal: {
        if (orientation !== BarGeometry.Orientation.Vertical || !isDynamicIslandActive)
            return barReveal
        if (MatusLockService.locked || MatusLockService.lockPending)
            return false
        if (MatusEditMode.active)
            return MatusEditMode.showBar
        return !dynamicIslandEffectiveAutoHide || dynamicIslandTopHovered || (dynamicIsland && dynamicIsland.isHovered) || dynamicIslandExpanded || (isDynamicIslandActive && MatusConfig.bar.island.osd && (MatusOsdModel.progressActive || MatusOsdModel.textActive)) || (isDynamicIslandActive && MatusConfig.bar.island.notificationsPopup && MatusNotificationService.popups.length > 0)
    }

    property bool _ready: false
    property int _revealDuration: MatusMotion.durationDefaultSpatial
    property var _revealCurve: MatusMotion.curveDefaultSpatial
    property int _islandRevealDuration: MatusMotion.durationDefaultSpatial
    property var _islandRevealCurve: MatusMotion.curveDefaultSpatial
    property real revealProgress: 0
    property real dynamicIslandRevealProgress: 0
    readonly property real dynamicIslandSilhouetteProgress: orientation === BarGeometry.Orientation.Vertical && isDynamicIslandActive ? dynamicIslandRevealProgress : revealProgress
    property real orientationOffsetX: 0
    property real orientationOffsetY: 0

    // Across-axis hide distance; along-axis flip slide lives in alongOffset.
    readonly property real acrossOffset: (1 - Math.min(1, revealProgress)) * ((edge === BarGeometry.Edge.End) ? 1 : -1) * (thickness + ((edge === BarGeometry.Edge.End) ? edgePadEnd : edgePadStart) + Math.round(10 * Theming.paddingMultiplier))
    // Island hide distance uses far edge + overshoot; vertical island always exits upward (-1).
    readonly property real dynamicIslandRevealTranslateY: (orientation === BarGeometry.Orientation.Vertical && isDynamicIslandActive) ? ((1 - Math.min(1, dynamicIslandRevealProgress)) * -1 * (dynamicIslandFarEdge + Math.round(10 * Theming.paddingMultiplier))) : (isDynamicIslandPill ? ((1 - Math.min(1, revealProgress)) * ((orientation === BarGeometry.Orientation.Horizontal && edge === BarGeometry.Edge.End) ? 1 : -1) * (dynamicIslandFarEdge + Math.round(10 * Theming.paddingMultiplier))) : acrossOffset)

    // Centralized axis-swap offsets: along is the flip slide, across is the reveal hide distance.
    readonly property real alongOffset: orientation === BarGeometry.Orientation.Vertical ? orientationOffsetY : orientationOffsetX
    readonly property var offsetDelta: geometry ? geometry.offsetDelta(alongOffset, acrossOffset) : Qt.rect(0, 0, 0, 0)

    function _updateRevealMotion() {
        _revealDuration = _isFloatMode ? (barReveal ? MatusMotion.durationMedium4 : MatusMotion.durationMedium3) : (barReveal ? MatusMotion.durationDefaultSpatial : MatusMotion.durationLong3)
        _revealCurve = _isFloatMode ? (barReveal ? MatusMotion.curveEmphasizedDecel : MatusMotion.curveEmphasizedAccel) : MatusMotion.curveDefaultSpatial
    }

    function _updateIslandRevealMotion() {
        _islandRevealDuration = isDynamicIslandPill ? (dynamicIslandReveal ? MatusMotion.durationMedium4 : MatusMotion.durationMedium3) : (dynamicIslandReveal ? MatusMotion.durationDefaultSpatial : MatusMotion.durationLong3)
        _islandRevealCurve = isDynamicIslandPill ? (dynamicIslandReveal ? MatusMotion.curveEmphasizedDecel : MatusMotion.curveEmphasizedAccel) : MatusMotion.curveDefaultSpatial
    }

    Component.onCompleted: {
        _updateRevealMotion()
        _updateIslandRevealMotion()
        revealProgress = barReveal ? 1 : 0
        dynamicIslandRevealProgress = dynamicIslandReveal ? 1 : 0
        _ready = true
    }

    onBarRevealChanged: {
        _updateRevealMotion()
        revealProgress = barReveal ? 1 : 0
        if (MatusOverlays.shellReady)
            MatusSoundService.playPanel(barReveal)
    }

    onDynamicIslandRevealChanged: {
        _updateIslandRevealMotion()
        dynamicIslandRevealProgress = dynamicIslandReveal ? 1 : 0
        if (MatusOverlays.shellReady && orientation === BarGeometry.Orientation.Vertical && isDynamicIslandActive)
            MatusSoundService.playPanel(dynamicIslandReveal)
    }

    // Restart slide-in when orientation or edge flips.
    Connections {
        function onOrientationChanged() {
            if (!MatusOverlays.shellReady)
                return
            if (geometry.isVertical)
                orientationAnimY.restart()
            else
                orientationAnim.restart()
        }

        function onEdgeChanged() {
            if (!MatusOverlays.shellReady)
                return
            if (geometry.isVertical)
                orientationAnimY.restart()
            else
                orientationAnim.restart()
        }

        target: geometry
    }

    // Dashboard top strip hover opens the dashboard; owned here so the hitbox layout stays logic-free.
    Connections {
        function onDashboardTopHoveredChanged() {
            if (MatusEditMode.presented)
                return
            const hovered = root.dashboardTopHovered
            if (hovered && !MatusOverlays.activeOverlay)
                MatusOverlays.requestOverlay("dashboard", "toggleWithView", ["home", null])
        }

        target: root
    }

    NumberAnimation {
        id: orientationAnim

        target: root
        property: "orientationOffsetX"
        from: ((geometry && geometry.edge === BarGeometry.Edge.End) ? 1 : -1) * Math.round(geometry ? geometry.windowWidth : 0)
        to: 0
        duration: MatusMotion.durationDefaultSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveDefaultSpatial
    }

    NumberAnimation {
        id: orientationAnimY

        target: root
        property: "orientationOffsetY"
        from: ((geometry && geometry.edge === BarGeometry.Edge.End) ? 1 : -1) * Math.round(geometry ? geometry.windowHeight : 0)
        to: 0
        duration: MatusMotion.durationDefaultSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveDefaultSpatial
    }

    Behavior on revealProgress {
        enabled: root._ready && MatusOverlays.shellReady

        // Float modes (pill and isolated) match Sidebar float's emphasized motion tokens.
        NumberAnimation {
            duration: root._revealDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._revealCurve
        }
    }

    Behavior on dynamicIslandRevealProgress {
        enabled: root._ready && MatusOverlays.shellReady

        // Pill island matches Sidebar float's emphasized motion tokens.
        NumberAnimation {
            duration: root._islandRevealDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._islandRevealCurve
        }
    }
}

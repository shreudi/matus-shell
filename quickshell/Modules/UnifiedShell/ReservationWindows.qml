pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Modules.Bar

Item {
    id: root

    readonly property var _barScreen: Quickshell.screens[0]

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope

            required property var modelData
            readonly property var screen: modelData
            readonly property bool _isPrimary: screen === root._barScreen
            readonly property var _monitor: Hyprland.monitorFor(screen)
            readonly property bool _fullscreen: MatusHyprlandState.isMonitorFullscreen(_monitor)
            readonly property bool _fullscreenDisabled: _fullscreen && MatusState.disableShellOnFullscreen
            readonly property bool _frameVisible: MatusConfig.bar.mode === "connected" && !_fullscreen
            readonly property int _frameZone: _frameVisible ? MatusConfig.bar.connectedFrameThickness : -1

            // Top reservation
            PanelWindow {
                screen: screenScope.screen
                visible: MatusOverlays.shellReady && !screenScope._fullscreenDisabled && exclusiveZone > 0
                color: "transparent"
                WlrLayershell.namespace: "matushell:reservation"
                WlrLayershell.layer: WlrLayer.Top
                exclusionMode: ExclusionMode.Normal
                anchors.top: true
                anchors.left: true
                anchors.right: true
                exclusiveZone: {
                    const bar = MatusOverlays.barContent
                    const drawers = MatusOverlays.drawersContent
                    const isBarTop = !bar || (bar.geometry.orientation === BarGeometry.Orientation.Horizontal && bar.geometry.edge === BarGeometry.Edge.Start)
                    const isDockTop = drawers && drawers.dockPosition === "top"
                    const bz = (screenScope._isPrimary && isBarTop && bar) ? bar.geometry.reservationZone : -1
                    const dz = (screenScope._isPrimary && isDockTop) ? drawers.dockReservationZone : -1
                    const iz = (screenScope._isPrimary && bar && bar.geometry.isVertical && bar.geometry.isDynamicIslandActive && !bar.state.dynamicIslandEffectiveAutoHide) ? Math.round(bar.geometry.dynamicIslandFarEdge) : -1
                    return Math.max(screenScope._frameZone, Math.max(bz, Math.max(dz, iz)))
                }

                mask: Region {
                    item: null
                }
            }

            // Bottom reservation
            PanelWindow {
                screen: screenScope.screen
                visible: MatusOverlays.shellReady && !screenScope._fullscreenDisabled && exclusiveZone > 0
                color: "transparent"
                WlrLayershell.namespace: "matushell:reservation"
                WlrLayershell.layer: WlrLayer.Top
                exclusionMode: ExclusionMode.Normal
                anchors.bottom: true
                anchors.left: true
                anchors.right: true
                exclusiveZone: {
                    const bar = MatusOverlays.barContent
                    const drawers = MatusOverlays.drawersContent
                    const isBarBottom = bar && bar.geometry.orientation === BarGeometry.Orientation.Horizontal && bar.geometry.edge === BarGeometry.Edge.End
                    const isDockBottom = drawers && drawers.dockPosition === "bottom"
                    const bz = (screenScope._isPrimary && isBarBottom && bar) ? bar.geometry.reservationZone : -1
                    const dz = (screenScope._isPrimary && isDockBottom) ? drawers.dockReservationZone : -1
                    return Math.max(screenScope._frameZone, Math.max(bz, dz))
                }

                mask: Region {
                    item: null
                }
            }

            // Left reservation
            PanelWindow {
                screen: screenScope.screen
                visible: MatusOverlays.shellReady && !screenScope._fullscreenDisabled && exclusiveZone > 0
                color: "transparent"
                WlrLayershell.namespace: "matushell:reservation"
                WlrLayershell.layer: WlrLayer.Top
                exclusionMode: ExclusionMode.Normal
                anchors.left: true
                anchors.top: true
                anchors.bottom: true
                exclusiveZone: {
                    const bar = MatusOverlays.barContent
                    const drawers = MatusOverlays.drawersContent
                    const bz = (screenScope._isPrimary && bar && bar.geometry.isVertical && bar.geometry.edge === BarGeometry.Edge.Start) ? bar.geometry.reservationZone : -1
                    const dz = (screenScope._isPrimary && drawers && drawers.dockPosition === "left") ? drawers.dockReservationZone : -1
                    return Math.max(screenScope._frameZone, Math.max(bz, dz))
                }

                mask: Region {
                    item: null
                }
            }

            // Right reservation
            PanelWindow {
                screen: screenScope.screen
                visible: MatusOverlays.shellReady && !screenScope._fullscreenDisabled && exclusiveZone > 0
                color: "transparent"
                WlrLayershell.namespace: "matushell:reservation"
                WlrLayershell.layer: WlrLayer.Top
                exclusionMode: ExclusionMode.Normal
                anchors.right: true
                anchors.top: true
                anchors.bottom: true
                exclusiveZone: {
                    const bar = MatusOverlays.barContent
                    const drawers = MatusOverlays.drawersContent
                    const bz = (screenScope._isPrimary && bar && bar.geometry.isVertical && bar.geometry.edge === BarGeometry.Edge.End) ? bar.geometry.reservationZone : -1
                    const dz = (screenScope._isPrimary && drawers && drawers.dockPosition === "right") ? drawers.dockReservationZone : -1
                    return Math.max(screenScope._frameZone, Math.max(bz, dz))
                }

                mask: Region {
                    item: null
                }
            }
        }
    }
}

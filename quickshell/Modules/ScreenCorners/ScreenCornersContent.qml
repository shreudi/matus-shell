pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Components.Visual

Item {
    id: screenCorners

    Variants {
        model: Quickshell.screens

        Item {
            id: monitorScope

            required property ShellScreen modelData
            readonly property HyprlandMonitor _monitor: Hyprland.monitorFor(monitorScope.modelData)
            readonly property bool _fullscreen: MatusHyprlandState.isMonitorFullscreen(monitorScope._monitor)

            CornerPanelWindow {
                screen: monitorScope.modelData
                corner: RoundCorner.CornerEnum.TopLeft
                fullscreen: monitorScope._fullscreen
            }

            CornerPanelWindow {
                screen: monitorScope.modelData
                corner: RoundCorner.CornerEnum.TopRight
                fullscreen: monitorScope._fullscreen
            }

            CornerPanelWindow {
                screen: monitorScope.modelData
                corner: RoundCorner.CornerEnum.BottomLeft
                fullscreen: monitorScope._fullscreen
            }

            CornerPanelWindow {
                screen: monitorScope.modelData
                corner: RoundCorner.CornerEnum.BottomRight
                fullscreen: monitorScope._fullscreen
            }
        }
    }

    component CornerPanelWindow: PanelWindow {
        id: cornerPanelWindow

        required property int corner
        required property bool fullscreen
        readonly property bool _fullscreenDisabled: cornerPanelWindow.fullscreen && MatusState.disableShellOnFullscreen

        visible: !cornerPanelWindow._fullscreenDisabled && (MatusConfig.appearance.screenCorners.mode === "always" || (MatusConfig.appearance.screenCorners.mode === "smart" && !cornerPanelWindow.fullscreen))
        WlrLayershell.namespace: "matushell:screencorners"
        WlrLayershell.layer: cornerPanelWindow._fullscreenDisabled ? WlrLayer.Top : WlrLayer.Overlay
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: cornerWidget.implicitWidth
        implicitHeight: cornerWidget.implicitHeight

        mask: Region {
            item: null
        }

        anchors {
            top: cornerWidget._isTop
            bottom: cornerWidget._isBottom
            left: cornerWidget._isLeft
            right: cornerWidget._isRight
        }

        // Opaque black matches the physical display bezel
        RoundCorner {
            id: cornerWidget

            anchors.fill: parent
            corner: cornerPanelWindow.corner
            implicitSize: MatusConfig.appearance.screenCorners.radius
            color: Qt.rgba(0, 0, 0, 1)
        }
    }
}

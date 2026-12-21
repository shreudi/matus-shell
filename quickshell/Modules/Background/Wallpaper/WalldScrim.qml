pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Services

// Compositor-blur scrim for delegated (skwd-walld) wallpapers
Variants {
    id: root

    model: Quickshell.screens

    PanelWindow {
        id: scrimWindow

        required property var modelData

        readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
        readonly property bool scrimActive: MatusWindowFrost.compositorFrostActive(monitor)

        visible: scrimActive

        // Hyprland frost layerrule owns the map/unmap fade animation

        screen: modelData
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: MatusWindowFrost.frostNamespace
        mask: Region {}
        color: "transparent"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        // Vertical alpha ramp (ignore_alpha = 0.95 × bottom); carrier floor keeps blur alive at 0% dim
        Rectangle {
            id: scrimDim

            readonly property real _topAlpha: MatusWindowFrost.frostTopAlpha()
            readonly property real _bottomAlpha: MatusWindowFrost.frostBottomAlpha()

            anchors.fill: parent
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Theming.withAlpha(Theming.surface, scrimDim._topAlpha)
                }

                GradientStop {
                    position: 1
                    color: Theming.withAlpha(Theming.surface, scrimDim._bottomAlpha)
                }
            }
        }
    }
}

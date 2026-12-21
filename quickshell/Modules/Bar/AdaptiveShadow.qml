pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Core
import qs.Modules.Bar

PanelWindow {
    id: root

    property var bar: null
    // Bar edge as geometry Orientation/Edge; MatusConfig fallback covers the null-bar startup edge.
    readonly property int barOrientation: bar && bar.geometry ? bar.geometry.orientation : ((MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right") ? BarGeometry.Orientation.Vertical : BarGeometry.Orientation.Horizontal)
    readonly property int barEdge: bar && bar.geometry ? bar.geometry.edge : ((MatusConfig.bar.position === "bottom" || MatusConfig.bar.position === "right") ? BarGeometry.Edge.End : BarGeometry.Edge.Start)
    readonly property real shadowFactor: Math.max(0, Math.min(100, MatusConfig.bar.shadowStrength ?? 85)) / 100.0
    readonly property int pad: bar ? (root.barOrientation === BarGeometry.Orientation.Vertical ? (root.barEdge === BarGeometry.Edge.Start ? bar.geometry.padStart : bar.geometry.padEnd) : (root.barEdge === BarGeometry.Edge.End ? bar.geometry.padEnd : bar.geometry.padStart)) : 0
    readonly property bool fullscreenDisabled: MatusState.disableShellOnFullscreen && (bar ? bar.state.fullscreen : false)
    readonly property bool strongAtStart: root.barEdge === BarGeometry.Edge.Start
    readonly property var hideDelta: bar ? bar.geometry.offsetDelta(0, bar.state.acrossOffset) : Qt.rect(0, 0, 0, 0)

    visible: true
    screen: bar && bar.screen ? bar.screen : null
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    // Above wallpaper, below Overlay-layer shell.
    WlrLayershell.namespace: "matushell:adaptiveshadow"
    WlrLayershell.layer: WlrLayer.Top
    anchors.top: root.barOrientation === BarGeometry.Orientation.Vertical || !(root.barOrientation === BarGeometry.Orientation.Horizontal && root.barEdge === BarGeometry.Edge.End)
    anchors.bottom: root.barOrientation === BarGeometry.Orientation.Vertical || (root.barOrientation === BarGeometry.Orientation.Horizontal && root.barEdge === BarGeometry.Edge.End)
    anchors.left: root.barOrientation !== BarGeometry.Orientation.Vertical || root.barEdge === BarGeometry.Edge.Start
    anchors.right: root.barOrientation !== BarGeometry.Orientation.Vertical || root.barEdge === BarGeometry.Edge.End
    implicitWidth: root.barOrientation === BarGeometry.Orientation.Vertical ? Math.round(Math.max(Theming.barHeight, Theming.islandHeight) + root.pad + 48 * Theming.paddingMultiplier) : 0
    implicitHeight: root.barOrientation === BarGeometry.Orientation.Vertical ? 0 : Math.round(Math.max(Theming.barHeight, Theming.islandHeight) + root.pad + 48 * Theming.paddingMultiplier)

    // Empty input region: clicks pass through.
    mask: Region {
        item: null
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        opacity: (root.bar && MatusOverlays.shellReady && !root.fullscreenDisabled) ? root.bar.state.revealProgress : 0
        visible: opacity > 0.001

        transform: Translate {
            x: root.hideDelta.x
            y: root.hideDelta.y
        }

        gradient: Gradient {
            orientation: root.barOrientation === BarGeometry.Orientation.Vertical ? Gradient.Horizontal : Gradient.Vertical

            GradientStop {
                position: 0.0
                color: !root.strongAtStart ? "transparent" : Theming.withAlpha(Theming.surfaceContainerLowest, 1.0 * root.shadowFactor)
            }
            GradientStop {
                position: 0.25
                color: !root.strongAtStart ? Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaFade * root.shadowFactor) : Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaNear * root.shadowFactor)
            }
            GradientStop {
                position: 0.50
                color: !root.strongAtStart ? Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaSoft * root.shadowFactor) : Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaMid * root.shadowFactor)
            }
            GradientStop {
                position: 0.72
                color: !root.strongAtStart ? Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaMid * root.shadowFactor) : Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaSoft * root.shadowFactor)
            }
            GradientStop {
                position: 0.88
                color: !root.strongAtStart ? Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaNear * root.shadowFactor) : Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaFade * root.shadowFactor)
            }
            GradientStop {
                position: 1.0
                color: !root.strongAtStart ? Theming.withAlpha(Theming.surfaceContainerLowest, 1.0 * root.shadowFactor) : "transparent"
            }
        }
    }
}

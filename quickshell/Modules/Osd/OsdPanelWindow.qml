import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Core
import qs.Modules.Bar

// Shared PanelWindow shell for standalone OSD overlays.
PanelWindow {
    id: root

    property var barRef: null

    readonly property int _barOrientation: root.barRef && root.barRef.geometry ? root.barRef.geometry.orientation : ((MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right") ? BarGeometry.Orientation.Vertical : BarGeometry.Orientation.Horizontal)
    readonly property int _barEdge: root.barRef && root.barRef.geometry ? root.barRef.geometry.edge : ((MatusConfig.bar.position === "bottom" || MatusConfig.bar.position === "right") ? BarGeometry.Edge.End : BarGeometry.Edge.Start)
    readonly property bool _verticalOnlyFrame: root._barOrientation === BarGeometry.Orientation.Vertical && !(root.barRef && root.barRef.geometry && root.barRef.geometry.isDynamicIslandActive && !root.barRef.state.dynamicIslandEffectiveAutoHide)
    readonly property real _frameClearance: root.barRef ? root.barRef.geometry.frameInset : (MatusConfig.bar.mode === "connected" ? MatusConfig.bar.connectedFrameThickness : 0)
    // Vertical uses island far edge alone; horizontal pushes endPos out when the pill hangs lower
    readonly property real _effectiveClearanceBottomY: root._verticalOnlyFrame ? root._frameClearance : (root.barRef ? (root.barRef.geometry.isVertical ? root.barRef.geometry.dynamicIslandFarEdge : (root.barRef.geometry.isDynamicIslandPill ? Math.max(root.barRef.geometry.endPos, root.barRef.geometry.dynamicIslandFarEdge) : root.barRef.geometry.endPos)) : (Theming.barHeight + Theming.barPadding))

    signal closeFinished

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.namespace: "matushell:osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors.top: !(root._barOrientation === BarGeometry.Orientation.Horizontal && root._barEdge === BarGeometry.Edge.End)
    anchors.bottom: root._barOrientation === BarGeometry.Orientation.Horizontal && root._barEdge === BarGeometry.Edge.End
    margins.top: (!(root._barOrientation === BarGeometry.Orientation.Horizontal && root._barEdge === BarGeometry.Edge.End)) ? (root._effectiveClearanceBottomY + Theming.spacingMd) : 0
    margins.bottom: (root._barOrientation === BarGeometry.Orientation.Horizontal && root._barEdge === BarGeometry.Edge.End) ? ((root.barRef && root.barRef.screen ? (root.barRef.screen.height - (root.barRef.geometry.isDynamicIslandPill ? Math.min(root.barRef.geometry.startPos, root.barRef.geometry.windowHeight - root.barRef.geometry.dynamicIslandFarEdge) : root.barRef.geometry.startPos)) : (Theming.barHeight + Theming.barPadding)) + Theming.spacingMd) : 0

    onVisibleChanged: if (!visible)
        closeFinished()

    Binding {
        target: root
        property: "screen"
        value: root.barRef ? root.barRef.screen : null
    }
}

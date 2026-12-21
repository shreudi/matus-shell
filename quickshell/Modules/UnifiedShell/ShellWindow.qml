pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Services
import qs.Modules.Bar
import qs.Modules.Drawers

PanelWindow {
    id: shellWindow

    required property var shellScreen
    required property var barScreen

    readonly property bool _isPrimary: shellScreen === barScreen
    readonly property HyprlandMonitor _monitor: Hyprland.monitorFor(shellScreen)
    readonly property bool _fullscreen: MatusHyprlandState.isMonitorFullscreen(_monitor)
    readonly property bool _editSandboxActive: _isPrimary && MatusEditMode.presented && (MatusEditMode.monitor === "" || MatusEditMode.monitor === shellScreen.name)
    // Switch to Top and hide on fullscreen so Hyprland direct scanout can engage.
    readonly property bool _fullscreenDisabled: MatusState.disableShellOnFullscreen && _fullscreen && !_editSandboxActive
    readonly property var _editTransform: _editSandboxActive ? MatusEditMode.currentTransform : ({
            scale: 1.0,
            x: 0.0,
            y: 0.0
        })
    readonly property real _editOuterClipRadius: _editSandboxActive ? MatusEditMode.cardCornerRadiusForScale(_editTransform.scale) : 0

    property real _revealOpacity: (MatusOverlays.shellReady && !_fullscreenDisabled) ? 1.0 : 0.0

    visible: true
    WlrLayershell.namespace: "matushell:shell"
    WlrLayershell.layer: (shellWindow._editSandboxActive && MatusEditMode.suppressedForPicker) ? WlrLayer.Bottom : (_fullscreenDisabled ? WlrLayer.Top : WlrLayer.Overlay)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    // OnDemand (never Exclusive): Exclusive tears down the grab on commit in Hyprland.
    WlrLayershell.keyboardFocus: {
        if (shellWindow._editSandboxActive)
            return WlrKeyboardFocus.None

        if (drawersContentLoader.item && drawersContentLoader.item.needsKeyboardFocus)
            return WlrKeyboardFocus.OnDemand

        if (barContentLoader.item && barContentLoader.item.needsKeyboardFocus)
            return WlrKeyboardFocus.OnDemand

        // Popouts need OnDemand for Esc-to-close on empty workspaces.
        if (MatusOverlays.activePopups > 0)
            return WlrKeyboardFocus.OnDemand

        return WlrKeyboardFocus.None
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: (_fullscreenDisabled || shellWindow._editSandboxActive) ? emptyMask : (MatusOverlays.activePopups > 0 ? null : shellMask)

    Behavior on _revealOpacity {
        NumberAnimation {
            duration: MatusMotion.durationMedium1
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveEmphasizedDecel
        }
    }

    Region {
        id: emptyMask

        item: null
    }

    ShellMask {
        id: shellMask

        barContent: barContentLoader.item
        drawersContent: drawersContentLoader.item
    }

    // Hover sink
    MouseArea {
        anchors.fill: parent
        z: 0
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }

    // Edit-mode rounded mask (disabled on normal desktop for zero FBO cost)
    Rectangle {
        id: stageClipMask

        width: shellStage.width
        height: shellStage.height
        radius: shellWindow._editOuterClipRadius
        color: "white"
        visible: false
        layer.enabled: shellStage._roundedClipActive
        layer.smooth: true
    }

    // Edit-mode sandbox stage
    Item {
        id: shellStage

        readonly property bool _roundedClipActive: shellWindow._editSandboxActive && shellWindow._editOuterClipRadius > 0.5

        z: 1
        x: shellWindow._editTransform.x
        y: shellWindow._editTransform.y
        width: parent.width
        height: parent.height
        scale: shellWindow._editTransform.scale
        transformOrigin: Item.TopLeft
        clip: shellWindow._editSandboxActive
        layer.enabled: shellStage._roundedClipActive
        layer.smooth: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: stageClipMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        // Shell backgrounds
        ShellBackgrounds {
            id: shellBackgrounds

            anchors.fill: parent
            z: 1
            opacity: shellWindow._revealOpacity
            targetScreen: shellWindow.shellScreen
            bar: barContentLoader.item
            drawers: drawersContentLoader.item
            outerClipRadius: shellWindow._editOuterClipRadius
        }

        // Bar content
        Loader {
            id: barContentLoader

            active: shellWindow._isPrimary && MatusConfig.configLoaded
            anchors.fill: parent
            z: 2
            opacity: shellWindow._revealOpacity
            onLoaded: item.shellPanel = shellWindow

            sourceComponent: BarContent {
                anchors.fill: parent
                screen: shellWindow.shellScreen
                deforms: shellBackgrounds.deforms
            }
        }

        // Bar widgets, popouts, and modals
        Loader {
            id: overlaysLoader

            active: shellWindow._isPrimary && MatusConfig.configLoaded
            anchors.fill: parent
            z: 3
            opacity: shellWindow._revealOpacity

            sourceComponent: ShellOverlays {
                bar: barContentLoader.item
            }
        }

        // Drawers content (dock + launcher)
        Loader {
            id: drawersContentLoader

            active: shellWindow._isPrimary && MatusConfig.configLoaded
            anchors.fill: parent
            z: 4
            opacity: shellWindow._revealOpacity
            onLoaded: item.shellPanel = shellWindow

            sourceComponent: DrawersContent {
                anchors.fill: parent
                screen: shellWindow.shellScreen
                deforms: shellBackgrounds.deforms
            }
        }
    }

    // Global shortcuts
    Loader {
        id: shortcutsLoader

        active: shellWindow._isPrimary

        sourceComponent: ShellShortcuts {}
    }

    // Idle inhibitor
    IdleInhibitor {
        window: shellWindow
        enabled: shellWindow._isPrimary && MatusIdleService.idleInhibited
    }
}

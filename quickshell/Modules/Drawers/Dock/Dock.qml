pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Overlays
import qs.Components.Shapes

Item {
    id: root

    property var panelScreen: null
    property bool hovered: false
    property bool previewCardHovered: false
    property var previewApp: null
    property real previewAnchorX: 0

    readonly property bool isActive: {
        if (MatusEditMode.active)
            return MatusEditMode.showDock && MatusConfig.dock.enabled && MatusTaskbarService.apps.length > 0
        return MatusConfig.dock.enabled && MatusTaskbarService.apps.length > 0 && !_fullscreenActive && ((MatusConfig.dock.pinned && !visHideDock) || root.hovered || (!_hasWindows && !visHideDock))
    }
    readonly property int desiredWidth: Math.max(Theming.dockMinWidth, dockRow.implicitWidth + Theming.spacingLg * 2)
    readonly property int desiredHeight: Theming.dockHeight
    readonly property int exclusiveZoneHeight: (MatusConfig.dock.enabled && MatusConfig.dock.pinned && !visHideDock && !_fullscreenActive) ? Theming.dockHeight : 0
    readonly property bool visHideDock: MatusConfig.visualiser.enabled && MatusConfig.visualiser.autoHideDock && MatusCavaService.active && MatusConfig.visualiser.position === (root._dockAtTop ? "top" : "bottom")

    readonly property bool _dockAtTop: MatusConfig.bar.position === "bottom"
    readonly property var _currentMonitor: Hyprland.monitorFor(root.panelScreen)
    readonly property string _visibleSpecialWorkspaceName: {
        if (!_currentMonitor || !_currentMonitor.lastIpcObject)
            return ""
        const sp = _currentMonitor.lastIpcObject.specialWorkspace
        return (sp && sp.name) ? sp.name : ""
    }
    readonly property var _specialWorkspace: {
        if (_visibleSpecialWorkspaceName === "")
            return null
        const wsValues = Hyprland.workspaces.values
        for (let i = 0; i < wsValues.length; i++) {
            if (wsValues[i].name === _visibleSpecialWorkspaceName)
                return wsValues[i]
        }
        return null
    }
    readonly property bool _hasWindows: {
        if (_specialWorkspace)
            return _specialWorkspace.toplevels.values.length > 0
        return (_currentMonitor && _currentMonitor.activeWorkspace) ? (_currentMonitor.activeWorkspace.toplevels.values.length > 0) : false
    }
    readonly property bool _fullscreenActive: MatusHyprlandState.isMonitorFullscreen(_currentMonitor)
    property string _pendingUnpinAppId: ""
    property var _previewCandidate: null

    signal launcherRequested

    function _reportPreviewHover(entry, hovered) {
        if (!MatusConfig.dock.previewEnabled)
            return
        if (!hovered) {
            if (_previewCandidate === entry)
                _previewCandidate = null
            return
        }

        _previewCandidate = entry
        previewAnchorX = entry.mapToItem(root, entry.width / 2, 0).x

        // Card already open: swap immediately; window-less icons close it.
        if (previewApp !== null) {
            previewApp = entry.appIsRunning ? entry.appToplevel : null
        } else if (entry.appIsRunning) {
            previewDelayTimer.restart()
        }
    }

    onHoveredChanged: {
        if (!hovered)
            _previewCandidate = null
    }

    RowLayout {
        id: dockRow

        anchors.centerIn: parent
        spacing: Theming.dockIconSpacing

        MatusIconButton {
            id: pinButton

            visible: MatusConfig.dock.showPinButton
            iconName: "keep"
            iconColor: {
                if (!Theming.dockMaterial)
                    return Theming.surfaceOn
                if (MatusConfig.dock.pinned)
                    return Theming.primaryOn
                return pinButton.hovered ? Theming.primaryOn : Theming.primaryContainerOn
            }
            bgColor: Theming.dockMaterial ? (MatusConfig.dock.pinned ? Theming.primary : Theming.primaryContainer) : null
            hoverColor: Theming.dockMaterial ? Theming.primary : null
            iconSize: Theming.dockMaterial ? Theming.iconSizeLg : Theming.iconSizeMd
            restShape: Theming.dockMaterial ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Circle
            morphShape: Theming.dockMaterial ? MaterialShape.Shape.VerySunny : MaterialShape.Shape.Pill
            engage: MatusIconButton.Engage.Leap
            buttonSize: Theming.dockMaterial ? Theming.dockContainerSize : Theming.iconCircleSize
            active: MatusConfig.dock.pinned
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: (root._dockAtTop ? -1 : 1) * Theming.dockConnectedYOffset

            onClicked: {
                MatusConfig.dock.pinned = !MatusConfig.dock.pinned
                MatusLogger.log("Dock", (MatusConfig.dock.pinned ? "Pinned" : "Unpinned") + " dock")
            }
        }

        // Divider
        Rectangle {
            visible: pinButton.visible
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: (root._dockAtTop ? -1 : 1) * Theming.dockConnectedYOffset
            implicitWidth: 2
            implicitHeight: Theming.dockIconSize * 0.6
            color: Theming.withAlpha(Theming.surfaceOn, 0.15)
        }

        Repeater {
            model: MatusTaskbarService.apps

            delegate: DockContent {
                id: appEntry

                required property var modelData

                Layout.alignment: Qt.AlignVCenter
                appToplevel: modelData

                Component.onDestruction: {
                    if (root._previewCandidate === appEntry)
                        root._previewCandidate = null
                    if (root.previewApp === appEntry.appToplevel)
                        root.previewApp = null
                }

                onUnpinRequested: function (appId) {
                    root._pendingUnpinAppId = appId
                    unpinPopup.show("Unpin App", "", "Are you sure you want to remove this app from the dock?", "Unpin")
                }

                onPreviewHoverChanged: function (hovered) {
                    root._reportPreviewHover(appEntry, hovered)
                }
            }
        }

        // Divider
        Rectangle {
            visible: launcherButton.visible
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: (root._dockAtTop ? -1 : 1) * Theming.dockConnectedYOffset
            implicitWidth: 2
            implicitHeight: Theming.dockIconSize * 0.6
            color: Theming.withAlpha(Theming.surfaceOn, 0.15)
        }

        MatusIconButton {
            id: launcherButton

            visible: MatusConfig.dock.showLauncherButton
            iconName: "apps"
            iconColor: Theming.dockMaterial ? (launcherButton.hovered ? Theming.primaryOn : Theming.primaryContainerOn) : Theming.surfaceOn
            bgColor: Theming.dockMaterial ? Theming.primaryContainer : null
            hoverColor: Theming.dockMaterial ? Theming.primary : null
            iconSize: Theming.dockMaterial ? Theming.iconSizeLg : Theming.iconSizeMd
            restShape: Theming.dockMaterial ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Square
            morphShape: Theming.dockMaterial ? MaterialShape.Shape.Cookie4Sided : MaterialShape.Shape.Slanted
            engage: Theming.dockMaterial ? MatusIconButton.Engage.Morph : MatusIconButton.Engage.Leap
            buttonSize: Theming.dockMaterial ? Theming.dockContainerSize : Theming.iconCircleSize
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: (root._dockAtTop ? -1 : 1) * Theming.dockConnectedYOffset

            onClicked: root.launcherRequested()
        }
    }

    Connections {
        function onPreviewEnabledChanged() {
            if (!MatusConfig.dock.previewEnabled) {
                root._previewCandidate = null
                root.previewApp = null
            }
        }

        target: MatusConfig.dock
    }

    Timer {
        id: previewDelayTimer

        interval: 600
        running: root._previewCandidate !== null && root._previewCandidate.appIsRunning && root.previewApp === null
        onTriggered: root.previewApp = root._previewCandidate.appToplevel
    }

    Timer {
        id: previewHideTimer

        interval: 150
        running: root.previewApp !== null && root._previewCandidate === null && !root.previewCardHovered
        onTriggered: root.previewApp = null
    }

    // Unpin confirmation popup
    MatusConfirmPopup {
        id: unpinPopup

        bar: ({
                "screen": root.panelScreen
            })
        confirmColor: Theming.error
        confirmTextColor: Theming.errorOn
        onConfirmed: {
            if (root._pendingUnpinAppId !== "")
                MatusTaskbarService.togglePin(root._pendingUnpinAppId)
        }
    }
}

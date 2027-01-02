pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Modules.Bar
import qs.Modules.Drawers.Dock as Dock

Item {
    id: root

    property int orientation: BarGeometry.Orientation.Horizontal

    readonly property bool _isVertical: root.orientation === BarGeometry.Orientation.Vertical
    readonly property bool _materialStyle: MatusConfig.bar.widgets.taskbar.style === "material"
    readonly property bool _monoIcons: MatusConfig.bar.widgets.taskbar.iconStyle === Dock.DockContent.IconStyle.Mono
    readonly property int _pad: Math.round(4 * Theming.paddingMultiplier)
    readonly property int _itemSpacing: Math.round(Theming.spacingXs)
    readonly property int _containerSize: Theming.barPillHeight - Math.round(4 * Theming.paddingMultiplier)
    readonly property real _iconSize: Math.round(Theming.barPillHeight * 0.58)
    readonly property bool _edgeAtStart: MatusConfig.bar.position === "top" || MatusConfig.bar.position === "left"
    readonly property bool _previewCardHovered: MatusOverlays.taskbarPreviewPopup ? MatusOverlays.taskbarPreviewPopup.cardHovered : false

    property var _previewCandidate: null
    property var _previewApp: null

    function _reportPreviewHover(entry, hovered) {
        if (!MatusConfig.bar.widgets.taskbar.previewEnabled)
            return
        if (!hovered) {
            if (root._previewCandidate === entry)
                root._previewCandidate = null
            return
        }

        root._previewCandidate = entry
        if (root._previewApp !== null) {
            if (entry.appIsRunning) {
                root._previewApp = entry.appToplevel
                MatusOverlays.requestOverlay("taskbarPreview", "showApp", [entry, entry.appToplevel])
            } else {
                root._previewApp = null
                if (MatusOverlays.taskbarPreviewPopup)
                    MatusOverlays.taskbarPreviewPopup.hidePreview()
            }
        } else if (entry.appIsRunning) {
            previewDelayTimer.restart()
        }
    }

    visible: MatusTaskbarService.apps.length > 0
    clip: widthAnim.running || heightAnim.running
    implicitWidth: visible ? (_isVertical ? Theming.barPillHeight : itemsGrid.implicitWidth + _pad * 2) : 0
    implicitHeight: visible ? (_isVertical ? itemsGrid.implicitHeight + _pad * 2 : Theming.barPillHeight) : 0
    width: implicitWidth
    height: implicitHeight
    Component.onDestruction: {
        if (root._previewApp !== null)
            if (MatusOverlays.taskbarPreviewPopup)
                MatusOverlays.taskbarPreviewPopup.hidePreview()
    }

    Behavior on implicitWidth {
        MatusAnim {
            id: widthAnim

            type: MatusAnim.Standard
        }
    }

    Behavior on implicitHeight {
        MatusAnim {
            id: heightAnim

            type: MatusAnim.Standard
        }
    }

    Connections {
        function onPreviewEnabledChanged() {
            if (!MatusConfig.bar.widgets.taskbar.previewEnabled) {
                root._previewCandidate = null
                root._previewApp = null
                if (MatusOverlays.taskbarPreviewPopup)
                    MatusOverlays.taskbarPreviewPopup.hidePreview()
            }
        }

        target: MatusConfig.bar.widgets.taskbar
    }

    // Open preview after a 600ms dwell on a running app icon
    Timer {
        id: previewDelayTimer

        interval: 600
        running: root._previewCandidate !== null && root._previewCandidate.appIsRunning && root._previewApp === null
        onTriggered: {
            if (root._previewCandidate && root._previewCandidate.appIsRunning) {
                root._previewApp = root._previewCandidate.appToplevel
                MatusOverlays.requestOverlay("taskbarPreview", "showApp", [root._previewCandidate, root._previewCandidate.appToplevel])
            }
        }
    }

    // Close preview 150ms after leaving both the icon and the preview card
    Timer {
        id: previewHideTimer

        interval: 150
        running: root._previewApp !== null && root._previewCandidate === null && !root._previewCardHovered
        onTriggered: {
            root._previewApp = null
            if (MatusOverlays.taskbarPreviewPopup)
                MatusOverlays.taskbarPreviewPopup.hidePreview()
        }
    }

    // Taskbar app strip
    GridLayout {
        id: itemsGrid

        anchors.centerIn: parent
        columns: root._isVertical ? 1 : -1
        rows: root._isVertical ? -1 : 1
        columnSpacing: root._itemSpacing
        rowSpacing: root._itemSpacing

        Repeater {
            model: MatusTaskbarService.apps

            delegate: Dock.DockContent {
                id: appEntry

                required property var modelData

                Layout.alignment: Qt.AlignCenter
                appToplevel: modelData
                orientation: root.orientation
                edgeAtStart: root._edgeAtStart
                edgeOffset: 0
                iconSize: root._iconSize
                materialStyle: root._materialStyle
                containerSize: root._containerSize
                iconStyle: MatusConfig.bar.widgets.taskbar.iconStyle
                iconTint: MatusConfig.bar.widgets.taskbar.iconTint
                iconSaturation: root._monoIcons ? MatusConfig.bar.widgets.taskbar.monoSaturation : MatusConfig.bar.widgets.taskbar.iconSaturation
                iconContrast: root._monoIcons ? MatusConfig.bar.widgets.taskbar.monoContrast : MatusConfig.bar.widgets.taskbar.iconContrast
                iconBrightness: root._monoIcons ? MatusConfig.bar.widgets.taskbar.monoBrightness : MatusConfig.bar.widgets.taskbar.iconBrightness
                dotSize: Math.max(2, Math.round(3 * Theming.paddingMultiplier))
                activeDotOpacity: 0.75
                inactiveDotOpacity: 0.25
                separatorThickness: Math.round(6 * Theming.paddingMultiplier)

                Component.onDestruction: {
                    if (root._previewCandidate === appEntry)
                        root._previewCandidate = null
                    if (root._previewApp === appEntry.appToplevel) {
                        root._previewApp = null
                        if (MatusOverlays.taskbarPreviewPopup)
                            MatusOverlays.taskbarPreviewPopup.hidePreview()
                    }
                }

                onUnpinRequested: function (appId) {
                    MatusOverlays.confirmUnpinTaskbarApp(appId)
                }

                onPreviewHoverChanged: function (hovered) {
                    root._reportPreviewHover(appEntry, hovered)
                }
            }
        }
    }
}

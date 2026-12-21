pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Modules.Bar
import qs.Modules.Bar.Popout

BarPopout {
    id: root

    property var trayItemData: null
    readonly property real maxHeight: {
        const available = !bar || !bar.screen ? 360 : (bar.geometry && bar.geometry.isVertical ? Math.max(160, bar.screen.height - 2 * MatusConfig.bar.floatEdgeMargin - 80) : Math.max(160, (bar.geometry && bar.geometry.orientation === BarGeometry.Orientation.Horizontal && bar.geometry.edge === BarGeometry.Edge.End) ? (bar.geometry.startPos - 80) : (bar.screen.height - (bar.geometry.endPos + 80))))
        return Math.min(380 * Theming.paddingMultiplier, available)
    }
    property bool _pendingOpen: false
    property real _switchProgress: 1

    function toggle(widget, data) {
        if (isOpen && anchorWidget === widget) {
            close()
            return
        }
        if (isOpen) {
            anchorWidget = widget
            trayItemData = data
            reanchor()
            switchAnim.restart()
            return
        }
        anchorWidget = widget
        trayItemData = data
        if (menuContent.hasMenuItems) {
            open()
        } else {
            _pendingOpen = true
            pendingOpenFallback.restart()
        }
    }

    // Constant width and rounded height prevent NaN calculations and Wayland window resize lag
    popupWidth: 260
    popupHeight: Math.round(maxHeight)
    contentHeight: Math.min(menuContent.implicitHeight, Math.round(maxHeight))

    onCloseRequested: close()

    onCloseFinished: {
        _pendingOpen = false
        pendingOpenFallback.stop()
        anchorWidget = null
        trayItemData = null
    }

    Component.onCompleted: {
        MatusOverlays.systemTrayPopup = root
    }

    Component.onDestruction: {
        if (MatusOverlays.systemTrayPopup === root)
            MatusOverlays.systemTrayPopup = null
    }

    Timer {
        id: pendingOpenFallback

        interval: 120
        onTriggered: {
            if (root._pendingOpen) {
                root._pendingOpen = false
                root.open()
            }
        }
    }

    MatusAnim {
        id: switchAnim

        type: MatusAnim.Type.FastEffects
        target: root
        property: "_switchProgress"
        from: 0
        to: 1
    }

    SystemTrayItemMenu {
        id: menuContent

        anchors.fill: parent
        animateHeight: root.isOpen && root.contentSpatialProgress >= 1
        menuHandle: root.trayItemData ? root.trayItemData.menu : null
        trayTitle: root.trayItemData ? root.trayItemData.title : ""
        trayIcon: root.trayItemData ? root.trayItemData.icon : ""
        opacity: 0.45 + 0.55 * root._switchProgress

        transform: Translate {
            y: 6 * Theming.paddingMultiplier * (1 - root._switchProgress)
        }

        onHasMenuItemsChanged: {
            if (hasMenuItems && root._pendingOpen) {
                root._pendingOpen = false
                pendingOpenFallback.stop()
                Qt.callLater(() => root.open())
            }
        }

        onTriggered: root.closeRequested()
    }
}

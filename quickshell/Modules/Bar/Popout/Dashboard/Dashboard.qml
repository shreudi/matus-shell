import QtQuick
import qs.Core
import qs.Modules.Bar
import qs.Modules.Bar.Popout

Item {
    id: root

    property var bar: null
    property alias isOpen: overlay.isOpen
    property var _pendingActionCallback: null

    signal closeFinished

    function open() {
        MatusLogger.log("Dash", "Opening dashboard")
        overlay.open()
    }

    function close() {
        MatusLogger.log("Dash", "Closing dashboard")
        overlay.close()
    }

    function dispatchAfterClose(actionFn) {
        if (!actionFn)
            return
        if (overlay.isOpen) {
            root._pendingActionCallback = actionFn
            root.close()
        } else {
            actionFn()
        }
    }

    function toggle() {
        toggleWithView("home", null)
    }

    function toggleWithView(viewIndexOrName, anchorWidget) {
        const idx = content.viewIndex(viewIndexOrName || "home")

        if (overlay.isOpen) {
            if (content.activeIndex === idx) {
                overlay.close()
            } else {
                content.selectView(idx)
            }
        } else {
            content.selectView(idx)
            overlay.open()
        }
    }

    anchors.fill: parent

    // Popout overlay host
    BarPopout {
        id: overlay

        readonly property string dashboardView: content.activeViewName

        positionMode: (root.bar && root.bar.geometry && root.bar.geometry.isVertical) ? BarPopout.PositionMode.EdgeAnchoredTop : BarPopout.PositionMode.Centered
        // Vertical Dashboard is top-anchored, not bar-anchored: own Float/Connected
        connectedMode: (root.bar && root.bar.geometry && root.bar.geometry.isVertical) ? (MatusConfig.bar.dashboard.mode === "connected") : (MatusConfig.appearance.popoutMode === "connected")
        floatScaleSync: true
        fixedMiddlePan: true
        bar: root.bar
        popupWidth: content.implicitWidth + Theming.panelPadding * 2
        popupHeight: Math.min(content.implicitHeight + Theming.panelPadding * 2, content.effectiveMaxHeight)
        contentHeight: popupHeight
        onCloseRequested: root.close()
        onCloseFinished: {
            content.closeSession()
            const callback = root._pendingActionCallback
            root._pendingActionCallback = null
            if (callback)
                Qt.callLater(callback)
            root.closeFinished()
        }

        // Active view + rail on the right (island host forces showNav:false)
        DashboardContent {
            id: content

            isOpen: overlay.isOpen
            bar: root.bar
            showNav: MatusConfig.bar.dashboard.showNav
            anchors.fill: parent
            onFocusRequested: {
                if (overlay.isOpen)
                    root.close()
            }
            onDispatchAfterCloseRequested: fn => root.dispatchAfterClose(fn)
            anchors.margins: Theming.panelPadding
        }
    }
}

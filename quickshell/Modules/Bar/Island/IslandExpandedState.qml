pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Modules.Polkit
import qs.Modules.Bar.Island.Widgets
import qs.Modules.Bar.Popout.Dashboard

Item {
    id: root

    enum Mode {
        None,
        Dashboard,
        PowerMenu,
        Polkit,
        NotificationPopup
    }

    property var bar: null
    property int mode: IslandExpandedState.Mode.None
    readonly property real activeViewProgress: Math.max(dashboardLoader.opacity, powerContent.opacity, authContent.opacity, notifPopupContent.opacity)
    readonly property string dashboardView: dashboardLoader.item ? dashboardLoader.item.activeViewName : ""
    property var pendingDashboardView: null

    signal focusRequested
    signal closeRequested
    signal dispatchAfterCloseRequested(var actionFn)

    function resolveDashboardViewIndex(viewIndexOrName) {
        if (dashboardLoader.item)
            return dashboardLoader.item.viewIndex(viewIndexOrName || "home")
        const viewMap = {
            "home": 0,
            "weather": 1,
            "music": 2,
            "clock": 3,
            "notes": 4,
            "notifications": 5,
            "battery": 6,
            "controlcenter": 7
        }
        return typeof viewIndexOrName === "number" ? viewIndexOrName : (viewMap[viewIndexOrName] ?? 0)
    }

    function selectDashboardView(viewIndexOrName) {
        if (dashboardLoader.item) {
            dashboardLoader.item.selectView(dashboardLoader.item.viewIndex(viewIndexOrName || "home"))
        } else {
            pendingDashboardView = viewIndexOrName
            warmDashboard()
        }
    }

    function getDashboardViewIndex(viewIndexOrName) {
        return resolveDashboardViewIndex(viewIndexOrName)
    }

    function getDashboardActiveIndex() {
        return dashboardLoader.item ? dashboardLoader.item.activeIndex : 0
    }

    function closeSession() {
        if (dashboardLoader.item)
            dashboardLoader.item.closeSession()
    }

    function forceFocus() {
        if (mode === IslandExpandedState.Mode.Polkit)
            authContent.forceFocusInput()
        else if (mode === IslandExpandedState.Mode.PowerMenu)
            powerContent.forceActiveFocus()
        else if (mode === IslandExpandedState.Mode.Dashboard && dashboardLoader.item)
            dashboardLoader.item.forceActiveFocus()
    }

    // Sync-loads the dashboard before the island morph measures implicit sizes
    function warmDashboard() {
        MatusOverlays.touchOverlay("islandDashboard")
        if (!dashboardLoader.active)
            dashboardLoader.active = true
    }

    Component.onCompleted: MatusOverlays.registerOverlay("islandDashboard", dashboardLoader, true)
    Component.onDestruction: MatusOverlays.unregisterOverlay("islandDashboard")

    onModeChanged: {
        if (mode === IslandExpandedState.Mode.Dashboard)
            warmDashboard()
    }

    clip: true
    implicitWidth: {
        if (mode === IslandExpandedState.Mode.Polkit)
            return authContent.implicitWidth
        if (mode === IslandExpandedState.Mode.PowerMenu)
            return powerContent.implicitWidth
        if (mode === IslandExpandedState.Mode.NotificationPopup)
            return notifPopupContent.implicitWidth
        return dashboardLoader.item ? dashboardLoader.item.implicitWidth : 0
    }
    implicitHeight: {
        if (mode === IslandExpandedState.Mode.Polkit)
            return authContent.implicitHeight
        if (mode === IslandExpandedState.Mode.PowerMenu)
            return powerContent.implicitHeight
        if (mode === IslandExpandedState.Mode.NotificationPopup)
            return notifPopupContent.implicitHeight
        return dashboardLoader.item ? dashboardLoader.item.implicitHeight : 0
    }

    // Full-surface hover sink
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        z: -1
    }

    // Dashboard expanded state: quick tools, glances, and sub-views.
    // Lazy + warm with flush
    Loader {
        id: dashboardLoader

        anchors.fill: parent
        active: false

        onLoaded: {
            if (root.pendingDashboardView !== null) {
                root.selectDashboardView(root.pendingDashboardView)
                root.pendingDashboardView = null
            }
        }

        sourceComponent: DashboardContent {
            anchors.fill: parent
            anchors.margins: Theming.panelPadding
            isOpen: root.mode === IslandExpandedState.Mode.Dashboard
            island: true
            bar: root.bar
            showNav: false

            onFocusRequested: root.focusRequested()
            onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
        }

        opacity: root.mode === IslandExpandedState.Mode.Dashboard ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Power menu expanded state: session management grid
    IslandPowerMenu {
        id: powerContent

        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        active: root.mode === IslandExpandedState.Mode.PowerMenu
        opacity: active ? 1 : 0
        visible: opacity > 0.01

        onCloseRequested: root.closeRequested()

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Polkit expanded state: inline privileged action authentication
    PolkitAuthCard {
        id: authContent

        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        isOpen: root.mode === IslandExpandedState.Mode.Polkit
        opacity: isOpen ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Notification popup expanded state: inline toast card
    IslandNotificationPopup {
        id: notifPopupContent

        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        active: root.mode === IslandExpandedState.Mode.NotificationPopup
        opacity: active ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }
    }
}

pragma ComponentBehavior: Bound

import "WorkspacesWheel.js" as WheelHelper
import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Modules.Bar
import qs.Modules.Bar.Widgets as BarWidgets

Item {
    id: root

    property int orientation: 0
    property bool animationsEnabled: (MatusOverlays.barContent?.state?.revealProgress ?? 1) > 0.99

    readonly property real s: Theming.paddingMultiplier
    readonly property real fs: Theming.fontMultiplier

    property var wsMap: ({})
    property int maxWorkspaceNumber: 0
    // Material/index cap at 6; gnome/ticks cap at 9
    readonly property int wsShownCount: Math.min(6, Math.max(MatusConfig.bar.widgets.workspaces.minCount, root.maxWorkspaceNumber))
    readonly property int altWsShownCount: Math.min(9, Math.max(MatusConfig.bar.widgets.workspaces.minCount, root.maxWorkspaceNumber))

    readonly property string activeWsName: Hyprland.focusedWorkspace?.name ?? ""
    readonly property int activeWsNumber: {
        const n = parseInt(root.activeWsName, 10)
        return isNaN(n) ? 0 : n
    }
    readonly property int activeWsIndex: root.activeWsNumber > 0 ? root.activeWsNumber - 1 : -1

    readonly property Item activeView: {
        switch (MatusConfig.bar.widgets.workspaces.style) {
        case "material":
            return materialView
        case "index":
            return indexView
        case "ticks":
        case "gnome":
        default:
            return altView
        }
    }

    function updateWorkspaceData() {
        const all = Hyprland.workspaces.values
        const map = {}
        let maxNumber = 0
        const tempValues = MatusLockService.temporaryWorkspaces ? Object.values(MatusLockService.temporaryWorkspaces) : []
        for (let i = 0; i < all.length; i++) {
            const ws = all[i]
            const n = parseInt(ws.name, 10)
            if (!isNaN(n) && tempValues.indexOf(n) !== -1)
                continue
            if (ws.id > MatusLockService.workspaceIdSentinel)
                continue
            map[ws.name] = ws
            if (!isNaN(n) && n > maxNumber)
                maxNumber = n
        }
        root.wsMap = map
        root.maxWorkspaceNumber = maxNumber
    }

    function focusWorkspace(wsName) {
        const quoted = wsName.replace(/\\/g, "\\\\").replace(/"/g, "\\\"")
        MatusLogger.log("Ws", "Focus: " + wsName)
        Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + quoted + "\" })")
    }

    function handleWheel(wheel) {
        if (MatusConfig.bar.widgets.workspaces.style === "gnome") {
            let targetWs = WheelHelper.nextVisibleWorkspace(Hyprland.workspaces.values, wheel.angleDelta.y)
            if (!targetWs)
                return
            MatusLogger.log("Ws", "Scroll: " + targetWs.name)
            targetWs.activate()
            return
        }

        // Material, index, and ticks styles cycle sequentially
        const targetName = WheelHelper.nextSequentialWorkspaceName(Hyprland.workspaces.values, wheel.angleDelta.y)
        if (!targetName)
            return
        root.focusWorkspace(targetName)
    }

    clip: widthAnim.running || heightAnim.running
    implicitWidth: activeView.implicitWidth
    implicitHeight: activeView.implicitHeight
    width: implicitWidth
    height: implicitHeight

    Component.onCompleted: root.updateWorkspaceData()

    Behavior on implicitWidth {
        enabled: root.animationsEnabled

        MatusAnim {
            id: widthAnim

            type: MatusAnim.Standard
        }
    }

    Behavior on implicitHeight {
        enabled: root.animationsEnabled

        MatusAnim {
            id: heightAnim

            type: MatusAnim.Standard
        }
    }

    Connections {
        function onValuesChanged() {
            root.updateWorkspaceData()
        }

        target: Hyprland.workspaces
    }

    Connections {
        function onFocusedWorkspaceChanged() {
            root.updateWorkspaceData()
        }

        target: Hyprland
    }

    // Re-lock may reuse a workspace number without a list change — refresh the exclusion on lock.
    Connections {
        function onLockInitiated() {
            root.updateWorkspaceData()
        }

        target: MatusLockService
    }

    // Alternative indicators view (GNOME dots & Ticks styles)
    WorkspacesAlt {
        id: altView

        anchors.fill: parent
        visible: MatusConfig.bar.widgets.workspaces.style === "gnome" || MatusConfig.bar.widgets.workspaces.style === "ticks"
        style: MatusConfig.bar.widgets.workspaces.style === "ticks" ? "ticks" : "gnome"
        wsMap: root.wsMap
        count: root.altWsShownCount
        activeWsIndex: root.activeWsIndex
        orientation: root.orientation
        animationsEnabled: root.animationsEnabled

        onFocusRequested: function (wsName) {
            root.focusWorkspace(wsName)
        }

        onWheelScrolled: function (wheel) {
            root.handleWheel(wheel)
        }
    }

    // Material-style workspace shapes
    BarWidgets.WorkspacesMaterial {
        id: materialView

        anchors.fill: parent
        visible: MatusConfig.bar.widgets.workspaces.style === "material"
        wsMap: root.wsMap
        shownCount: root.wsShownCount
        orientation: root.orientation
        animationsEnabled: root.animationsEnabled
    }

    // Numeric style text index view
    WorkspacesIndex {
        id: indexView

        anchors.fill: parent
        visible: MatusConfig.bar.widgets.workspaces.style === "index"
        wsMap: root.wsMap
        shownCount: root.wsShownCount
        orientation: root.orientation
        animationsEnabled: root.animationsEnabled
    }

    // Fallback wheel cycle area for views without embedded wheel dispatch (material & index)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        z: 1
        cursorShape: Qt.PointingHandCursor

        onWheel: wheel => root.handleWheel(wheel)
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Components.Animations
import qs.Modules.Bar.Widgets as BarWidgets

Item {
    id: root

    readonly property bool active: announcing && !suppressed
    property bool suppressed: false
    readonly property real sidePadding: Math.round(16 * Theming.paddingMultiplier)

    property int previousWsId: -1
    readonly property int currentWsId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
    readonly property string currentWsName: Hyprland.focusedWorkspace ? (Hyprland.focusedWorkspace.name ?? "") : ""
    property bool announcing: false

    function announce() {
        // Add-on opt-out: the flash is pure feedback, disabled means silent switches
        if (!MatusConfig.bar.island.workspaces)
            return
        root.announcing = true
        hideTimer.restart()
        MatusLogger.log("Island", "Workspace switch → " + root.currentWsName)
    }

    implicitWidth: ws.implicitWidth + root.sidePadding * 2
    implicitHeight: ws.implicitHeight
    width: implicitWidth
    height: implicitHeight
    opacity: root.active ? 1 : 0
    visible: opacity > 0.01

    onCurrentWsIdChanged: {
        const from = root.previousWsId
        root.previousWsId = root.currentWsId
        // Ignore startup seeding (either id -1) and same-id noise
        if (from === -1 || root.currentWsId === -1 || from === root.currentWsId)
            return
        // Scratchpad / special workspace focus is noise, never a "switch"
        if (root.currentWsName.startsWith("special"))
            return
        root.announce()
    }

    Component.onCompleted: root.previousWsId = root.currentWsId

    // Reuse bar workspace widget
    BarWidgets.Workspaces {
        id: ws

        x: root.sidePadding
    }

    Behavior on opacity {
        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }

    // fades back out and the rest modes return
    Timer {
        id: hideTimer

        interval: 2000
        onTriggered: root.announcing = false
    }
}

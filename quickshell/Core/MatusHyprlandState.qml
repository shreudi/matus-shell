pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Live Hyprland window-state for shell surfaces.
Singleton {
    id: root

    readonly property bool hasVisibleWindows: {
        const mon = Hyprland.focusedMonitor || (Hyprland.monitors.values.length > 0 ? Hyprland.monitors.values[0] : null)
        return monitorHasWindows(mon)
    }

    function monitorHasWindows(monitor) {
        if (!monitor)
            return false

        const sp = monitor.lastIpcObject ? monitor.lastIpcObject.specialWorkspace : null
        const visibleSpecialName = (sp && sp.name) ? sp.name : ""

        return Hyprland.workspaces.values.some(function (workspace) {
            if (!workspace.monitor || workspace.monitor.name !== monitor.name)
                return false

            const isVisible = workspace.active || (visibleSpecialName !== "" && workspace.name === visibleSpecialName)
            if (!isVisible)
                return false

            return workspace.toplevels.values.length > 0
        })
    }

    // True when any toplevel on this monitor's visible workspace is true fullscreen (mode 2).
    function isMonitorFullscreen(monitor) {
        if (!monitor)
            return false

        const sp = monitor.lastIpcObject ? monitor.lastIpcObject.specialWorkspace : null
        const visibleSpecialName = (sp && sp.name) ? sp.name : ""

        return Hyprland.workspaces.values.some(function (workspace) {
            if (!workspace.monitor || workspace.monitor.name !== monitor.name)
                return false

            const isVisible = workspace.active || (visibleSpecialName !== "" && workspace.name === visibleSpecialName)
            if (!isVisible)
                return false

            return workspace.toplevels.values.some(function (toplevel) {
                if (!toplevel)
                    return false

                // Only mode 2 (true fullscreen) hides; 1 is maximized.
                const isWaylandFs = Boolean(toplevel.wayland && toplevel.wayland.fullscreen)
                const fs = toplevel.lastIpcObject ? toplevel.lastIpcObject.fullscreen : 0
                const isIpcFs = fs === true || fs === 2

                return isWaylandFs || isIpcFs
            })
        })
    }

    // Keeps lastIpcObject.specialWorkspace fresh for isMonitorFullscreen.
    Connections {
        function onRawEvent(event) {
            switch (event.name) {
            case "activespecial":
            case "activespecialv2":
                specialWsRefresh.schedule()
                break
            case "fullscreen":
            case "fullscreenstate":
            case "minimize":
            case "changefloatingmode":
            case "pin":
            case "openwindow":
            case "closewindow":
            case "movewindow":
                toplevelsRefresh.schedule()
                break
            }
        }

        target: Hyprland
    }

    MatusDebounce {
        id: specialWsRefresh

        interval: 150
        onTriggered: {
            Hyprland.refreshMonitors()
            Hyprland.refreshWorkspaces()
        }
    }

    MatusDebounce {
        id: toplevelsRefresh

        interval: 150
        onTriggered: Hyprland.refreshToplevels()
    }
}

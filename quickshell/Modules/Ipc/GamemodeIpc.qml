pragma ComponentBehavior: Bound

import Quickshell.Io
import qs.Core
import qs.Services

IpcHandler {
    id: root

    function disable(): string {
        MatusGamemodeService.disable()
        MatusLogger.log("Ipc", "Game mode disabled via IPC")
        return "disabled"
    }

    function enable(): string {
        MatusGamemodeService.enable()
        MatusLogger.log("Ipc", "Game mode enabled via IPC")
        return "enabled"
    }

    function toggle(): string {
        MatusGamemodeService.toggle()
        MatusLogger.log("Ipc", "Game mode toggled to " + MatusGamemodeService.active + " via IPC")
        return status()
    }

    function setEnabled(enabled: bool): string {
        MatusGamemodeService.setEnabled(enabled)
        MatusLogger.log("Ipc", "Game mode set to " + enabled + " via IPC")
        return status()
    }

    function status(): string {
        return MatusGamemodeService.active ? "enabled" : "disabled"
    }

    target: "gamemode"
}

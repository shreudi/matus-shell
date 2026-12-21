pragma ComponentBehavior: Bound

import Quickshell.Io
import qs.Core
import qs.Services

IpcHandler {
    id: root

    function disable(): string {
        const err = MatusGamemodeService.checkIpcLock("keepawake", "Keep awake")
        if (err !== "")
            return err
        MatusState.idleInhibited = false
        MatusLogger.log("Ipc", "Keep awake disabled via IPC")
        return "disabled"
    }

    function enable(): string {
        const err = MatusGamemodeService.checkIpcLock("keepawake", "Keep awake")
        if (err !== "")
            return err
        MatusState.idleInhibited = true
        MatusLogger.log("Ipc", "Keep awake enabled via IPC")
        return "enabled"
    }

    function toggle(): string {
        const err = MatusGamemodeService.checkIpcLock("keepawake", "Keep awake")
        if (err !== "")
            return err
        MatusIdleService.toggle()
        MatusLogger.log("Ipc", "Keep awake toggled to " + MatusState.idleInhibited + " via IPC")
        return status()
    }

    function setEnabled(enabled: bool): string {
        const err = MatusGamemodeService.checkIpcLock("keepawake", "Keep awake")
        if (err !== "")
            return err
        MatusState.idleInhibited = enabled
        MatusLogger.log("Ipc", "Keep awake set to " + enabled + " via IPC")
        return status()
    }

    function status(): string {
        return MatusState.idleInhibited ? "enabled" : "disabled"
    }

    target: "keepawake"
}

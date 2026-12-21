pragma ComponentBehavior: Bound

import Quickshell.Io
import qs.Core
import qs.Services

IpcHandler {
    id: root

    function disable(): string {
        const err = MatusGamemodeService.checkIpcLock("dnd", "DND")
        if (err !== "")
            return err
        MatusNotificationService.setDnd(false)
        MatusLogger.log("Ipc", "DND disabled via IPC")
        return "disabled"
    }

    function enable(): string {
        const err = MatusGamemodeService.checkIpcLock("dnd", "DND")
        if (err !== "")
            return err
        MatusNotificationService.setDnd(true)
        MatusLogger.log("Ipc", "DND enabled via IPC")
        return "enabled"
    }

    function toggle(): string {
        const err = MatusGamemodeService.checkIpcLock("dnd", "DND")
        if (err !== "")
            return err
        MatusNotificationService.toggleDnd()
        MatusLogger.log("Ipc", "DND toggled to " + MatusNotificationService.dndEnabled + " via IPC")
        return status()
    }

    function setEnabled(enabled: bool): string {
        const err = MatusGamemodeService.checkIpcLock("dnd", "DND")
        if (err !== "")
            return err
        MatusNotificationService.setDnd(enabled)
        MatusLogger.log("Ipc", "DND set to " + enabled + " via IPC")
        return status()
    }

    function status(): string {
        return MatusNotificationService.dndEnabled ? "enabled" : "disabled"
    }

    target: "dnd"
}

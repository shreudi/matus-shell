pragma ComponentBehavior: Bound

import Quickshell.Io
import qs.Core
import qs.Services

IpcHandler {
    id: root

    function disable(): string {
        const err = MatusGamemodeService.checkIpcLock("cava", "Cava")
        if (err !== "")
            return err
        MatusCavaService.enabled = false
        MatusLogger.log("Ipc", "Cava and all visualisers disabled via IPC")
        return "disabled"
    }

    function enable(): string {
        const err = MatusGamemodeService.checkIpcLock("cava", "Cava")
        if (err !== "")
            return err
        MatusCavaService.enabled = true
        MatusLogger.log("Ipc", "Cava and all visualisers enabled via IPC")
        return "enabled"
    }

    function toggle(): string {
        const err = MatusGamemodeService.checkIpcLock("cava", "Cava")
        if (err !== "")
            return err
        MatusCavaService.enabled = !MatusCavaService.enabled
        MatusLogger.log("Ipc", "Cava toggled to " + MatusCavaService.enabled + " via IPC")
        return status()
    }

    function setEnabled(enabled: bool): string {
        const err = MatusGamemodeService.checkIpcLock("cava", "Cava")
        if (err !== "")
            return err
        MatusCavaService.enabled = enabled
        MatusLogger.log("Ipc", "Cava set to " + enabled + " via IPC")
        return status()
    }

    function status(): string {
        return MatusCavaService.enabled ? "enabled" : "disabled"
    }

    target: "cava"
}

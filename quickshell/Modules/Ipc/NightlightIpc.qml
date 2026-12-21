pragma ComponentBehavior: Bound

import Quickshell.Io
import qs.Core
import qs.Services

IpcHandler {
    id: root

    function _unavailableError(): string {
        return MatusNightLightService.available ? "" : "error: night light unavailable (hyprsunset not available)"
    }

    function disable(): string {
        let err = MatusGamemodeService.checkIpcLock("nightlight", "Night Light")
        if (err !== "")
            return err
        err = _unavailableError()
        if (err !== "")
            return err
        MatusNightLightService.setEnabled(false)
        MatusLogger.log("Ipc", "Night Light disabled via IPC")
        return "disabled"
    }

    function enable(): string {
        let err = MatusGamemodeService.checkIpcLock("nightlight", "Night Light")
        if (err !== "")
            return err
        err = _unavailableError()
        if (err !== "")
            return err
        MatusNightLightService.setEnabled(true)
        MatusLogger.log("Ipc", "Night Light enabled via IPC")
        return "enabled"
    }

    function toggle(): string {
        let err = MatusGamemodeService.checkIpcLock("nightlight", "Night Light")
        if (err !== "")
            return err
        err = _unavailableError()
        if (err !== "")
            return err
        MatusNightLightService.toggle()
        MatusLogger.log("Ipc", "Night Light toggled to " + MatusNightLightService.nightLightEnabled + " via IPC")
        return status()
    }

    function setEnabled(enabled: bool): string {
        return enabled ? enable() : disable()
    }

    function status(): string {
        const err = _unavailableError()
        if (err !== "")
            return err
        return "enabled=" + MatusNightLightService.nightLightEnabled + " temp=" + MatusNightLightService.currentTemp + " mode=" + MatusNightLightService.currentMode + " override=" + MatusNightLightService.scheduleOverride + " until=" + MatusState.nightLightOverrideUntil
    }

    target: "nightlight"
}

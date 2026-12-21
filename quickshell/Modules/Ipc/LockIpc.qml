pragma ComponentBehavior: Bound

import Quickshell.Io
import qs.Core
import qs.Services

IpcHandler {
    id: root

    function lock(): string {
        MatusOverlays.flushOverlays()
        MatusLockService.lock()
        return "locked"
    }

    function status(): string {
        return (MatusLockService.locked || MatusLockService.lockPending) ? "locked" : "unlocked"
    }

    target: "lock"
}

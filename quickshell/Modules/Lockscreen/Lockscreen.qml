pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Services
import qs.Modules.Lockscreen

Scope {
    id: root

    WlSessionLock {
        id: sessionLock

        locked: MatusLockService.locked

        LockscreenSurface {
            lock: sessionLock
        }
    }

    GlobalShortcut {
        appid: "matushell"
        name: "lock"
        description: "Lock screen"
        onPressed: {
            MatusOverlays.flushOverlays()
            MatusLockService.lock()
        }
    }

    Connections {
        function onLockRequested() {
            MatusOverlays.flushOverlays()
            MatusLockService.lock()
        }

        target: MatusIdleService
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pam
import qs.Core
import qs.Services

// Lockscreen state, PAM authentication, dedicated empty workspaces, and window eviction.
Item {
    id: root

    property bool locked: false
    property bool lockPending: false
    property bool unlocking: false
    property var savedWorkspaces: ({})
    property var temporaryWorkspaces: ({})
    property var savedPinnedAddresses: []
    property string unlockFocusedMonitor: ""
    property string buffer: ""
    property bool isError: false
    property bool isAuthenticating: false
    // Daemon-synced via MatusOsdModel (never write here); refresh via "get_keyboard_locks".
    readonly property bool capsLock: MatusOsdModel.capslockOn
    property string userName: Quickshell.env("USER") || Quickshell.env("LOGNAME") || ""
    // Workspace IDs above this sentinel are Hyprland-internal/special, not user workspaces.
    readonly property int workspaceIdSentinel: 1000000

    signal lockInitiated

    function allocateEmptyWorkspaces(params) {
        params = params || {}
        const monitors = params.monitors || []
        const windowList = params.windowList || []
        const allMonitors = params.allMonitors || []

        const unavailable = {}

        // Workspaces with windows
        for (let i = 0; i < windowList.length; ++i) {
            const win = windowList[i]
            if (win && win.workspace && win.workspace.id > 0)
                unavailable[win.workspace.id] = true
        }

        // Workspaces currently active on any monitor
        for (let i = 0; i < allMonitors.length; ++i) {
            const m = allMonitors[i]
            if (m && m.activeWorkspace && m.activeWorkspace.id > 0)
                unavailable[m.activeWorkspace.id] = true
        }

        const result = {}
        const allocated = {}

        for (let mIdx = 0; mIdx < monitors.length; ++mIdx) {
            const mon = monitors[mIdx]
            const monName = typeof mon === "string" ? mon : (mon.name || "")
            if (!monName)
                continue
            let curWs = 1
            if (typeof mon === "object" && mon.activeWorkspaceId !== undefined && mon.activeWorkspaceId > 0) {
                curWs = mon.activeWorkspaceId
            } else {
                const mData = allMonitors.find(function (m) {
                    return m.name === monName
                })
                curWs = (mData && mData.activeWorkspace && mData.activeWorkspace.id > 0) ? mData.activeWorkspace.id : 1
            }

            if (curWs > root.workspaceIdSentinel)
                curWs = 1

            let candidate = 0
            const anchor = curWs >= 1 ? curWs : 1
            for (let d = 1; d <= 200; ++d) {
                const right = anchor + d
                if (right >= 1 && !unavailable[right] && !allocated[right]) {
                    candidate = right
                    break
                }
                const left = anchor - d
                if (left >= 1 && !unavailable[left] && !allocated[left]) {
                    candidate = left
                    break
                }
            }

            if (candidate === 0) {
                let maxOccupied = 1
                for (const k in unavailable) {
                    const num = Number(k)
                    if (num > maxOccupied && num < root.workspaceIdSentinel)
                        maxOccupied = num
                }
                candidate = maxOccupied + 1 + mIdx
            }

            allocated[candidate] = true
            unavailable[candidate] = true
            result[monName] = candidate
        }

        return result
    }

    function lock() {
        if (root.locked || root.unlocking || root.lockPending)
            return
        restoreTimer.stop()
        root.buffer = ""
        root.isError = false
        root.isAuthenticating = false

        if (MatusDaemonService.isConnected)
            MatusDaemonService.send("get_keyboard_locks")

        const activeMon = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
        const next = {}

        for (let i = 0; i < Quickshell.screens.length; ++i) {
            const screen = Quickshell.screens[i]
            const monName = screen ? screen.name : null
            if (!monName)
                continue
            const mData = Hyprland.monitors.values.find(function (m) {
                return m.name === monName
            })
            if (!mData || !mData.activeWorkspace)
                continue
            if (mData.specialWorkspace && mData.specialWorkspace.name !== "" && mData.specialWorkspace.id !== 0) {
                let specName = mData.specialWorkspace.name || ""
                let cleanSpecName = specName.startsWith("special:") ? specName.substring(8) : specName
                if (!cleanSpecName)
                    cleanSpecName = "special"
                Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + monName + "\" })")
                Hyprland.dispatch("hl.dsp.workspace.toggle_special(\"" + cleanSpecName + "\")")
            }

            const ws = mData.activeWorkspace.id ?? 1
            if (root.savedWorkspaces[monName] && (ws === root.temporaryWorkspaces[monName] || ws > root.workspaceIdSentinel)) {
                next[monName] = root.savedWorkspaces[monName]
            } else {
                next[monName] = ws
            }
        }

        const monitorsToAlloc = []
        for (let i = 0; i < Quickshell.screens.length; ++i) {
            const screen = Quickshell.screens[i]
            const monName = screen ? screen.name : null
            if (!monName)
                continue
            const mData = Hyprland.monitors.values.find(function (m) {
                return m.name === monName
            })
            if (!mData || !mData.activeWorkspace)
                continue
            monitorsToAlloc.push({
                "name": monName,
                "activeWorkspaceId": next[monName] ?? 1,
                "index": i
            })
        }

        const emptyMap = root.allocateEmptyWorkspaces({
            "monitors": monitorsToAlloc,
            "windowList": Hyprland.toplevels.values,
            "allMonitors": Hyprland.monitors.values
        })

        const temps = {}
        for (let i = 0; i < monitorsToAlloc.length; ++i) {
            const monName = monitorsToAlloc[i].name
            const lockWs = emptyMap[monName] || (next[monName] + 1)
            temps[monName] = lockWs
            Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + monName + "\" })")
            Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + lockWs + "\" })")
        }

        const pinnedAddrs = []
        const toplevels = Hyprland.toplevels.values
        for (let p = 0; p < toplevels.length; ++p) {
            const win = toplevels[p]
            if (win && win.pinned && win.address) {
                pinnedAddrs.push(win.address)
                Hyprland.dispatch("hl.dsp.window.pin({ window = \"address:" + win.address + "\" })")
            }
        }
        root.savedPinnedAddresses = pinnedAddrs

        if (activeMon !== "") {
            Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + activeMon + "\" })")
        }

        root.savedWorkspaces = next
        root.temporaryWorkspaces = temps
        root.lockPending = true
        lockDelayTimer.restart()
        MatusLogger.log("Lock", "Workspace switch triggered, waiting for transition to finish")
    }

    function unlock() {
        if (!root.locked || root.unlocking)
            return
        root.isAuthenticating = false
        root.unlocking = true
        root.unlockFocusedMonitor = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
        MatusSoundService.play("unlockscreen")
        MatusLogger.log("Lock", "Unlocking initiated, scheduling workspace restore")
        restoreTimer.restart()
    }

    function submitPassword() {
        if (root.isAuthenticating || root.buffer === "")
            return
        root.isAuthenticating = true
        root.isError = false
        pamTimeoutTimer.restart()
        if (!pamContext.start()) {
            pamTimeoutTimer.stop()
            root.isAuthenticating = false
            root.isError = true
            root.buffer = ""
            MatusLogger.error("Lock", "Failed to start PAM conversation")
            return
        }
        MatusLogger.log("Lock", "Authenticating...")
    }

    function cancelAuth() {
        if (root.isAuthenticating) {
            pamTimeoutTimer.stop()
            pamContext.abort()
            root.isAuthenticating = false
        }
        root.buffer = ""
        root.isError = false
    }

    function clearBuffer() {
        root.cancelAuth()
    }

    // Delay presenting WlSessionLock until the Hyprland workspace switch animation finishes
    Timer {
        id: lockDelayTimer

        interval: 260
        repeat: false
        onTriggered: {
            root.lockPending = false
            root.locked = true
            MatusSoundService.play("lockscreen")
            root.lockInitiated()
            MatusLogger.log("Lock", "Screen locked on dedicated workspaces: " + JSON.stringify(root.temporaryWorkspaces))
        }
    }

    // Watchdog timer to abort hanging PAM modules (e.g. fingerprint or remote PAM timeouts)
    Timer {
        id: pamTimeoutTimer

        interval: 15000
        repeat: false
        onTriggered: {
            if (root.isAuthenticating) {
                MatusLogger.warn("Lock", "PAM authentication timed out, aborting")
                pamContext.abort()
                root.isAuthenticating = false
                root.isError = true
                root.buffer = ""
            }
        }
    }

    PamContext {
        id: pamContext

        config: "login"
        user: root.userName
        onResponseRequiredChanged: {
            if (!responseRequired)
                return
            respond(root.buffer)
            root.buffer = ""
        }
        onCompleted: function (result) {
            pamTimeoutTimer.stop()
            root.isAuthenticating = false
            root.buffer = ""
            if (result === PamResult.Success) {
                root.unlock()
            } else {
                root.isError = true
                MatusLogger.log("Lock", "Auth failed: " + result)
            }
        }
        onError: function (error) {
            pamTimeoutTimer.stop()
            root.isAuthenticating = false
            root.buffer = ""
            root.isError = true
            MatusLogger.warn("Lock", "PAM error: " + error)
        }
        onMessageChanged: {
            if (messageIsError && message !== "") {
                root.buffer = ""
                root.isError = true
            }
        }
    }

    Timer {
        id: restoreTimer

        interval: 450
        repeat: false
        onTriggered: {
            for (let j = 0; j < Quickshell.screens.length; ++j) {
                const monName = Quickshell.screens[j] ? Quickshell.screens[j].name : ""
                if (!monName)
                    continue
                const wsId = root.savedWorkspaces[monName]
                const tempWs = root.temporaryWorkspaces[monName]
                if (wsId !== undefined) {
                    const mData = Hyprland.monitors.values.find(function (m) {
                        return m.name === monName
                    })
                    const curWs = mData && mData.activeWorkspace ? mData.activeWorkspace.id : undefined
                    if (curWs === tempWs || curWs > root.workspaceIdSentinel || (curWs !== undefined && curWs !== wsId)) {
                        Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + monName + "\" })")
                        Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + wsId + "\" })")
                    }
                }
            }

            if (root.savedPinnedAddresses && root.savedPinnedAddresses.length > 0) {
                for (let r = 0; r < root.savedPinnedAddresses.length; ++r) {
                    const addr = root.savedPinnedAddresses[r]
                    if (addr) {
                        Hyprland.dispatch("hl.dsp.window.pin({ window = \"address:" + addr + "\" })")
                    }
                }
                root.savedPinnedAddresses = []
            }

            if (root.unlockFocusedMonitor !== "") {
                Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + root.unlockFocusedMonitor + "\" })")
            }

            root.savedWorkspaces = {}
            root.temporaryWorkspaces = {}
            root.buffer = ""
            root.isError = false
            root.isAuthenticating = false
            root.locked = false
            root.unlocking = false

            MatusLogger.log("Lock", "Workspaces restored and lock released")
        }
    }

    // Evict any newly opened windows out of temporary lock workspaces
    Connections {
        function onValuesChanged() {
            if (!root.locked || root.unlocking)
                return
            const tempValues = Object.values(root.temporaryWorkspaces)
            if (tempValues.length === 0)
                return
            const toplevels = Hyprland.toplevels.values
            for (let i = 0; i < toplevels.length; ++i) {
                const win = toplevels[i]
                if (!win || !win.workspace || !win.address)
                    continue
                const isLockWs = tempValues.indexOf(win.workspace.id) !== -1 || win.workspace.id > root.workspaceIdSentinel
                if (isLockWs) {
                    let targetWs = 1
                    const monName = win.monitor ? win.monitor.name : ""
                    if (monName && root.savedWorkspaces[monName] && tempValues.indexOf(root.savedWorkspaces[monName]) === -1) {
                        targetWs = root.savedWorkspaces[monName]
                    }
                    Hyprland.dispatch("hl.dsp.window.move({ workspace = " + targetWs + ", follow = false, window = \"address:" + win.address + "\" })")
                }
            }
        }

        target: Hyprland.toplevels
    }
}

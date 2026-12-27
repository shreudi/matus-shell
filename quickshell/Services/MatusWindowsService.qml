pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services

// Hyprland window appearance, animation, and tiling settings backed by the Go daemon.
Item {
    id: root

    property bool overrideActive: false
    property bool hasOverrides: false
    property bool loading: false
    property string error: ""
    property var state: ({})
    property var defaults: ({})
    property var overrides: ({})

    property var _pendingPatch: ({})
    property var _lastConfirmed: null
    property int _reqCounter: 0

    function refresh(): void {
        root.loading = true
        root.error = ""
        if (!MatusDaemonService.send("windows.get")) {
            root.loading = false
            root.error = "Unable to reach the Matushell daemon."
        }
    }

    function isOverridden(dotPath: string): bool {
        if (!dotPath || !root.overrides)
            return false
        const parts = dotPath.split(".")
        let cur = root.overrides
        for (let i = 0; i < parts.length; i++) {
            if (cur === null || cur === undefined || typeof cur !== "object")
                return false
            if (!(parts[i] in cur) || cur[parts[i]] === null || cur[parts[i]] === undefined)
                return false
            cur = cur[parts[i]]
        }
        return true
    }

    function defaultFor(dotPath: string): var {
        if (!dotPath || !root.defaults)
            return undefined
        const parts = dotPath.split(".")
        let cur = root.defaults
        for (let i = 0; i < parts.length; i++) {
            if (cur === null || cur === undefined || typeof cur !== "object")
                return undefined
            cur = cur[parts[i]]
        }
        return cur
    }

    function patch(obj: var, immediate: bool): void {
        if (!obj)
            return
        root.state = root._deepMerge(root.state || ({}), obj)
        root.overrides = root._deepMerge(root.overrides || ({}), obj)
        root.hasOverrides = true
        root._pendingPatch = root._deepMerge(root._pendingPatch || ({}), obj)
        if (immediate === true) {
            applyTimer.stop()
            root._flushPatch()
        } else {
            applyTimer.restart()
        }
    }

    function resetField(dotPath: string): void {
        if (!dotPath)
            return
        root._pendingPatch = root._deleteDotPath(root._pendingPatch, dotPath)
        if (Object.keys(root._pendingPatch).length === 0)
            applyTimer.stop()
        root.error = ""
        if (!MatusDaemonService.send("windows.reset", {
            "req_id": root._nextReqId(),
            "fields": [dotPath]
        })) {
            root.error = "Unable to reach the Matushell daemon."
        }
    }

    function resetAll(): void {
        applyTimer.stop()
        root._pendingPatch = ({})
        root.error = ""
        MatusLogger.log("Windows", "Resetting Hyprland window overrides to defaults")
        if (!MatusDaemonService.send("windows.reset", {
            "req_id": root._nextReqId(),
            "fields": []
        })) {
            root.error = "Unable to reach the Matushell daemon."
        }
    }

    function reloadHyprland(): void {
        root.error = ""
        if (!MatusDaemonService.send("windows.reload", {
            "req_id": root._nextReqId()
        })) {
            root.error = "Unable to reach the Matushell daemon."
        }
    }

    function _deleteDotPath(obj: var, dotPath: string): var {
        if (!obj || typeof obj !== "object")
            return ({})
        const parts = dotPath.split(".")
        const key = parts[0]
        const out = Object.assign({}, obj)
        if (parts.length === 1) {
            delete out[key]
            return out
        }
        if (!(key in out) || out[key] === null || typeof out[key] !== "object")
            return out
        const child = root._deleteDotPath(out[key], parts.slice(1).join("."))
        if (Object.keys(child).length === 0)
            delete out[key]
        else
            out[key] = child
        return out
    }

    function _nextReqId(): string {
        root._reqCounter += 1
        return "windows-" + root._reqCounter
    }

    function _deepMerge(base: var, patchObj: var): var {
        const out = Object.assign({}, base || ({}))
        if (!patchObj)
            return out
        const keys = Object.keys(patchObj)
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i]
            const v = patchObj[k]
            if (v !== null && typeof v === "object" && !Array.isArray(v))
                out[k] = root._deepMerge(out[k] || ({}), v)
            else
                out[k] = v
        }
        return out
    }

    function _restoreLastConfirmed(): void {
        root._pendingPatch = ({})
        applyTimer.stop()
        if (!root._lastConfirmed)
            return
        root.overrideActive = root._lastConfirmed.overrideActive
        root.hasOverrides = root._lastConfirmed.hasOverrides
        root.state = root._lastConfirmed.state
        root.overrides = root._lastConfirmed.overrides
    }

    function _flushPatch(): void {
        const pending = root._pendingPatch
        if (!pending || Object.keys(pending).length === 0)
            return
        root._pendingPatch = ({})
        const payload = Object.assign({
            "req_id": root._nextReqId()
        }, pending)
        root.error = ""
        if (!MatusDaemonService.send("windows.set", payload)) {
            root._restoreLastConfirmed()
            root.error = "Unable to reach the Matushell daemon."
        }
    }

    function _applyPayload(data: var): void {
        if (!data)
            return
        root.overrideActive = data.overrideActive ?? false
        root.hasOverrides = data.hasOverrides ?? false
        if (data.defaults)
            root.defaults = data.defaults
        const confirmedState = data.state || root.state || ({})
        const confirmedOverrides = data.overrides !== undefined ? (data.overrides || ({})) : (root.overrides || ({}))
        root._lastConfirmed = {
            overrideActive: root.overrideActive,
            hasOverrides: root.hasOverrides,
            state: confirmedState,
            overrides: confirmedOverrides
        }
        const pending = root._pendingPatch || ({})
        const hasPending = Object.keys(pending).length > 0
        if (data.state)
            root.state = hasPending ? root._deepMerge(data.state, pending) : data.state
        if (data.overrides !== undefined)
            root.overrides = hasPending ? root._deepMerge(data.overrides || ({}), pending) : (data.overrides || ({}))
        root.loading = false
        root.error = ""
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("windows", function (data) {
            root._applyPayload(data)
        })
        MatusDaemonService.subscribe("error", function (data) {
            if (!data)
                return
            if (data.action === "windows.get" || data.action === "windows.set" || data.action === "windows.reset" || data.action === "windows.reload") {
                if (data.action === "windows.set" || data.action === "windows.reset")
                    root._restoreLastConfirmed()
                root.loading = false
                root.error = data.error || "Failed to update Hyprland window settings."
            }
        })
        MatusDaemonService.subscribeConnected(function () {
            root.refresh()
        })
    }

    Connections {
        function onIsConnectedChanged(): void {
            if (!MatusDaemonService.isConnected)
                root.loading = false
        }

        target: MatusDaemonService
    }

    Timer {
        id: applyTimer

        interval: 100
        repeat: false
        onTriggered: root._flushPatch()
    }
}

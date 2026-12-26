pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services

// System overview, hardware specs, and shell/dots version info backed by the Go daemon (matus).
Item {
    id: root

    readonly property string statusUpToDate: "up_to_date"
    readonly property string statusOutdated: "outdated"
    readonly property string statusUnknown: "unknown"

    property bool loaded: false
    property bool checkingRemote: false
    property bool checkedRemote: false
    property string checkedAt: ""
    property string updateError: ""
    property bool copied: false

    property var system: ({})
    property var hardware: ({})
    property var software: ({})

    readonly property string hostname: (root.system && root.system.hostname) ? root.system.hostname : MatusSystemService.hostname
    readonly property string device: (root.system && root.system.device) ? root.system.device : ""
    readonly property string distro: (root.system && root.system.distro) ? root.system.distro : MatusSystemService.distroName
    readonly property string distroId: (root.system && root.system.distroId) ? root.system.distroId : MatusSystemService.distroId
    readonly property string distroHomeUrl: (root.system && root.system.distroHomeUrl) ? root.system.distroHomeUrl : ""
    readonly property string distroDocsUrl: (root.system && root.system.distroDocsUrl) ? root.system.distroDocsUrl : ""
    readonly property string distroBugsUrl: (root.system && root.system.distroBugsUrl) ? root.system.distroBugsUrl : ""
    readonly property string kernel: (root.system && root.system.kernel) ? root.system.kernel : ""
    readonly property string firmware: (root.system && root.system.firmware) ? root.system.firmware : ""

    readonly property string cpu: (root.hardware && root.hardware.cpu) ? root.hardware.cpu : ""
    readonly property var gpus: (root.hardware && Array.isArray(root.hardware.gpus)) ? root.hardware.gpus : []
    readonly property string memoryFormatted: (root.hardware && root.hardware.memoryFormatted) ? root.hardware.memoryFormatted : ""
    readonly property string storageFormatted: (root.hardware && root.hardware.storageFormatted) ? root.hardware.storageFormatted : ""

    readonly property string matusVersion: (root.software && root.software.matusVersion) ? root.software.matusVersion : ""
    readonly property var shellInfo: (root.software && root.software.shell) ? root.software.shell : ({})
    readonly property var dotsInfo: (root.software && root.software.dots) ? root.software.dots : ({})
    readonly property var dependencies: (root.software && Array.isArray(root.software.dependencies)) ? root.software.dependencies : []

    readonly property string lastCheckedText: root._formatCheckedAt(root.checkedAt)

    function refreshLocal(): void {
        MatusDaemonService.send("get_about_info", {
            "checkRemote": false
        })
    }

    function checkForUpdates(): void {
        if (root.checkingRemote)
            return
        root.checkingRemote = true
        remoteTimeoutTimer.restart()
        const sent = MatusDaemonService.send("get_about_info", {
            "checkRemote": true
        })
        if (!sent) {
            root.checkingRemote = false
            remoteTimeoutTimer.stop()
        }
    }

    function runUpdate(): void {
        root.updateError = ""
        const sent = MatusDaemonService.send("run_update", {})
        if (!sent) {
            root.updateError = "Daemon disconnected"
            updateErrorResetTimer.restart()
        }
    }

    function dependencyVersion(key: string): string {
        const target = (key || "").toLowerCase()
        const list = root.dependencies
        for (let i = 0; i < list.length; i++) {
            const item = list[i]
            if (!item)
                continue
            const bin = (item.binary || "").toLowerCase()
            const name = (item.name || "").toLowerCase()
            if (bin === target || name === target)
                return item.version || ""
        }
        return ""
    }

    function copySystemInfo(): void {
        const lines = []
        lines.push("# Matushell System Info")
        lines.push("")
        lines.push("## System")
        lines.push("- Hostname: " + (root.hostname || "Unknown"))
        if (root.device)
            lines.push("- Device: " + root.device)
        lines.push("- Distro: " + (root.distro || "Unknown"))
        if (root.kernel)
            lines.push("- Kernel: " + root.kernel)
        if (root.firmware)
            lines.push("- Firmware: " + root.firmware)
        lines.push("- Uptime: " + MatusSystemService.uptimeString)

        lines.push("")
        lines.push("## Hardware")
        if (root.cpu)
            lines.push("- CPU: " + root.cpu)
        if (root.gpus.length === 1) {
            lines.push("- GPU: " + root.gpus[0])
        } else {
            for (let i = 0; i < root.gpus.length; i++)
                lines.push("- GPU " + (i + 1) + ": " + root.gpus[i])
        }
        if (root.memoryFormatted)
            lines.push("- Memory: " + root.memoryFormatted)
        if (root.storageFormatted)
            lines.push("- Storage: " + root.storageFormatted)

        lines.push("")
        lines.push("## Software & Versions")
        if (root.matusVersion)
            lines.push("- matus: " + root.matusVersion)
        if (root.shellInfo.displayLine)
            lines.push("- matus-shell: " + root.shellInfo.displayLine)
        if (root.dotsInfo.found && root.dotsInfo.displayLine)
            lines.push("- matus-dots: " + root.dotsInfo.displayLine)
        for (let i = 0; i < root.dependencies.length; i++) {
            const dep = root.dependencies[i]
            if (dep && dep.name)
                lines.push("- " + dep.name + ": " + (dep.version || "Not found"))
        }

        Quickshell.clipboardText = lines.join("\n")
        root.copied = true
        copiedResetTimer.restart()
        MatusLogger.log("About", "Copied system summary to clipboard")
    }

    function _formatCheckedAt(iso: string): string {
        if (!iso)
            return ""
        const parsed = new Date(iso)
        if (isNaN(parsed.getTime()))
            return ""
        const now = new Date()
        const sameDay = parsed.getFullYear() === now.getFullYear() && parsed.getMonth() === now.getMonth() && parsed.getDate() === now.getDate()
        if (sameDay)
            return Qt.formatTime(parsed, "HH:mm")
        return Qt.formatDateTime(parsed, "MMM d, HH:mm")
    }

    function _isSameLocalTarget(prev: var, next: var, checkFound: bool): bool {
        if (!prev || !next)
            return false
        if (checkFound && Boolean(prev.found) !== Boolean(next.found))
            return false
        if (prev.localCommit !== next.localCommit || prev.dirty !== next.dirty)
            return false
        if (prev.packageVersion !== next.packageVersion || prev.packageName !== next.packageName || prev.installMethod !== next.installMethod)
            return false
        return true
    }

    function _hasRemoteResult(info: var): bool {
        return Boolean(info && (info.remoteCommit || (info.status && info.status !== root.statusUnknown)))
    }

    function _preserveRemoteInfo(prev: var, next: var, checkFound: bool): var {
        if (!next)
            return prev || ({})
        if (!prev)
            return next
        if (!root._isSameLocalTarget(prev, next, checkFound))
            return next
        if (!root._hasRemoteResult(prev))
            return next
        return Object.assign({}, next, {
            remoteCommit: prev.remoteCommit || "",
            status: prev.status || next.status,
            displayLine: prev.displayLine || next.displayLine
        })
    }

    function _applyPayload(data: var): void {
        if (!data)
            return
        const isRemote = Boolean(data.checkedRemote)
        if (data.system)
            root.system = data.system
        if (data.hardware)
            root.hardware = data.hardware
        if (data.software) {
            if (isRemote || !root.checkedRemote) {
                root.software = data.software
            } else {
                const prevSw = root.software || ({})
                const nextSw = data.software
                const nextShell = root._preserveRemoteInfo(prevSw.shell, nextSw.shell, false)
                const nextDots = root._preserveRemoteInfo(prevSw.dots, nextSw.dots, true)
                const shellInvalidated = Boolean(prevSw.shell && nextSw.shell) && !root._isSameLocalTarget(prevSw.shell, nextSw.shell, false)
                const dotsPresent = Boolean(nextDots && nextDots.found)
                const dotsInvalidated = Boolean(prevSw.dots && nextSw.dots) && !root._isSameLocalTarget(prevSw.dots, nextSw.dots, true)
                root.software = Object.assign({}, nextSw, {
                    shell: nextShell,
                    dots: nextDots
                })
                // Reset remote check metadata when local updates invalidated every checked component.
                if ((shellInvalidated || dotsInvalidated) && !root._hasRemoteResult(nextShell) && (!dotsPresent || !root._hasRemoteResult(nextDots))) {
                    root.checkedRemote = false
                    root.checkedAt = ""
                }
            }
        }
        if (isRemote) {
            root.checkedRemote = true
            if (typeof data.checkedAt === "string")
                root.checkedAt = data.checkedAt
            root.checkingRemote = false
            remoteTimeoutTimer.stop()
        }
        root.loaded = true
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("about_info", function (data) {
            root._applyPayload(data)
        })
        MatusDaemonService.subscribe("update_started", function (data) {
            if (!data || data.ok) {
                root.updateError = ""
                updateErrorResetTimer.stop()
                return
            }
            root.updateError = data.error || "Could not launch update terminal"
            updateErrorResetTimer.restart()
            MatusLogger.warn("About", "Failed to launch update: " + root.updateError)
        })
        MatusDaemonService.subscribeConnected(function () {
            if (root.checkingRemote) {
                root.checkingRemote = false
                remoteTimeoutTimer.stop()
            }
            root.refreshLocal()
        })
    }

    Timer {
        id: remoteTimeoutTimer

        interval: 20000
        repeat: false
        onTriggered: {
            if (root.checkingRemote) {
                root.checkingRemote = false
                MatusLogger.warn("About", "Remote update check timed out")
            }
        }
    }

    Timer {
        id: copiedResetTimer

        interval: 2000
        repeat: false
        onTriggered: root.copied = false
    }

    Timer {
        id: updateErrorResetTimer

        interval: 6000
        repeat: false
        onTriggered: root.updateError = ""
    }
}

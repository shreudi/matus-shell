pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services

// Hyprland monitor discovery, draft apply, and 15s revert guard backed by the Go daemon.
Item {
    id: root

    property bool supported: false
    property bool ready: false
    property var monitors: []
    property var pendingConfirm: ({
            active: false,
            secondsLeft: 0
        })

    function refresh(): void {
        MatusDaemonService.send("get_monitors")
    }

    function applyMonitors(specs: var): void {
        if (!specs || specs.length === 0)
            return
        MatusLogger.log("Monitors", "Applying " + specs.length + " monitor spec(s)")
        MatusDaemonService.send("apply_monitors", {
            "specs": specs
        })
    }

    function confirm(): void {
        MatusLogger.log("Monitors", "Confirming monitor changes")
        MatusDaemonService.send("confirm_monitors")
    }

    function revert(): void {
        MatusLogger.log("Monitors", "Reverting monitor changes")
        MatusDaemonService.send("revert_monitors")
    }

    function resetMonitor(name: string): void {
        if (!name)
            return
        MatusLogger.log("Monitors", "Resetting monitor " + name)
        MatusDaemonService.send("reset_monitor", {
            "name": name
        })
    }

    function resetAll(): void {
        MatusLogger.log("Monitors", "Resetting all monitors")
        MatusDaemonService.send("reset_all_monitors")
    }

    // Logical desktop rectangle of a monitor in window coordinates.
    function area(m: var): var {
        if (!m)
            return {
                x: 0,
                y: 0,
                w: 1920,
                h: 1080
            }
        const scale = m.scale > 0 ? m.scale : 1
        const w = m.w / scale
        const h = m.h / scale
        return (m.transform % 2) ? {
            x: m.x,
            y: m.y,
            w: h,
            h: w
        } : {
            x: m.x,
            y: m.y,
            w: w,
            h: h
        }
    }

    function isSharpScale(w: int, h: int, scale: real): bool {
        const k = Math.round(scale * 120)
        if (k <= 0)
            return false
        return (w * 120) % k === 0 && (h * 120) % k === 0 && (Math.min(w, h) * 120) / k >= 600
    }

    // Rational scales producing exact integer logical pixels (>= 600 min dimension).
    function sharpScales(m: var): var {
        if (!m)
            return [1]
        const candidates = [120, 144, 150, 160, 180, 192, 200, 210, 225, 240, 300, 360]
        const out = []
        for (let i = 0; i < candidates.length; i++) {
            const k = candidates[i]
            if ((m.w * 120) % k === 0 && (m.h * 120) % k === 0 && (Math.min(m.w, m.h) * 120) / k >= 600)
                out.push(k / 120)
        }
        if (out.length === 0)
            out.push(1)
        const cur = m.scale > 0 ? m.scale : 1
        if (!out.some(s => Math.abs(s - cur) < 0.01))
            out.push(cur)
        return out.sort((a, b) => a - b)
    }

    function dedupeResolutions(modes: var): var {
        const out = []
        const list = modes || []
        for (let i = 0; i < list.length; i++) {
            const x = list[i]
            if (!out.some(s => s.w === x.w && s.h === x.h)) {
                out.push({
                    w: x.w,
                    h: x.h,
                    top: x.hz
                })
            }
        }
        return out
    }

    function ratesForResolution(modes: var, w: int, h: int): var {
        const out = []
        const list = modes || []
        for (let i = 0; i < list.length; i++) {
            const x = list[i]
            if (x.w === w && x.h === h && !out.includes(x.hz))
                out.push(x.hz)
        }
        return out
    }

    function formatRate(hz: real, allRates: var): string {
        const rates = allRates || []
        const clash = rates.some(r => r !== hz && Math.round(r) === Math.round(hz))
        return clash && Math.abs(hz - Math.round(hz)) > 0.004 ? hz.toFixed(2) : String(Math.round(hz))
    }

    // Slides active non-mirrored displays together over any empty gap.
    function closeGaps(list: var): var {
        const out = (list || []).map(m => Object.assign({}, m))
        const axes = [["x", "w"], ["y", "h"]]
        for (let a = 0; a < axes.length; a++) {
            const at = axes[a][0]
            const size = axes[a][1]
            const on = out.filter(m => m.on && (!m.mirror || m.mirror === "")).sort((p, q) => p[at] - q[at])
            let end = on.length > 0 ? on[0][at] : 0
            for (let i = 0; i < on.length; i++) {
                const m = on[i]
                const hole = m[at] - end
                if (hole > 0) {
                    for (let j = 0; j < on.length; j++) {
                        if (on[j][at] >= m[at])
                            on[j][at] = Math.round(on[j][at] - hole)
                    }
                }
                end = Math.max(end, m[at] + root.area(m)[size])
            }
        }
        return out
    }

    function normalizeOrigin(list: var): var {
        const out = (list || []).map(m => Object.assign({}, m))
        const on = out.filter(m => m.on && (!m.mirror || m.mirror === ""))
        if (on.length === 0)
            return out
        const dx = Math.min(...on.map(m => m.x))
        const dy = Math.min(...on.map(m => m.y))
        if (dx === 0 && dy === 0)
            return out
        for (let i = 0; i < on.length; i++) {
            on[i].x = Math.round(on[i].x - dx)
            on[i].y = Math.round(on[i].y - dy)
        }
        return out
    }

    function cloneMonitors(list: var): var {
        return (list || []).map(m => Object.assign({}, m))
    }

    function toSpec(m: var): var {
        return {
            output: m.name,
            mode: m.w + "x" + m.h + "@" + Number(m.hz).toFixed(2),
            position: Math.round(m.x) + "x" + Math.round(m.y),
            scale: Math.round((m.scale > 0 ? m.scale : 1) * 1e6) / 1e6,
            transform: Math.round(m.transform || 0),
            disabled: !m.on,
            mirror: m.mirror || "",
            vrr: Math.round(m.vrr || 0),
            bitdepth: m.deep ? 10 : 8,
            cm: m.preset || "srgb",
            sdrBrightness: Math.round((m.sdrBrightness || 1) * 100) / 100,
            sdrSaturation: Math.round((m.sdrSaturation || 1) * 100) / 100
        }
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("monitors", function (data) {
            if (!data)
                return
            root.supported = data.supported ?? false
            root.monitors = data.monitors ?? []
            root.ready = true
        })
        MatusDaemonService.subscribe("monitors_confirm", function (data) {
            if (!data)
                return
            root.pendingConfirm = {
                active: data.active ?? false,
                secondsLeft: data.secondsLeft ?? 0
            }
        })
        MatusDaemonService.subscribeConnected(function () {
            MatusDaemonService.send("get_monitors")
        })
    }
}

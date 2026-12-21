pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core

Item {
    id: root

    readonly property int durationShort1: scaledMs(50)
    readonly property int durationShort2: scaledMs(100)
    readonly property int durationShort3: scaledMs(150)
    readonly property int durationShort4: scaledMs(200)

    readonly property int durationMedium1: scaledMs(250)
    readonly property int durationMedium2: scaledMs(300)
    readonly property int durationMedium3: scaledMs(350)
    readonly property int durationMedium4: scaledMs(400)

    readonly property int durationLong1: scaledMs(450)
    readonly property int durationLong2: scaledMs(500)
    readonly property int durationLong3: scaledMs(550)
    readonly property int durationLong4: scaledMs(600)

    readonly property int durationExtraLong1: scaledMs(700)
    readonly property int durationExtraLong2: scaledMs(800)
    readonly property int durationExtraLong3: scaledMs(900)
    readonly property int durationExtraLong4: scaledMs(1000)

    readonly property int durationSmall: durationShort4
    readonly property int durationNormal: durationMedium4
    readonly property int durationLarge: durationLong4
    readonly property int durationExtraLarge: durationExtraLong4

    readonly property int durationFastSpatial: durationMedium3
    readonly property int durationDefaultSpatial: durationLong2
    readonly property int durationSlowSpatial: scaledMs(MatusConfig.animation.overshootEnabled ? 650 : 750)
    readonly property int durationEditRevealIn: scaledMs(760)
    readonly property int durationEditRevealOut: scaledMs(340)
    readonly property real editRevealBand: 0.45

    readonly property int durationFastEffects: durationShort3
    readonly property int durationDefaultEffects: durationShort4
    readonly property int durationSlowEffects: durationMedium2

    // Spatial curves (scheme-aware: expressive bounce vs standard clean)
    readonly property var curveFastSpatial: MatusConfig.animation.overshootEnabled ? [0.42, 1.67, 0.21, 0.9, 1, 1] : [0.27, 1.06, 0.18, 1, 1, 1]
    readonly property var curveDefaultSpatial: MatusConfig.animation.overshootEnabled ? [0.38, 1.21, 0.22, 1, 1, 1] : [0.27, 1.06, 0.18, 1, 1, 1]
    readonly property var curveSlowSpatial: MatusConfig.animation.overshootEnabled ? [0.39, 1.29, 0.35, 0.98, 1, 1] : [0.27, 1.06, 0.18, 1, 1, 1]

    // Effects curves (strictly non-overshooting for alpha/color/blur)
    readonly property var curveFastEffects: [0.31, 0.94, 0.34, 1, 1, 1]
    readonly property var curveDefaultEffects: [0.34, 0.80, 0.34, 1, 1, 1]
    readonly property var curveSlowEffects: [0.34, 0.88, 0.34, 1, 1, 1]

    // Standard easing family (utilitarian / on-screen)
    readonly property var curveStandard: [0.2, 0, 0, 1, 1, 1]
    readonly property var curveStandardDecel: [0, 0, 0, 1, 1, 1]
    readonly property var curveStandardAccel: [0.3, 0, 1, 1, 1, 1]

    // Emphasized easing family (asymmetric enter / exit; true M3 2-segment cubic spline)
    readonly property var curveEmphasized: [0.05, 0, 0.133, 0.06, 0.166, 0.4, 0.208, 0.82, 0.25, 1, 1, 1]
    readonly property var curveEmphasizedDecel: [0.05, 0.7, 0.1, 1, 1, 1]
    readonly property var curveEmphasizedAccel: [0.3, 0, 0.8, 0.15, 1, 1]

    // Trailing-indicator glide (ease-in-out sine)
    readonly property var curveGlide: [0.37, 0, 0.63, 1, 1, 1]

    readonly property real overshootMultiplier: MatusConfig.animation.overshootStrength / 100.0
    readonly property real panelOvershootScale: 0.88 * overshootMultiplier
    readonly property real panelOvershootOffset: 44 * overshootMultiplier
    readonly property int panelOvershootBuffer: Math.round(33 * overshootMultiplier)

    readonly property var _spatialLut: _buildSpatialLut(curveDefaultSpatial)

    function scaledMs(base: int): int {
        return Math.max(1, Math.round(base * (MatusConfig.animation.speedScale / 100.0)))
    }

    function _buildSpatialLut(c: var): var {
        const n = 128
        const lut = new Float32Array(n + 1)
        lut[0] = 0.0
        lut[n] = 1.0
        for (let s = 1; s < n; s++) {
            const targetX = s / n
            let lo = 0.0
            let hi = 1.0
            let u = targetX
            for (let i = 0; i < 12; i++) {
                const v = 1.0 - u
                const x = 3 * v * v * u * c[0] + 3 * v * u * u * c[2] + u * u * u
                if (x < targetX)
                    lo = u
                else
                    hi = u
                u = (lo + hi) * 0.5
            }
            const v = 1.0 - u
            lut[s] = 3 * v * v * u * c[1] + 3 * v * u * u * c[3] + u * u * u
        }
        return lut
    }

    // Total duration (enter + capped stagger) for a cascading list/grid of `count` items
    function cascadeTotalMs(count: int): int {
        return cascadeTotalMsWith(count, durationDefaultSpatial, 22, 320)
    }

    function cascadeTotalMsWith(count: int, enterMs: int, stepMs: int, capMs: int): int {
        const cap = scaledMs(capMs)
        const step = scaledMs(stepMs)
        return enterMs + Math.min(cap, Math.max(0, count - 1) * step)
    }

    // Per-item eased cascade scalar in [0, 1+] from a linear progress scalar (0..1)
    function cascadeT(progress: real, index: int, count: int): real {
        return cascadeTWith(progress, index, count, durationDefaultSpatial, 22, 320)
    }

    function cascadeTWith(progress: real, index: int, count: int, enterMs: int, stepMs: int, capMs: int): real {
        if (progress <= 0.0)
            return 0.0
        if (progress >= 1.0)
            return 1.0
        const cap = scaledMs(capMs)
        const step = scaledMs(stepMs)
        const maxDelay = Math.min(cap, Math.max(0, count - 1) * step)
        const total = enterMs + maxDelay
        const delay = Math.min(maxDelay, Math.max(0, index) * step)
        const raw = (progress * total - delay) / enterMs
        if (raw <= 0.0)
            return 0.0
        if (raw >= 1.0)
            return 1.0
        return easeSpatial(raw)
    }

    // Cubic-bezier Y for curveDefaultSpatial at X=t (precomputed 128-entry LUT + lerp)
    function easeSpatial(t: real): real {
        if (t <= 0.0)
            return 0.0
        if (t >= 1.0)
            return 1.0
        const lut = _spatialLut
        const pos = t * 128
        const idx = pos | 0
        const frac = pos - idx
        return lut[idx] + frac * (lut[idx + 1] - lut[idx])
    }
}

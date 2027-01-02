pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations

// Audio frequency visualiser rendered on the GPU via ShaderEffect along any screen edge.
Item {
    id: root

    // Catalog tile preview: simulated bars at fixed tile size, never retains cava
    property bool preview: false
    // Edit-mode live preview: keeps visualiser awake and simulates bars while silent
    property bool editMode: false
    property string colorRole: MatusConfig.visualiser.color
    property string styleOverride: ""
    property string positionOverride: ""

    readonly property bool _simulating: root.preview || (root.editMode && MatusCavaService.isSilent)
    readonly property string _style: root.styleOverride !== "" ? root.styleOverride : MatusConfig.visualiser.style

    readonly property real frameInset: root.preview ? 0 : (MatusConfig.bar.mode === "connected" ? MatusConfig.bar.connectedFrameThickness : 0)
    readonly property var palette: Theming.visualiserPalette(root.colorRole)
    readonly property real fullscreenWidth: Window.window ? Window.window.width : Screen.width
    readonly property real fullscreenHeight: Window.window ? Window.window.height : Screen.height
    property bool sleeping: !MatusCavaService.active

    // Sound-driven cava hold
    property bool cavaRetained: false
    readonly property bool soundActive: !MatusCavaService.isSilent || (MatusMprisService.activePlayer && MatusMprisService.activePlayer.isPlaying)

    readonly property var _stylePalette: {
        const base = root.palette.colors[0]
        const tip = root.palette.colors[1]
        if (root._style === "bars_cap" || root._style === "bars" || root._style === "glow" || root._style === "wave_outlined") {
            let darkBase = Qt.darker(Theming.primaryContainer, 1.8)
            let midColor = Theming.primary
            let accent = Theming.tertiary
            if (root.colorRole === "secondary") {
                darkBase = Qt.darker(Theming.secondaryContainer, 1.8)
                midColor = Theming.secondary
                accent = Theming.tertiary
            } else if (root.colorRole === "tertiary") {
                darkBase = Qt.darker(Theming.tertiaryContainer, 1.8)
                midColor = Theming.tertiary
                accent = Theming.primary
            } else if (root.colorRole !== "primary") {
                darkBase = Qt.darker(base, 3.0)
                midColor = base
                accent = tip
            }
            if (root._style === "wave_outlined")
                return [darkBase, midColor, accent]
            return [darkBase, root._liftColor(midColor, 0.56, 0.62, 0.82), root._liftColor(accent, 0.62, 0.68, 0.86)]
        }
        return [base, tip, Theming.tertiary]
    }
    readonly property int _edge: {
        const pos = root.positionOverride !== "" ? root.positionOverride : (root.preview ? "bottom" : MatusConfig.visualiser.position)
        if (pos === "top")
            return 1
        if (pos === "left")
            return 2
        if (pos === "right")
            return 3
        return 0
    }

    // Lift muted palette colors so bars, mirror, and aurora always stay vivid
    function _liftColor(c: color, minSat: real, minLit: real, maxLit: real): color {
        const h = c.hslHue >= 0 ? c.hslHue : 0
        const s = Math.max(c.hslSaturation, minSat)
        const l = Math.min(Math.max(c.hslLightness, minLit), maxLit)
        return Qt.hsla(h, s, l, 1.0)
    }

    function syncRetain() {
        if (root.preview)
            return
        if (soundActive) {
            silenceTimer.stop()
            if (!cavaRetained) {
                cavaRetained = true
                MatusCavaService.retain()
            }
            return
        }

        if (cavaRetained && !silenceTimer.running)
            silenceTimer.restart()
    }

    function sleep() {
        if (root.preview || root.editMode)
            return
        fadeAnim.to = 0
        fadeAnim.restart()
    }

    function wake() {
        if (root.preview)
            return
        root.sleeping = false
        fadeAnim.to = 1
        fadeAnim.restart()
    }

    implicitWidth: root.preview ? 300 : (root.sleeping ? 0 : root.fullscreenWidth)
    implicitHeight: root.preview ? 140 : (root.sleeping ? 0 : root.fullscreenHeight)

    onSoundActiveChanged: root.syncRetain()

    onEditModeChanged: {
        if (root.editMode)
            root.wake()
        else if (!MatusCavaService.active)
            root.sleep()
    }

    Component.onCompleted: {
        if (root.preview || root.editMode)
            root.sleeping = false
        root.syncRetain()
        if (!root.preview && !root.editMode && !MatusCavaService.active)
            contentRoot.opacity = 0
    }

    Component.onDestruction: {
        if (root.cavaRetained)
            MatusCavaService.release()
    }

    Timer {
        id: silenceTimer

        interval: 7000
        onTriggered: {
            if (root.cavaRetained && !root.soundActive) {
                root.cavaRetained = false
                MatusCavaService.release()
            }
        }
    }

    Connections {
        function onActiveChanged() {
            if (MatusCavaService.active)
                root.wake()
            else
                root.sleep()
        }

        target: MatusCavaService
    }

    Item {
        id: contentRoot

        anchors.fill: parent
        opacity: 1

        MatusAnim {
            id: fadeAnim

            type: MatusAnim.SlowEffects
            target: contentRoot
            property: "opacity"

            onStopped: {
                if (contentRoot.opacity === 0)
                    root.sleeping = true
            }
        }

        // GPU visualiser content loader destroyed while sleeping to free GPU resources
        Loader {
            id: gpuLoader

            anchors.fill: parent
            active: !root.sleeping
            sourceComponent: gpuVisualiserComp
        }
    }

    Component {
        id: gpuVisualiserComp

        Item {
            id: gpuContent

            readonly property bool _isBarsCap: root._style === "bars_cap"
            readonly property bool _animated: root._style === "glow" || root._style === "bars" || root._isBarsCap || root._simulating

            // Cached bar count — only mutated when length actually changes to avoid
            // 60Hz QML property notifications on Canvas width & ShaderEffect barCount.
            property int _barCount: Math.max(1, MatusCavaService.effectiveBars)

            // Simulated spectrum for catalog previews (reused buffer, rebuilt only on bar-count change)
            property var _simData: []
            property real _simTime: 0
            property real _time: 0

            // Smoothed per-bar values, falling peaks (bars_cap), and beat energy
            property var _smoothData: []
            property var _peakData: []
            property real _prevBass: 0
            property real _beatEnergy: 0
            property bool _glowSettled: false
            property bool _pushedZero: false
            property var _packedBins: new Array(64)

            function _syncBarCount(n) {
                const clamped = Math.max(1, n)
                if (gpuContent._barCount !== clamped)
                    gpuContent._barCount = clamped
            }

            function _updateSmoothed(dtSec) {
                const bars = root._simulating ? gpuContent._simData : MatusCavaService.cavaData
                const n = bars.length
                if (_smoothData.length !== n) {
                    _smoothData = new Array(n)
                    _peakData = new Array(n)
                    for (let k = 0; k < n; k++) {
                        _smoothData[k] = 0
                        _peakData[k] = 0
                    }
                    _prevBass = 0
                }
                if (n === 0) {
                    _glowSettled = !root._simulating && MatusCavaService.isSilent && _beatEnergy === 0
                    return
                }
                _syncBarCount(n)
                const dtMs = Math.min(100, Math.max(0.5, dtSec * 1000))
                const isBars = root._style === "bars"
                const isBarsCap = gpuContent._isBarsCap
                const isGlow = root._style === "glow"
                const reactive = isBars || isBarsCap || isGlow
                // Daemon cava outputs stereo [L_high..L_low | R_low..R_high]; fold to mono [bass..treble] for centered/mirrored styles
                const foldMono = isBarsCap && !root._simulating && n >= 4
                const half = n >> 1
                const attackAlpha = 1 - Math.exp(-dtMs / 45)
                const decayAlpha = 1 - Math.exp(-dtMs / 210)
                const gain = MatusConfig.visualiser.gain

                let bassSum = 0
                const bassBins = n < 4 ? n : 4
                for (let i = 0; i < bassBins; i++) {
                    if (foldMono) {
                        const dist = Math.min(half - 1, i)
                        bassSum += 0.5 * (bars[half - 1 - dist] + bars[half + dist])
                    } else {
                        bassSum += bars[i]
                    }
                }
                bassSum /= bassBins
                if (reactive) {
                    const low = Math.min(1, bassSum * gain)
                    const rate = low > _beatEnergy ? 14 : 4
                    _beatEnergy += (low - _beatEnergy) * Math.min(1, dtSec * rate)
                } else {
                    const bassDelta = bassSum - _prevBass
                    _prevBass = bassSum
                    if (bassDelta > 0.08)
                        _beatEnergy = Math.max(_beatEnergy, Math.min(1, bassDelta * 3.2) * 0.5)
                    _beatEnergy *= Math.exp(-dtMs / 140)
                }
                if (_beatEnergy < 0.001)
                    _beatEnergy = 0
                shaderItem.beatEnergy = _beatEnergy

                let anyActive = _beatEnergy > 0
                for (let i = 0; i < n; i++) {
                    let sample = bars[i]
                    if (foldMono) {
                        const f = n > 1 ? i / (n - 1) : 0
                        const dist = Math.round(f * (half - 1))
                        sample = 0.5 * (bars[half - 1 - dist] + bars[half + dist])
                    }
                    const tilt = (isBars || isBarsCap) ? (1 + (i / n) * 0.65) : 1
                    const raw = sample * gain * tilt
                    const clamped = raw <= 0 ? 0 : raw >= 1 ? 1 : raw
                    const target = reactive ? clamped : Math.pow(clamped, 0.92)
                    const diff = target - _smoothData[i]
                    const alpha = diff > 0 ? attackAlpha : decayAlpha
                    if (Math.abs(diff) > 0.0005)
                        _smoothData[i] += diff * alpha
                    else
                        _smoothData[i] = target

                    if (isBarsCap) {
                        // Arctic Spectrum.qml peak fall: smooth continuous decay with no hold freeze
                        _peakData[i] = Math.max(_smoothData[i], _peakData[i] - dtSec * 0.38)
                        if (_peakData[i] > 0.0005)
                            anyActive = true
                    }
                    if (_smoothData[i] > 0.0005)
                        anyActive = true
                }
                // Fill sub-bass dip so the low end reads as a solid hill
                if ((isBars || isBarsCap) && n > 4) {
                    for (let i = 3; i >= 0; i--)
                        _smoothData[i] = Math.max(_smoothData[i], _smoothData[i + 1] * 0.96)
                }
                _glowSettled = !root._simulating && MatusCavaService.isSilent && !anyActive
            }

            function _genSimData() {
                const wanted = Math.max(1, MatusCavaService.effectiveBars)
                if (gpuContent._simData.length !== wanted) {
                    gpuContent._simData = new Array(wanted)
                    for (let i = 0; i < wanted; i++)
                        gpuContent._simData[i] = 0
                }
                const t = gpuContent._simTime
                const n = gpuContent._simData.length
                for (let i = 0; i < n; i++) {
                    const f = i / n
                    const v = 0.42 + 0.30 * Math.sin(t * 2.1 + i * 0.55) * Math.sin(t * 0.9 + f * 6.0) + 0.16 * Math.sin(t * 5.3 + i * 1.7)
                    gpuContent._simData[i] = Math.max(0.05, Math.min(1, v * (1.05 - f * 0.55)))
                }
            }

            function _pushBins() {
                const bars = gpuContent._animated ? gpuContent._smoothData : MatusCavaService.cavaData
                const peaks = gpuContent._isBarsCap ? gpuContent._peakData : null
                const n = bars.length
                const gain = gpuContent._animated ? 1.0 : MatusConfig.visualiser.gain
                const out = gpuContent._packedBins
                let peak = 0

                if (n === 0 || (!root._simulating && MatusCavaService.isSilent && !gpuContent._animated)) {
                    if (gpuContent._pushedZero)
                        return
                    for (let i = 0; i < 64; i++)
                        out[i] = 0
                    gpuContent._pushedZero = true
                    shaderItem.maxLevel = 0
                    shaderItem.barCount = Math.min(64, gpuContent._barCount)
                    shaderItem.setBins(out)
                    return
                }

                gpuContent._pushedZero = false
                const count = Math.min(64, n)
                const scale = n > 64 ? (n / 64) : 1
                for (let i = 0; i < count; i++) {
                    const srcIdx = n > 64 ? Math.min(n - 1, Math.floor(i * scale)) : i
                    const b = bars[srcIdx] * gain
                    const clamped = b <= 0 ? 0 : b >= 1 ? 1 : b
                    if (clamped > peak)
                        peak = clamped
                    if (peaks !== null) {
                        // Pack quantized level in integer part (0..255) and falling peak cap in fractional part (0..0.5).
                        const pv = srcIdx < peaks.length ? (peaks[srcIdx] <= 0 ? 0 : peaks[srcIdx] >= 1 ? 1 : peaks[srcIdx]) : 0
                        out[i] = Math.floor(clamped * 255 + 0.5) + pv * 0.5
                    } else {
                        out[i] = clamped
                    }
                }
                for (let i = count; i < 64; i++)
                    out[i] = 0
                shaderItem.maxLevel = peak
                shaderItem.barCount = count
                shaderItem.setBins(out)
            }

            anchors.fill: parent

            Component.onCompleted: gpuContent._pushBins()

            Connections {
                function on_SimulatingChanged() {
                    for (let i = 0; i < gpuContent._peakData.length; i++)
                        gpuContent._peakData[i] = 0
                }

                target: root
            }

            Connections {
                function onCavaDataChanged() {
                    if (!root.visible)
                        return
                    const len = MatusCavaService.cavaData.length
                    if (len > 0)
                        gpuContent._syncBarCount(len)
                    if (gpuContent._animated) {
                        gpuContent._glowSettled = false
                        return
                    }
                    if (MatusCavaService.isSilent && gpuContent._pushedZero)
                        return
                    gpuContent._pushBins()
                }

                function onIsSilentChanged() {
                    if (gpuContent._animated && !MatusCavaService.isSilent)
                        gpuContent._glowSettled = false
                }

                target: MatusCavaService
            }

            // Time driver for the animated glow style (and catalog previews,
            // which animate simulated bars); pauses when settled to silence or hidden.
            FrameAnimation {
                id: timeDriver

                property real _accum: 0

                running: root.visible && (root._simulating || (gpuContent._animated && !gpuContent._glowSettled))
                onTriggered: {
                    _accum += frameTime
                    gpuContent._time += frameTime
                    if (root._simulating)
                        gpuContent._simTime += frameTime
                    const minStep = 1.0 / Math.max(15, Math.min(60, MatusConfig.visualiser.fps))
                    if (_accum >= minStep) {
                        if (root._simulating)
                            gpuContent._genSimData()
                        gpuContent._updateSmoothed(_accum)
                        gpuContent._pushBins()
                        _accum = 0
                    }
                }
            }

            ShaderEffect {
                id: shaderItem

                readonly property string _style: root._style
                readonly property bool _vertical: root._edge >= 2
                readonly property real _fullDepth: _vertical ? gpuContent.width : gpuContent.height
                readonly property real _targetDrawDepth: {
                    const avail = Math.max(1, _fullDepth - root.frameInset)
                    if (_style === "bars")
                        return root.preview ? avail * 0.85 : Math.min(avail * 0.30, 260)
                    if (_style === "bars_cap")
                        return root.preview ? avail * 0.92 : Math.min(avail * 0.30, 260)
                    if (_style === "wave" || _style === "wave_outlined")
                        return root.preview ? avail * 0.8 : Math.min(avail * 0.30, 260)
                    return avail * 0.8
                }
                // Shrink non-glow quad to the maximum reachable edge band (+6px AA margin)
                // while scaling amplitudeScale so drawDepth stays pixel-identical.
                readonly property real _bandDepth: _style === "glow" ? _fullDepth : Math.min(_fullDepth, Math.ceil(root.frameInset + _targetDrawDepth + 6))

                property real itemWidth: width
                property real itemHeight: height
                // 16 vec4 uniforms carrying 4 packed cava bins each (64 bins max).
                property vector4d b0: Qt.vector4d(0, 0, 0, 0)
                property vector4d b1: Qt.vector4d(0, 0, 0, 0)
                property vector4d b2: Qt.vector4d(0, 0, 0, 0)
                property vector4d b3: Qt.vector4d(0, 0, 0, 0)
                property vector4d b4: Qt.vector4d(0, 0, 0, 0)
                property vector4d b5: Qt.vector4d(0, 0, 0, 0)
                property vector4d b6: Qt.vector4d(0, 0, 0, 0)
                property vector4d b7: Qt.vector4d(0, 0, 0, 0)
                property vector4d b8: Qt.vector4d(0, 0, 0, 0)
                property vector4d b9: Qt.vector4d(0, 0, 0, 0)
                property vector4d b10: Qt.vector4d(0, 0, 0, 0)
                property vector4d b11: Qt.vector4d(0, 0, 0, 0)
                property vector4d b12: Qt.vector4d(0, 0, 0, 0)
                property vector4d b13: Qt.vector4d(0, 0, 0, 0)
                property vector4d b14: Qt.vector4d(0, 0, 0, 0)
                property vector4d b15: Qt.vector4d(0, 0, 0, 0)
                property int barCount: gpuContent._barCount
                property int styleMode: _style === "wave" ? 2 : (_style === "wave_outlined" || _style === "bars_cap") ? 1 : 0
                property int edge: root._edge
                property real inset: root.frameInset
                property real time: gpuContent._time
                property real amplitudeScale: _style === "glow" ? 0.8 : _targetDrawDepth / Math.max(1, _bandDepth - root.frameInset)
                property real rounding: MatusConfig.visualiser.rounding * Theming.radiusMultiplier
                property real spacing: MatusConfig.visualiser.spacing * Theming.spacingMultiplier
                property real maxLevel: 0
                property real waveGlow: MatusConfig.visualiser.waveGlow ? 1.0 : 0.0
                property color colorMain: Theming.withAlpha(root._stylePalette[0], (_style === "bars" || _style === "bars_cap") ? 1.0 : 0.7)
                property color colorAlt: Theming.withAlpha(root._stylePalette[1], (_style === "bars" || _style === "bars_cap") ? 1.0 : 0.7)
                property color colorAccent: Theming.withAlpha(_style === "glow" ? root._liftColor(root._stylePalette[2], 0.72, 0.48, 0.64) : root._stylePalette[2], 1.0)
                property real beatEnergy: 0
                property real brightness: MatusConfig.visualiser.brightness
                // Glow uniforms use deeper, more saturated tones so northern lights stay vivid instead of washing white
                property color colorPrimary: Theming.withAlpha(root._stylePalette[0], 0.88)
                property color colorSecondary: Theming.withAlpha(root._liftColor(root._stylePalette[1], 0.72, 0.48, 0.62), 0.92)

                function setBins(a) {
                    b0 = Qt.vector4d(a[0], a[1], a[2], a[3])
                    b1 = Qt.vector4d(a[4], a[5], a[6], a[7])
                    b2 = Qt.vector4d(a[8], a[9], a[10], a[11])
                    b3 = Qt.vector4d(a[12], a[13], a[14], a[15])
                    b4 = Qt.vector4d(a[16], a[17], a[18], a[19])
                    b5 = Qt.vector4d(a[20], a[21], a[22], a[23])
                    b6 = Qt.vector4d(a[24], a[25], a[26], a[27])
                    b7 = Qt.vector4d(a[28], a[29], a[30], a[31])
                    b8 = Qt.vector4d(a[32], a[33], a[34], a[35])
                    b9 = Qt.vector4d(a[36], a[37], a[38], a[39])
                    b10 = Qt.vector4d(a[40], a[41], a[42], a[43])
                    b11 = Qt.vector4d(a[44], a[45], a[46], a[47])
                    b12 = Qt.vector4d(a[48], a[49], a[50], a[51])
                    b13 = Qt.vector4d(a[52], a[53], a[54], a[55])
                    b14 = Qt.vector4d(a[56], a[57], a[58], a[59])
                    b15 = Qt.vector4d(a[60], a[61], a[62], a[63])
                }

                x: root._edge === 3 ? gpuContent.width - width : 0
                y: root._edge === 0 ? gpuContent.height - height : 0
                width: _vertical ? _bandDepth : gpuContent.width
                height: _vertical ? gpuContent.height : _bandDepth
                blending: true
                fragmentShader: {
                    if (_style === "glow")
                        return Qt.resolvedUrl("../../../../Shaders/qsb/cava_glow.frag.qsb")
                    if (_style === "bars" || _style === "bars_cap")
                        return Qt.resolvedUrl("../../../../Shaders/qsb/cava_bars.frag.qsb")
                    return Qt.resolvedUrl("../../../../Shaders/qsb/cava_wave.frag.qsb")
                }

                onStatusChanged: {
                    if (status === ShaderEffect.Error)
                        MatusLogger.error("Cav", "Shader error: " + log)
                }
            }
        }
    }
}

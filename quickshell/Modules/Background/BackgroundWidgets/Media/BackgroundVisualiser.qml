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

    property bool sleeping: !MatusCavaService.active

    // Sound-driven cava hold
    property bool cavaRetained: false
    readonly property bool soundActive: !MatusCavaService.isSilent || (MatusMprisService.activePlayer && MatusMprisService.activePlayer.isPlaying)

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

            readonly property bool _animated: root._style === "glow" || root._style === "bars" || root._simulating

            // Cached bar count — only mutated when length actually changes to avoid
            // 60Hz QML property notifications on Canvas width & ShaderEffect barCount.
            property int _barCount: Math.max(1, MatusCavaService.effectiveBars)

            // Simulated spectrum for catalog previews (reused buffer, rebuilt only on bar-count change)
            property var _simData: []
            property real _simTime: 0

            // Smoothed per-bar values + beat energy for the animated style
            // (attack 45ms, decay 220ms, gamma 0.92, sub-bass transient beat
            // detection at 0.5 reactivity)
            property var _smoothData: []
            property real _prevBass: 0
            property real _beatEnergy: 0
            property bool _glowSettled: false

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
                    for (let k = 0; k < n; k++)
                        _smoothData[k] = 0
                    _prevBass = 0
                }
                if (n === 0) {
                    _glowSettled = !root._simulating && MatusCavaService.isSilent && _beatEnergy === 0
                    return
                }
                _syncBarCount(n)
                const dtMs = Math.min(100, Math.max(0.5, dtSec * 1000))
                const isBars = root._style === "bars"
                const attackAlpha = 1 - Math.exp(-dtMs / (isBars ? 45 : 15))
                const decayAlpha = 1 - Math.exp(-dtMs / (isBars ? 210 : 73.3))
                const gain = MatusConfig.visualiser.gain

                let bassSum = 0
                const bassBins = n < 4 ? n : 4
                for (let i = 0; i < bassBins; i++)
                    bassSum += bars[i]
                bassSum /= bassBins
                if (isBars) {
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
                    const tilt = isBars ? (1 + (i / n) * 0.65) : 1
                    const raw = bars[i] * gain * tilt
                    const clamped = raw <= 0 ? 0 : raw >= 1 ? 1 : raw
                    const target = isBars ? clamped : Math.pow(clamped, 0.92)
                    const diff = target - _smoothData[i]
                    const alpha = diff > 0 ? attackAlpha : decayAlpha
                    if (Math.abs(diff) > 0.0005)
                        _smoothData[i] += diff * alpha
                    else
                        _smoothData[i] = target
                    if (_smoothData[i] > 0.0005)
                        anyActive = true
                }
                // Fill sub-bass dip so the low end reads as a solid hill
                if (isBars && n > 4) {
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

            anchors.fill: parent

            Canvas {
                id: dataCanvas

                readonly property var greys: {
                    const arr = new Array(256)
                    for (let i = 0; i < 256; i++) {
                        const c = i / 255
                        arr[i] = Qt.rgba(c, c, c, 1)
                    }
                    return arr
                }
                property bool paintedZero: false

                width: gpuContent._barCount
                height: 1
                visible: false

                renderTarget: Canvas.Image
                renderStrategy: Canvas.Cooperative

                onPaint: {
                    const ctx = getContext("2d")
                    const bars = gpuContent._animated ? gpuContent._smoothData : MatusCavaService.cavaData
                    const n = bars.length
                    const g = dataCanvas.greys
                    const gain = gpuContent._animated ? 1.0 : MatusConfig.visualiser.gain
                    const w = Math.max(1, width)
                    let peak = 0

                    if (n === 0 || (!root._simulating && MatusCavaService.isSilent && !gpuContent._animated)) {
                        ctx.fillStyle = g[0]
                        ctx.fillRect(0, 0, w, 1)
                        dataCanvas.paintedZero = true
                    } else {
                        dataCanvas.paintedZero = false
                        let lastV = -1
                        const count = n < w ? n : w
                        for (let i = 0; i < count; i++) {
                            const b = bars[i] * gain
                            const clamped = b <= 0 ? 0 : b >= 1 ? 1 : b
                            if (clamped > peak)
                                peak = clamped
                            const v = (clamped * 255) | 0
                            if (v !== lastV) {
                                ctx.fillStyle = g[v]
                                lastV = v
                            }
                            ctx.fillRect(i, 0, 1, 1)
                        }
                    }
                    shaderItem.maxLevel = peak
                    dataTexSource.scheduleUpdate()
                }

                Component.onCompleted: requestPaint()

                Connections {
                    function onCavaDataChanged() {
                        const len = MatusCavaService.cavaData.length
                        if (len > 0)
                            gpuContent._syncBarCount(len)
                        if (gpuContent._animated) {
                            gpuContent._glowSettled = false
                            return
                        }
                        if (MatusCavaService.isSilent && dataCanvas.paintedZero)
                            return
                        dataCanvas.requestPaint()
                    }

                    function onIsSilentChanged() {
                        if (gpuContent._animated && !MatusCavaService.isSilent)
                            gpuContent._glowSettled = false
                    }

                    target: MatusCavaService
                }
            }

            ShaderEffectSource {
                id: dataTexSource

                sourceItem: dataCanvas
                hideSource: true
                smooth: false
                live: false
            }

            // Time driver for the animated glow style (and catalog previews,
            // which animate simulated bars); pauses when settled to silence or hidden.
            FrameAnimation {
                id: timeDriver

                property real _accum: 0

                running: root.visible && (root._simulating || ((shaderItem._style === "glow" || shaderItem._style === "bars") && !gpuContent._glowSettled))
                onTriggered: {
                    _accum += frameTime
                    if (root._simulating)
                        gpuContent._simTime += frameTime
                    const minStep = 1.0 / Math.max(15, MatusConfig.visualiser.fps)
                    if (_accum >= minStep) {
                        if (root._simulating)
                            gpuContent._genSimData()
                        gpuContent._updateSmoothed(_accum)
                        dataCanvas.requestPaint()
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
                    return avail * 0.8
                }
                // Shrink non-glow quad to the maximum reachable edge band (+6px AA margin)
                // while scaling amplitudeScale so drawDepth stays pixel-identical.
                readonly property real _bandDepth: _style === "glow" ? _fullDepth : Math.min(_fullDepth, Math.ceil(root.frameInset + _targetDrawDepth + 6))

                property variant dataTex: dataTexSource
                property real itemWidth: width
                property real itemHeight: height
                property int barCount: gpuContent._barCount
                property int styleMode: _style === "wave_outlined" ? 1 : _style === "wave" ? 2 : 0
                property int edge: root._edge
                property real inset: root.frameInset
                property real amplitudeScale: _style === "glow" ? 0.8 : _targetDrawDepth / Math.max(1, _bandDepth - root.frameInset)
                property real rounding: MatusConfig.visualiser.rounding * Theming.radiusMultiplier
                property real spacing: MatusConfig.visualiser.spacing * Theming.spacingMultiplier
                property real maxLevel: 0
                property color colorMain: Theming.withAlpha(root.palette.colors[0], _style === "bars" ? 1.0 : 0.7)
                property color colorAlt: Theming.withAlpha(root.palette.colors[1], _style === "bars" ? 1.0 : 0.7)
                property real beatEnergy: 0
                property real brightness: MatusConfig.visualiser.brightness
                // Glow uniforms carry 0.75 alpha (vs cava_wave.frag's 0.7) for stronger ambient bloom; names must match each shader's uniform block
                property color colorPrimary: Theming.withAlpha(root.palette.colors[0], 0.75)
                property color colorSecondary: Theming.withAlpha(root.palette.colors[1], 0.75)

                x: root._edge === 3 ? gpuContent.width - width : 0
                y: root._edge === 0 ? gpuContent.height - height : 0
                width: _vertical ? _bandDepth : gpuContent.width
                height: _vertical ? gpuContent.height : _bandDepth
                blending: true
                fragmentShader: Qt.resolvedUrl(_style === "glow" ? "../../../../Shaders/qsb/cava_glow.frag.qsb" : (_style === "bars" ? "../../../../Shaders/qsb/cava_bars.frag.qsb" : "../../../../Shaders/qsb/cava_wave.frag.qsb"))

                onStatusChanged: {
                    if (status === ShaderEffect.Error)
                        MatusLogger.error("Cav", "Shader error: " + log)
                }
            }
        }
    }
}

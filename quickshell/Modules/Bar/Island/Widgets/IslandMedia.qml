pragma ComponentBehavior: Bound

import "../../Popout/Dashboard/Music/LyricsLayout.js" as LyricsModel
import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Bar.Components
import qs.Modules.Bar.Popout.Dashboard.Music as Music

RowLayout {
    id: root

    property bool active: false

    readonly property var activePlayer: MatusMprisService.activePlayer
    readonly property string mediaTitle: activePlayer ? (activePlayer.trackTitle || "Playing") : ""

    readonly property bool lyricsEnabled: MatusConfig.bar.island.mediaLyrics
    readonly property bool hasLyrics: MatusLyricsService.state === "ready" && MatusLyricsService.synced && MatusLyricsService.lines.length > 0
    readonly property bool activeIndexValid: MatusLyricsService.activeIndex >= 0 && MatusLyricsService.activeIndex < MatusLyricsService.lines.length
    readonly property bool lyricActive: lyricsEnabled && !showingTitleFirst && hasLyrics && activeIndexValid

    property bool showingTitleFirst: false

    readonly property real maxLyricWidth: Math.round(650 * Theming.paddingMultiplier)
    readonly property string fontKey: leadMeasure.lineHeight + "/" + Theming.fontFamily + "/" + Theming.fontSizeSmall + "/" + Theming.fontWeightMedium
    property real currentLineWidth: Math.round(160 * Theming.paddingMultiplier)
    property string pagedKey: ""
    property string pageKey: ""
    property var pages: []
    property bool snapping: false
    property real shift: 0
    property real now: 0

    readonly property real _sweepClock: root.now >= 0 ? root.now + LyricsModel.metrics.sweepLookahead : root.now

    function showTitleFirst() {
        showingTitleFirst = true
        titleTimer.restart()
        clearLine()
    }

    function _mixColor(c1: color, c2: color, t: real): color {
        const k = Math.max(0, Math.min(1, t))
        return Qt.rgba(c1.r + (c2.r - c1.r) * k, c1.g + (c2.g - c1.g) * k, c1.b + (c2.b - c1.b) * k, c1.a + (c2.a - c1.a) * k)
    }

    function _accentFor(part): color {
        if (!part)
            return Theming.primary
        if (part.chorus)
            return Theming.tertiary
        const accents = [Theming.primary, Theming.secondary, Theming.tertiary]
        return accents[(part.voiceIndex || 0) % accents.length]
    }

    function _buildPages(part, isBg: bool) {
        const measure = isBg ? bgMeasure : leadMeasure
        const text = (part.x || "").replace(/\s*\n\s*/g, " ")
        const spans = LyricsModel.cueSpans(part)
        const rows = LyricsModel.layoutRows(text, spans, root.maxLyricWidth, s => measure.advanceWidth(s))
        const hasTimed = spans.length > 0
        return rows.map((row, idx) => {
            let startT = part.t
            let endT = part.e
            if (row.segments && row.segments.length > 0) {
                startT = row.segments[0].t
                let maxE = startT
                for (let i = 0; i < row.segments.length; i++) {
                    if (Number.isFinite(row.segments[i].e))
                        maxE = Math.max(maxE, row.segments[i].e)
                }
                endT = maxE
            }
            return {
                index: idx,
                text: row.text,
                width: Math.ceil(row.width) + 2,
                words: row.words,
                timed: hasTimed && row.segments && row.segments.length > 0,
                t: startT,
                e: endT
            }
        })
    }

    function place() {
        if (!root.visible || !root.lyricActive)
            return
        root.now = MatusLyricsService.shownTime()

        const lines = MatusLyricsService.lines
        const idx = MatusLyricsService.activeIndex
        if (idx < 0 || idx >= lines.length) {
            clearLine()
            return
        }

        const parts = lines[idx]?.parts ?? []
        const at = root.now

        // Prioritize actively singing vocal part, then lead vocal, then first part
        const next = parts.find(c => !c.background && at >= c.t && at < c.e) ?? parts.find(c => at >= c.t && at < c.e) ?? parts.find(c => !c.background) ?? parts[0] ?? null

        if (!next) {
            clearLine()
            return
        }

        const isBg = next.background === true
        const key = idx + "/" + next.t + "/" + (next.voice || "") + "/" + (isBg ? "bg" : "lead")
        const paged = key + "/" + Math.round(root.maxLyricWidth) + "/" + root.fontKey
        if (paged !== pagedKey) {
            pagedKey = paged
            pages = _buildPages(next, isBg)
        }

        if (!pages || pages.length === 0) {
            clearLine()
            return
        }

        let pageIndex = 0
        for (let i = 0; i < pages.length; i++) {
            if (pages[i].t <= at)
                pageIndex = i
        }
        const page = pages[pageIndex]
        const accent = _accentFor(next)
        turnTo(key + "/" + page.index, page, accent, isBg)

        nextPage.stop()
        if (pageIndex < pages.length - 1 && root.active && MatusLyricsService.playing && MatusLyricsService.rate > 0) {
            const boundary = pages[pageIndex + 1].t
            if (Number.isFinite(boundary) && boundary > at) {
                nextPage.interval = Math.max(1, Math.min(2147483647, (boundary - at) * 1000 / MatusLyricsService.rate))
                nextPage.start()
            }
        }
    }

    function turnTo(key: string, page, accent: color, isBg: bool) {
        const targetWidth = Math.min(root.maxLyricWidth, Math.max(Math.round(48 * Theming.paddingMultiplier), page.width))
        root.currentLineWidth = targetWidth
        if (key === pageKey) {
            currentFace.accentColor = accent
            return
        }
        pageKey = key
        slide.stop()

        const animate = root.active && currentFace.text !== ""
        outgoingFace.text = animate ? currentFace.text : ""
        outgoingFace.words = animate ? currentFace.words : []
        outgoingFace.timed = currentFace.timed
        outgoingFace.accentColor = currentFace.accentColor
        outgoingFace.isBackgroundVocal = currentFace.isBackgroundVocal
        outgoingFace.frozenClock = root._sweepClock

        snap(page, accent, isBg)
        shift = animate ? 1 : 0
        if (animate)
            slide.start()
    }

    function snap(page, accent: color, isBg: bool) {
        snapping = true
        currentFace.text = page ? page.text : ""
        currentFace.words = page ? page.words : []
        currentFace.timed = page ? page.timed : false
        currentFace.accentColor = accent
        currentFace.isBackgroundVocal = isBg
        snapping = false
    }

    function clearLine() {
        nextPage.stop()
        slide.stop()
        pagedKey = ""
        pageKey = ""
        pages = []
        outgoingFace.text = ""
        outgoingFace.words = []
        snap(null, Theming.primary, false)
        shift = 0
    }

    spacing: Theming.spacing
    onActiveChanged: {
        cavaBars.syncRetain()
        root.place()
    }
    onMediaTitleChanged: {
        if (root.mediaTitle !== "" && root.mediaTitle !== "Playing")
            showTitleFirst()
    }
    onActivePlayerChanged: {
        if (root.mediaTitle !== "" && root.mediaTitle !== "Playing")
            showTitleFirst()
    }
    onLyricActiveChanged: {
        if (root.lyricActive)
            root.place()
        else
            root.clearLine()
    }
    onVisibleChanged: place()

    Component.onCompleted: root.place()

    // Delay timer to display media title for 2s only when new media starts playing
    Timer {
        id: titleTimer

        interval: 2000
        onTriggered: {
            root.showingTitleFirst = false
            root.place()
        }
    }

    // Timer to advance multi-page lines once the next page's timestamp arrives
    Timer {
        id: nextPage

        onTriggered: root.place()
    }

    // Smooth per-word sweep clock, active strictly while playing and visible
    FrameAnimation {
        id: clock

        running: root.active && root.visible && root.lyricActive && MatusLyricsService.playing && MatusLyricsService.rate > 0
        onTriggered: root.now = MatusLyricsService.shownTime()
        onRunningChanged: root.now = MatusLyricsService.shownTime()
    }

    // Slide transition between outgoing and incoming lyric lines / pages
    NumberAnimation {
        id: slide

        target: root
        property: "shift"
        to: 0
        duration: MatusMotion.durationMedium2
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveEmphasizedDecel
        onFinished: {
            outgoingFace.text = ""
            outgoingFace.words = []
        }
    }

    // Font probes matching MatusText variable axes for exact word width measurement
    Music.LyricsLineMeasure {
        id: leadMeasure

        size: Theming.fontSizeSmall
        weight: MatusText.Weight.Medium
    }

    Music.LyricsLineMeasure {
        id: bgMeasure

        size: Theming.fontSizeSmall
        weight: MatusText.Weight.Regular
        italic: true
    }

    Connections {
        function onIsPlayingChanged() {
            root.place()
        }

        target: root.activePlayer
        ignoreUnknownSignals: true
    }

    Connections {
        function onWordRevisionChanged() {
            root.place()
        }

        function onActiveIndexChanged() {
            root.place()
        }

        function onStateChanged() {
            root.place()
        }

        function onSyncedChanged() {
            root.place()
        }

        function onRepositionRequested() {
            root.place()
        }

        target: MatusLyricsService
    }

    // Album art (rounded-rect crop, music_note placeholder)
    MatusMaskedImage {
        source: root.activePlayer ? root.activePlayer.trackArtUrl : ""
        sourceSize: Qt.size(width, height)
        cache: false
        Layout.preferredWidth: Math.round(30 * Theming.paddingMultiplier)
        Layout.preferredHeight: Math.round(20 * Theming.paddingMultiplier)
        radius: Theming.radiusSm
        color: Theming.surfaceVariant
        fallbackIcon: "music_note"
        fallbackIconColor: Theming.primary
        fallbackIconSize: Math.round(width * 0.46)
        Layout.alignment: Qt.AlignVCenter
    }

    // Title display when lyrics are inactive / title is showing
    MatusText {
        visible: !root.lyricActive
        text: root.mediaTitle
        color: Theming.surfaceOn
        size: Theming.fontSizeSmall
        weight: MatusText.Weight.Medium
        elide: Text.ElideRight
        Layout.alignment: Qt.AlignVCenter
        Layout.maximumWidth: Math.round(160 * Theming.paddingMultiplier)
    }

    // Animated lyric presentation container with headroom for word lift and pop
    Item {
        id: lyricContainer

        visible: root.lyricActive
        clip: true
        Layout.preferredWidth: Math.min(root.maxLyricWidth, Math.max(Math.round(48 * Theming.paddingMultiplier), root.currentLineWidth))
        Layout.preferredHeight: Math.min(Theming.islandHeight, Math.round(28 * Theming.paddingMultiplier))
        Layout.alignment: Qt.AlignVCenter

        Face {
            id: outgoingFace

            isCurrent: false
            y: (root.shift - 1) * height
            opacity: root.shift
            visible: text !== ""
        }

        Face {
            id: currentFace

            isCurrent: true
            y: root.shift * height
            opacity: 1 - root.shift
        }
    }

    // Mini frequency visualiser beside the track title. Cava hold is sound-driven for 5 seconds
    MatusCavaBars {
        id: cavaBars

        property bool retained: false

        readonly property bool soundActive: root.active && (!MatusCavaService.isSilent || (root.activePlayer && root.activePlayer.isPlaying))

        function syncRetain() {
            if (soundActive) {
                silenceTimer.stop()
                if (!retained) {
                    retained = true
                    MatusCavaService.retain()
                }
                return
            }

            if (retained && !silenceTimer.running)
                silenceTimer.restart()
        }

        visible: root.active
        barCount: 5
        maxBarHeight: Math.round(16 * Theming.paddingMultiplier)
        Layout.alignment: Qt.AlignVCenter

        onSoundActiveChanged: syncRetain()
        Component.onCompleted: syncRetain()
        Component.onDestruction: if (retained)
            MatusCavaService.release()

        Timer {
            id: silenceTimer

            interval: 5000
            onTriggered: {
                if (cavaBars.retained && !cavaBars.soundActive) {
                    cavaBars.retained = false
                    MatusCavaService.release()
                }
            }
        }
    }

    // Per-word lyric face with spatial word lift, scale pop, and glowing GLSL sweep
    component Face: Item {
        id: face

        property string text: ""
        property var words: []
        property bool timed: false
        property bool isCurrent: true
        property real frozenClock: -1
        property color accentColor: Theming.primary
        property bool isBackgroundVocal: false

        readonly property bool rtl: LyricsModel.isRtl(face.text)
        readonly property real sweepClock: face.isCurrent ? root._sweepClock : face.frozenClock
        readonly property color fillColor: face.isBackgroundVocal ? Theming.withAlpha(face.accentColor, 0.85) : face.accentColor
        readonly property color unsungColor: Theming.withAlpha(face.accentColor, face.isBackgroundVocal ? 0.28 : LyricsModel.metrics.sweepRestAlpha)
        readonly property color glowColor: root._mixColor(face.accentColor, Theming.surfaceOn, 0.35)

        readonly property bool _useLineShader: root.visible && face.isCurrent && face.timed && face.words.length > 0
        readonly property real _lineProgress: {
            if (!face._useLineShader)
                return 0.0
            const hostW = Math.max(1, sweepHost.width)
            const count = wordRepeater.count
            if (count === 0)
                return 0.0
            const clk = face.sweepClock
            if (clk < 0)
                return 0.0
            let lastEnd = 0
            for (let i = 0; i < count; i++) {
                const it = wordRepeater.itemAt(i)
                if (!it)
                    continue
                const p = LyricsModel.wordProgress(face.words[i], clk)
                const localStart = face.rtl ? (hostW - (wordRow.x + it.x + it.width)) : (wordRow.x + it.x)
                const localEnd = localStart + Math.max(0, it.width - (face.words[i].trailingGap ?? 0))
                if (p < 0.998)
                    return Math.max(0, Math.min(1, (localStart + (localEnd - localStart) * p) / hostW))
                lastEnd = localEnd
            }
            return Math.max(0, Math.min(1, lastEnd / hostW))
        }

        width: parent ? parent.width : 0
        height: parent ? parent.height : 0
        Accessible.name: face.text

        // Single fixed-size layer for the entire active line avoids per-word FBO create/destroy churn.
        Item {
            id: sweepHost

            x: face.rtl ? (face.width - width) : 0
            width: root.maxLyricWidth
            height: face.height

            layer.enabled: face._useLineShader && width > 0 && height > 0
            layer.smooth: true
            layer.effect: ShaderEffect {
                property var source: null
                property real progress: face._lineProgress
                property real feather: Math.max(0.02, Math.min(0.12, 12.0 / Math.max(24.0, sweepHost.width)))
                property real glowBoost: face.isBackgroundVocal ? 0.28 : 0.55
                property real rtl: face.rtl ? 1 : 0
                property color activeColor: face.fillColor
                property color unsungColor: face.unsungColor
                property color glowColor: face.glowColor

                blending: true
                fragmentShader: Qt.resolvedUrl("../../../../Shaders/qsb/karaoke_word.frag.qsb")
            }

            Row {
                id: wordRow

                anchors.verticalCenter: parent.verticalCenter
                anchors.left: face.rtl ? undefined : parent.left
                anchors.right: face.rtl ? parent.right : undefined
                layoutDirection: face.rtl ? Qt.RightToLeft : Qt.LeftToRight
                spacing: 0

                Repeater {
                    id: wordRepeater

                    model: face.words

                    Item {
                        id: wordItem

                        required property var modelData

                        readonly property real _progress: {
                            if (!face.timed)
                                return 1.0
                            if (face.sweepClock < 0)
                                return 0.0
                            return LyricsModel.wordProgress(modelData, face.sweepClock)
                        }
                        readonly property bool _isSweeping: root.visible && face.isCurrent && face.timed && _progress > 0.002 && _progress < 0.998

                        width: wordText.implicitWidth + (modelData.trailingGap ?? 0)
                        height: face.height

                        MatusText {
                            id: wordText

                            x: face.rtl ? (wordItem.modelData.trailingGap ?? 0) : 0
                            y: {
                                if (face.isBackgroundVocal || root.snapping)
                                    return 0
                                if (wordItem._progress <= 0.002)
                                    return 0
                                if (wordItem._progress < 0.998)
                                    return -2.2 * Theming.paddingMultiplier
                                return -0.6 * Theming.paddingMultiplier
                            }
                            scale: (!face.isBackgroundVocal && wordItem._isSweeping && !root.snapping) ? 1.04 : 1.0
                            transformOrigin: Item.Center
                            height: face.height
                            text: wordItem.modelData.text
                            size: Theming.fontSizeSmall
                            weight: face.isBackgroundVocal ? MatusText.Weight.Regular : MatusText.Weight.Medium
                            font.italic: face.isBackgroundVocal
                            renderType: Text.QtRendering
                            verticalAlignment: Text.AlignVCenter
                            color: face._useLineShader ? "white" : (wordItem._progress >= 0.998 ? face.fillColor : face.unsungColor)
                            wrapMode: Text.NoWrap
                            Accessible.ignored: true

                            Behavior on y {
                                enabled: face.isCurrent && !root.snapping

                                MatusAnim {
                                    type: MatusAnim.FastSpatial
                                }
                            }

                            Behavior on scale {
                                enabled: face.isCurrent && !root.snapping

                                MatusAnim {
                                    type: MatusAnim.FastSpatial
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

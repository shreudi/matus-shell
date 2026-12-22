pragma ComponentBehavior: Bound

import "../../Popout/Dashboard/Music/LyricsLayout.js" as LyricsModel
import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Bar.Components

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
    readonly property string fontKey: measure.font.family + "/" + measure.font.pixelSize + "/" + measure.font.weight
    property real currentLineWidth: Math.round(160 * Theming.paddingMultiplier)
    property string pagedKey: ""
    property string pageKey: ""
    property var pages: []
    property bool snapping: false
    property real shift: 0

    function showTitleFirst() {
        showingTitleFirst = true
        titleTimer.restart()
        clearLine()
    }

    function flat(value) {
        return (value || "").replace(/\s*\n\s*/g, " ")
    }

    function widthOf(value) {
        if (!value)
            return 0
        measure.text = value.replace(/\s+$/, "")
        return Math.ceil(measure.width) + 2
    }

    function accentFor(part) {
        if (!part)
            return Theming.primary
        if (part.chorus)
            return Theming.tertiary
        const accents = [Theming.primary, Theming.secondary, Theming.tertiary]
        return accents[(part.voiceIndex || 0) % accents.length]
    }

    // Time-sorted cues reorder kugou's space cues, which share the next word's start; w keeps text order.
    function paginate(chunks) {
        const words = []
        for (let i = 0; i < chunks.length; i++) {
            const text = flat(chunks[i])
            const open = words.length > 0 && !words[words.length - 1].closed
            if (open) {
                words[words.length - 1].last = i
                words[words.length - 1].text += text
            } else {
                words.push({
                    first: i,
                    last: i,
                    text: text
                })
            }
            words[words.length - 1].closed = /\s$/.test(text)
        }
        const result = []
        let page = null
        for (const word of words) {
            if (page && widthOf(page.text + word.text) > root.maxLyricWidth) {
                result.push(page)
                page = null
            }
            if (!page) {
                page = {
                    first: word.first,
                    last: word.last,
                    text: word.text
                }
                continue
            }
            page.last = word.last
            page.text += word.text
        }
        if (page)
            result.push(page)
        return result
    }

    function place() {
        if (!root.visible || !root.lyricActive)
            return
        const lines = MatusLyricsService.lines
        const idx = MatusLyricsService.activeIndex
        if (idx < 0 || idx >= lines.length) {
            clearLine()
            return
        }

        const parts = lines[idx]?.parts ?? []
        const at = MatusLyricsService.currentTime()

        // Prioritize actively singing vocal part, then lead vocal, then first part
        const next = parts.find(c => !c.background && at >= c.t && at < c.e) ?? parts.find(c => at >= c.t && at < c.e) ?? parts.find(c => !c.background) ?? parts[0] ?? null

        if (!next) {
            clearLine()
            return
        }

        // Synthesize word pacing when provider only gives line timestamps.
        const spans = LyricsModel.cueSpans(next)
        const key = idx + "/" + next.t + "/" + (next.voice || "") + "/" + (next.background ? "bg" : "lead")
        const paged = key + "/" + Math.round(root.maxLyricWidth) + "/" + root.fontKey
        if (paged !== pagedKey) {
            pagedKey = paged
            const chunks = spans.length > 0 ? spans.map(span => next.x.slice(span.start, span.end)) : (flat(next.x).match(/\S+\s*/g) ?? [flat(next.x)])
            pages = paginate(chunks)
        }

        if (!pages || pages.length === 0) {
            clearLine()
            return
        }

        if (spans.length > 0) {
            placeSpans(key, next, spans, at)
            return
        }
        placeLine(key, next, at)
    }

    function placeSpans(key, line, spans, at) {
        nextPage.stop()
        let index = -1
        for (let i = 0; i < spans.length; i++) {
            if (spans[i].t <= at)
                index = i
        }
        const page = pages.find(candidate => index <= candidate.last) ?? pages[pages.length - 1]
        const first = page.first
        const sung = index < first ? 0 : widthOf(line.x.slice(spans[first].start, spans[index].end))
        const before = index <= first ? 0 : widthOf(line.x.slice(spans[first].start, spans[index].start))
        // The current cue span: the fill glides across it over its own time.
        const span = index >= 0 ? spans[index] : null
        const duration = span ? span.e - span.t : 0
        const progress = span && Number.isFinite(duration) && duration > 0 ? Math.max(0, Math.min(1, (at - span.t) / duration)) : 1
        turnTo(key + "/" + first, page.text, before + (sung - before) * progress, accentFor(line), line.background === true)
        if (!span || progress >= 1 || !root.active || !MatusLyricsService.playing || MatusLyricsService.rate <= 0)
            return
        // One linear run per cue: the controller wakes this at each cue, nothing ticks per frame in between.
        sweepMotion.to = sung
        sweepMotion.duration = Math.max(1, Math.min(2147483647, (span.e - at) * 1000 / MatusLyricsService.rate))
        sweepMotion.start()
    }

    function placeLine(key, line, at) {
        nextPage.stop()
        const span = line.e - line.t
        const timed = pages.length > 1 && Number.isFinite(span) && span > 0
        const pageIndex = timed ? Math.max(0, Math.min(pages.length - 1, Math.floor((at - line.t) / span * pages.length))) : 0
        const page = pages[pageIndex]
        turnTo(key + "/" + page.first, page.text, widthOf(page.text), accentFor(line), line.background === true)
        if (!timed || !root.active || !MatusLyricsService.playing || MatusLyricsService.rate <= 0 || pageIndex >= pages.length - 1)
            return
        const boundary = line.t + span * (pageIndex + 1) / pages.length
        nextPage.interval = Math.max(1, Math.min(2147483647, (boundary - at) * 1000 / MatusLyricsService.rate))
        nextPage.start()
    }

    function turnTo(key, text, sung, accent, isBg) {
        root.currentLineWidth = Math.min(root.maxLyricWidth, Math.max(Math.round(48 * Theming.paddingMultiplier), widthOf(text)))
        if (key === pageKey) {
            currentFace.fill = sung
            currentFace.accentColor = accent
            return
        }
        pageKey = key
        slide.stop()
        sweepMotion.stop()
        const animate = root.active && currentFace.text !== ""
        outgoingFace.text = animate ? currentFace.text : ""
        outgoingFace.fill = currentFace.fill
        outgoingFace.accentColor = currentFace.accentColor
        outgoingFace.isBackgroundVocal = currentFace.isBackgroundVocal

        snap(text, sung, accent, isBg)
        shift = animate ? 1 : 0
        if (animate)
            slide.start()
    }

    function snap(text, sung, accent, isBg) {
        snapping = true
        currentFace.text = text
        currentFace.fill = sung
        currentFace.accentColor = accent
        currentFace.isBackgroundVocal = isBg
        snapping = false
    }

    function clearLine() {
        nextPage.stop()
        slide.stop()
        sweepMotion.stop()
        pagedKey = ""
        pageKey = ""
        pages = []
        outgoingFace.text = ""
        snap("", 0, Theming.primary, false)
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

    // Timer to advance pages for line-synced lyrics with no word cues
    Timer {
        id: nextPage

        onTriggered: root.place()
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
        }
    }

    // Sweeps fill across the active cue span; chains to the next span on completion.
    NumberAnimation {
        id: sweepMotion

        target: currentFace
        property: "fill"
        to: 0
        onFinished: root.place()
    }

    // Off-screen non-visual text metrics for pagination and fill width measurement
    TextMetrics {
        id: measure

        font.family: Theming.fontFamily
        font.pixelSize: Theming.fontSizeSmall
        font.variableAxes: Theming.fontAxes(Theming.fontSizeSmall, Theming.fontAxisWeight("medium"), Theming.fontRoundForSize(Theming.fontSizeSmall))
        font.weight: Theming.fontWeightMedium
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

    // Animated lyric presentation container
    Item {
        id: lyricContainer

        visible: root.lyricActive
        clip: true
        Layout.preferredWidth: Math.min(root.maxLyricWidth, Math.max(Math.round(48 * Theming.paddingMultiplier), root.currentLineWidth))
        Layout.preferredHeight: Math.round(20 * Theming.paddingMultiplier)
        Layout.alignment: Qt.AlignVCenter

        Face {
            id: outgoingFace

            y: (root.shift - 1) * height
            opacity: root.shift
            visible: text !== ""
        }

        Face {
            id: currentFace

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

    // Lyric line face: dim base text with shader-swept accent fill.
    component Face: Item {
        id: face

        property string text: ""
        property real fill: 0
        property color accentColor: Theming.primary
        property bool isBackgroundVocal: false
        readonly property color unsungColor: Theming.withAlpha(face.accentColor, LyricsModel.metrics.sweepRestAlpha)

        width: parent ? parent.width : 0
        height: parent ? parent.height : 0

        MatusText {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: face.text
            size: Theming.fontSizeSmall
            weight: face.isBackgroundVocal ? MatusText.Weight.Regular : MatusText.Weight.Medium
            color: face.unsungColor
            font.italic: face.isBackgroundVocal
            elide: Text.ElideNone
            Accessible.name: face.text
        }

        // Template glyphs hidden from scene; ShaderEffect sweeps fill across them.
        MatusText {
            id: litText

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: face.text
            size: Theming.fontSizeSmall
            weight: face.isBackgroundVocal ? MatusText.Weight.Regular : MatusText.Weight.Medium
            color: face.accentColor
            font.italic: face.isBackgroundVocal
            elide: Text.ElideNone
            Accessible.ignored: true
        }

        ShaderEffectSource {
            id: litSource

            sourceItem: litText
            hideSource: true
            smooth: true
            live: root.lyricActive && face.visible && face.text !== ""
        }

        ShaderEffect {
            property var source: litSource
            property color restColor: "transparent"
            property color fillColor: face.accentColor
            property real textWidth: litText.implicitWidth
            property real edge: textWidth > 0 ? Math.min(1, Math.max(0, face.fill / textWidth)) : 0
            property real feather: 0.02
            property real rtl: LyricsModel.isRtl(face.text) ? 1 : 0

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: textWidth
            height: litText.implicitHeight
            blending: true
            fragmentShader: Qt.resolvedUrl("../../../../Shaders/qsb/lyrics_fill.frag.qsb")
        }
    }
}

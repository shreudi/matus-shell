pragma ComponentBehavior: Bound

import "LyricsLayout.js" as LyricsModel
import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// One transcript item with depth blur, glow, duet alignment, and word lift
Item {
    id: root

    required property var item
    required property int index
    required property var controller
    required property var leadMetrics
    required property var backgroundMetrics
    property real clock: -1
    property bool promoted: false
    property int centreItem: -1
    property bool synced: true
    property bool following: true
    property bool playing: false
    property bool sweep: true
    property bool animationsEnabled: true
    property bool desktopPalette: false
    property real leadFontSize: Math.max(Theming.fontSizeLarger, Math.min(Theming.fontSizeHuge, Math.round(20 * Theming.fontMultiplier)))
    property real breakSize: Theming.iconSize
    property string textAlignment: "center"
    property color activeWordColor: Theming.inverseSurface
    property color unsungWordColor: Theming.primary
    property color inactiveLineColor: Theming.primary
    property color textOnSurface: Theming.surfaceOn
    property color shadowBaseColor: Theming.shadow

    property real shift: 0
    property bool lingering: false
    property bool holding: false
    property var layouts: []
    property real blurAmount: _targetBlur

    readonly property bool isBreak: item.kind === "break"
    readonly property int moveDuration: Math.round((item.move ?? LyricsModel.metrics.moveMin) * 1000)
    readonly property bool isPlain: item.kind === "plain"
    readonly property bool lit: promoted || lingering
    readonly property real shownClock: holding ? -1 : clock
    readonly property real breakProgress: isBreak ? Math.max(0, Math.min(1, (shownClock - item.t) / Math.max(0.001, item.e - item.t))) : 0
    readonly property int distance: synced && following && centreItem >= 0 ? Math.abs(index - centreItem) : 0
    readonly property bool shrunk: synced && following && !isPlain && !promoted
    readonly property int weight: !synced || item.group?.parts[0]?.background ? MatusText.Weight.Medium : MatusText.Weight.Bold
    readonly property real fontPixelSize: Math.round(leadFontSize)
    readonly property color restingColor: inactiveLineColor

    property real _focusProgress: lit ? 1.0 : 0.0
    readonly property real _sweepClock: shownClock >= 0 ? shownClock + LyricsModel.metrics.sweepLookahead : shownClock
    readonly property bool _isPast: synced && following && centreItem >= 0 && index < centreItem
    readonly property color _lineGlowColor: activeWordColor
    readonly property real _targetOpacity: {
        if (!synced || !following || isPlain || lit)
            return 1.0
        if (distance === 1)
            return _isPast ? 0.52 : 0.68
        return Math.max(0.24, 0.54 - 0.14 * (distance - 1))
    }
    readonly property real _targetBlur: {
        if (!synced || !following || distance === 0)
            return 0.0
        return Math.min(0.42, 0.14 * distance)
    }
    readonly property bool _shadowActive: MatusConfig.appearance.shadowsEnabled && root.desktopPalette && !root.lit && !root.isPlain && root.synced && root.following
    readonly property real _effShadowOpacity: 0.30 * (1.0 - _focusProgress) + 0.28 * _focusProgress
    readonly property real _effShadowBlur: 0.32 * (1.0 - _focusProgress) + 0.54 * _focusProgress
    readonly property color _effShadowColor: _mixColor(shadowBaseColor, _lineGlowColor, _focusProgress)
    readonly property real _effShadowOffsetY: 2 * Theming.paddingMultiplier * (1.0 - _focusProgress)
    readonly property real _yNudge: synced && following && !isPlain && distance > 0 ? (_isPast ? -3 : 4) * Theming.paddingMultiplier : 0

    signal activated

    function _mixColor(c1, c2, t) {
        const k = Math.max(0, Math.min(1, t))
        return Qt.rgba(c1.r + (c2.r - c1.r) * k, c1.g + (c2.g - c1.g) * k, c1.b + (c2.b - c1.b) * k, c1.a + (c2.a - c1.a) * k)
    }

    function relayout() {
        if (item.kind !== "line" || width <= 0 || !leadMetrics || !backgroundMetrics) {
            layouts = []
            return
        }
        layouts = LyricsModel.partLayouts(item.group.parts, width, leadMetrics, backgroundMetrics, Theming.spacingXs)
    }

    // The push starts from where the line was, so the view can snap and the lines catch up.
    function push(delta, delay) {
        pushMotion.stop()
        shift += delta
        pushPause.duration = delay
        pushMotion.start()
    }

    function settle() {
        pushMotion.stop()
        shift = 0
    }

    implicitHeight: isPlain ? plainLoader.height + Theming.spacingSm * 2 : LyricsModel.rowHeight(item, layouts, breakSize, Theming.spacingSm, Theming.spacingXs)
    height: implicitHeight
    Accessible.role: Accessible.StaticText
    Accessible.name: isBreak ? "Track has no lyrics because it is instrumental" : isPlain ? item.text : item.group.x

    onWidthChanged: relayout()
    onItemChanged: relayout()
    onLeadMetricsChanged: relayout()
    onBackgroundMetricsChanged: relayout()

    onPromotedChanged: {
        lingerTimer.stop()
        fadeTimer.stop()
        lingering = !promoted && !controller.jumping
        holding = !promoted && controller.jumping
        if (holding)
            fadeTimer.start()
        else if (lingering)
            lingerTimer.start()
    }

    Component.onCompleted: relayout()

    ListView.onPooled: settle()

    ListView.onReused: {
        settle()
        lingerTimer.stop()
        fadeTimer.stop()
        lingering = false
        holding = false
    }

    Behavior on _focusProgress {
        enabled: root.animationsEnabled && !root.holding

        NumberAnimation {
            duration: root.moveDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: LyricsModel.metrics.trackCurve
        }
    }

    Behavior on blurAmount {
        enabled: root.animationsEnabled && !root.holding

        NumberAnimation {
            duration: root.moveDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: LyricsModel.metrics.trackCurve
        }
    }

    Timer {
        id: lingerTimer

        interval: LyricsModel.metrics.lineLinger
        onTriggered: {
            root.lingering = false
            fadeTimer.start()
        }
    }

    Timer {
        id: fadeTimer

        interval: root.moveDuration
        onTriggered: root.holding = false
    }

    SequentialAnimation {
        id: pushMotion

        PauseAnimation {
            id: pushPause
        }

        NumberAnimation {
            target: root
            property: "shift"
            to: 0
            duration: root.moveDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: LyricsModel.metrics.trackCurve
        }
    }

    // Visual face carrying depth blur, drop shadow / active glow, and stagger offset
    Item {
        id: face

        width: root.width
        height: root.height
        y: root._yNudge
        opacity: root._targetOpacity
        transform: Translate {
            y: root.shift
        }

        layer.enabled: root.visible && width > 0 && height > 0 && (root.blurAmount > 0.005 || root._shadowActive)
        layer.smooth: true
        layer.effect: MultiEffect {
            blurEnabled: root.blurAmount > 0.005
            blurMax: 20
            blur: root.blurAmount

            shadowEnabled: root._shadowActive
            shadowColor: root._effShadowColor
            shadowOpacity: root._effShadowOpacity
            shadowBlur: root._effShadowBlur
            shadowHorizontalOffset: 0
            shadowVerticalOffset: root._effShadowOffsetY
            autoPaddingEnabled: true
        }

        Behavior on opacity {
            enabled: root.animationsEnabled && !root.holding

            NumberAnimation {
                duration: root.moveDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: LyricsModel.metrics.trackCurve
            }
        }

        Behavior on y {
            enabled: root.animationsEnabled && !root.holding

            NumberAnimation {
                duration: root.moveDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: LyricsModel.metrics.trackCurve
            }
        }

        Repeater {
            model: root.layouts

            LyricsPart {
                required property var modelData

                y: Theming.spacingSm + modelData.y
                width: face.width
                layout: modelData
            }
        }

        // Instrumental break pulsing dots
        Loader {
            id: breakLoader

            y: Theming.spacingSm
            width: parent.width
            height: root.breakSize
            active: root.isBreak
            scale: 0.84 + 0.16 * root._focusProgress
            transformOrigin: {
                if (root.textAlignment === "left")
                    return Item.Left
                if (root.textAlignment === "right")
                    return Item.Right
                return Item.Center
            }

            sourceComponent: Item {
                anchors.fill: parent

                Row {
                    id: dotRow

                    readonly property int _dotSize: Math.max(6, Math.round(root.leadFontSize * 0.4))

                    anchors.verticalCenter: parent.verticalCenter
                    x: {
                        if (root.textAlignment === "left")
                            return 0
                        if (root.textAlignment === "right")
                            return Math.max(0, parent.width - width)
                        return Math.round((parent.width - width) / 2)
                    }
                    spacing: _dotSize

                    Repeater {
                        model: 3

                        Rectangle {
                            required property int index

                            readonly property real _dotFill: root.lit ? Math.max(0, Math.min(1, (root.breakProgress - index / 3.0) * 3.0)) : (root.shownClock >= root.item.e ? 1.0 : 0.0)
                            readonly property bool _isCurrent: _dotFill > 0.001 && _dotFill < 0.999
                            readonly property real _pulse: root.lit && root.playing && root.animationsEnabled ? 0.07 * Math.sin(root.breakProgress * Math.PI * 8.0 - index * 1.15) : 0.0

                            width: dotRow._dotSize
                            height: width
                            radius: width / 2
                            color: root._mixColor(Theming.withAlpha(root.unsungWordColor, 0.65), root.activeWordColor, _dotFill)
                            opacity: (0.28 + 0.72 * root._focusProgress) * (0.45 + 0.55 * _dotFill)
                            scale: 0.86 + 0.24 * _dotFill + (_isCurrent ? 0.10 : 0.0) + _pulse
                            transformOrigin: Item.Center
                        }
                    }
                }
            }
        }

        // Unsynced plain lyric line
        Loader {
            id: plainLoader

            y: Theming.spacingSm
            width: parent.width
            height: plainLoader.item?.implicitHeight ?? 0
            active: root.isPlain

            sourceComponent: MatusText {
                width: parent.width
                text: root.item.text || " "
                color: Theming.withAlpha(root.textOnSurface, Theming.opacitySecondary)
                size: Theming.fontSizeLarge
                weight: MatusText.Weight.Medium
                horizontalAlignment: {
                    if (root.textAlignment === "left")
                        return Text.AlignLeft
                    if (root.textAlignment === "right")
                        return Text.AlignRight
                    return Text.AlignHCenter
                }
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                Accessible.ignored: true
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: !root.isPlain && root.controller.canSeekLines
            cursorShape: Qt.PointingHandCursor
            onClicked: root.activated()
        }
    }

    component LyricsPart: Item {
        id: lyricsPart

        required property var layout

        readonly property var part: layout.part
        readonly property bool timed: (part.w && part.w.length > 0) || layout.rows.some(r => r.segments && r.segments.length > 0)
        readonly property bool rtl: LyricsModel.isRtl(part.x)
        readonly property int alignment: {
            if (part.chorus) {
                if (root.textAlignment === "left")
                    return Text.AlignLeft
                if (root.textAlignment === "right")
                    return Text.AlignRight
                return Text.AlignHCenter
            }
            if (part.side !== 0) {
                if (root.textAlignment === "right")
                    return (part.side > 0) !== rtl ? Text.AlignLeft : Text.AlignRight
                if (root.textAlignment === "left")
                    return (part.side > 0) !== rtl ? Text.AlignRight : Text.AlignLeft
                return (part.side < 0) !== rtl ? Text.AlignLeft : Text.AlignRight
            }
            if (root.textAlignment === "left")
                return Text.AlignLeft
            if (root.textAlignment === "right")
                return Text.AlignRight
            return Text.AlignHCenter
        }
        readonly property bool sung: root.shownClock >= part.t
        readonly property bool lit: root.lit || (sung && root.shownClock < part.e)
        readonly property color restColor: part.background ? Theming.withAlpha(_baseRestColor, _baseRestColor.a * 0.74) : _baseRestColor
        readonly property color fillColor: part.background ? Theming.withAlpha(_baseFillColor, _baseFillColor.a * 0.85) : _baseFillColor
        readonly property real partFontSize: part.background ? Math.round(root.leadFontSize * 0.72) : root.fontPixelSize
        readonly property int partWeight: part.background ? MatusText.Weight.Medium : root.weight
        readonly property color _baseRestColor: lit && root.following ? root.unsungWordColor : root.restingColor
        readonly property color _baseFillColor: lit ? root.activeWordColor : root.restingColor
        readonly property real _targetScale: {
            if (!root.shrunk || (part.background && root.clock >= part.t && root.clock < part.e))
                return 1.0
            return root.distance <= 1 ? LyricsModel.metrics.lineInactiveScale : Math.max(0.72, LyricsModel.metrics.lineInactiveScale - 0.06)
        }

        height: layout.rows.length * layout.rowHeight
        scale: _targetScale
        transformOrigin: {
            if (alignment === Text.AlignLeft)
                return Item.Left
            if (alignment === Text.AlignRight)
                return Item.Right
            return Item.Center
        }
        LayoutMirroring.enabled: false
        LayoutMirroring.childrenInherit: true

        Behavior on scale {
            enabled: root.animationsEnabled

            NumberAnimation {
                duration: root.moveDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: LyricsModel.metrics.trackCurve
            }
        }

        Repeater {
            model: lyricsPart.layout.rows

            Item {
                id: row

                required property var modelData
                required property int index

                x: {
                    if (lyricsPart.alignment === Text.AlignLeft)
                        return 0
                    if (lyricsPart.alignment === Text.AlignRight)
                        return Math.max(0, lyricsPart.width - width)
                    return Math.round(Math.max(0, (lyricsPart.width - width) / 2))
                }
                y: index * lyricsPart.layout.rowHeight
                width: Math.min(lyricsPart.width, wordRow.implicitWidth > 0 ? wordRow.implicitWidth : modelData.width)
                height: lyricsPart.layout.rowHeight

                // Per-word row enabling individual word lift and single-row shader sweep
                Row {
                    id: wordRow

                    readonly property real _fitScale: implicitWidth > 0 && lyricsPart.width > 0 ? Math.min(1.0, lyricsPart.width / implicitWidth) : 1.0
                    readonly property bool _useLineShader: root.visible && root.sweep && lyricsPart?.timed && lyricsPart?.lit && row.modelData.words.length > 0
                    readonly property real _lineProgress: {
                        if (!wordRow._useLineShader)
                            return 0.0
                        const hostW = Math.max(1, wordRow.width)
                        const count = wordRepeater.count
                        if (count === 0)
                            return 0.0
                        const clk = root._sweepClock
                        if (clk < 0)
                            return 0.0
                        if (clk === Infinity)
                            return 1.0
                        let lastEnd = 0
                        for (let i = 0; i < count; i++) {
                            const it = wordRepeater.itemAt(i)
                            if (!it)
                                continue
                            const w = row.modelData.words[i]
                            const p = LyricsModel.wordProgress(w, clk)
                            const localStart = lyricsPart?.rtl ? (hostW - (it.x + it.width)) : it.x
                            const localEnd = localStart + Math.max(0, it.width - (w.trailingGap ?? 0))
                            if (p < 0.998)
                                return Math.max(0, Math.min(1, (localStart + (localEnd - localStart) * p) / hostW))
                            lastEnd = localEnd
                        }
                        return Math.max(0, Math.min(1, lastEnd / hostW))
                    }
                    readonly property bool _rowSweeping: wordRow._useLineShader && wordRow._lineProgress > 0.002 && wordRow._lineProgress < 0.998

                    anchors.verticalCenter: parent.verticalCenter
                    x: lyricsPart?.alignment === Text.AlignLeft ? 0 : (lyricsPart?.alignment === Text.AlignRight ? row.width - width : (row.width - width) / 2)
                    layoutDirection: lyricsPart?.rtl ? Qt.RightToLeft : Qt.LeftToRight
                    scale: _fitScale
                    transformOrigin: lyricsPart?.alignment === Text.AlignLeft ? Item.Left : (lyricsPart?.alignment === Text.AlignRight ? Item.Right : Item.Center)
                    spacing: 0

                    layer.enabled: wordRow._rowSweeping && wordRow.width > 0 && wordRow.height > 0
                    layer.smooth: true
                    layer.effect: ShaderEffect {
                        property var source: null
                        property real progress: wordRow._lineProgress
                        property real feather: Math.max(0.02, Math.min(0.12, (14.0 * root.leadFontSize / 20.0) / Math.max(24.0, wordRow.width)))
                        property real glowBoost: lyricsPart?.part.background ? 0.2 : 0.4
                        property real rtl: lyricsPart?.rtl ? 1 : 0
                        property color activeColor: lyricsPart?.fillColor ?? "transparent"
                        property color unsungColor: lyricsPart?.restColor ?? "transparent"
                        property color glowColor: root.activeWordColor

                        blending: true
                        fragmentShader: Qt.resolvedUrl("../../../../../Shaders/qsb/karaoke_word.frag.qsb")
                    }

                    Repeater {
                        id: wordRepeater

                        model: row.modelData.words

                        Item {
                            id: wordItem

                            required property var modelData

                            readonly property real _progress: {
                                if (!lyricsPart)
                                    return 0.0
                                if (!lyricsPart.timed)
                                    return lyricsPart.sung ? 1.0 : 0.0
                                if (root._sweepClock < 0)
                                    return 0.0
                                if (root._sweepClock === Infinity)
                                    return 1.0
                                return LyricsModel.wordProgress(modelData, root._sweepClock)
                            }
                            readonly property bool _isSweeping: root.visible && root.sweep && lyricsPart?.timed && lyricsPart?.lit && _progress > 0.002 && _progress < 0.998
                            readonly property real _liftScale: root.leadFontSize / 20.0

                            width: wordText.implicitWidth + modelData.trailingGap
                            height: row.height

                            MatusText {
                                id: wordText

                                x: lyricsPart?.rtl ? wordItem.modelData.trailingGap : 0
                                y: {
                                    if (lyricsPart?.part.background || !lyricsPart?.lit || !root.animationsEnabled)
                                        return 0
                                    if (wordItem._progress <= 0.002)
                                        return 0
                                    if (wordItem._progress < 0.998)
                                        return -2.8 * wordItem._liftScale
                                    return -1.0 * wordItem._liftScale
                                }
                                scale: (!lyricsPart?.part.background && wordItem._isSweeping && root.animationsEnabled) ? 1.022 : 1.0
                                transformOrigin: Item.Center
                                height: row.height
                                text: wordItem.modelData.text
                                size: lyricsPart?.partFontSize ?? root.fontPixelSize
                                weight: lyricsPart?.partWeight ?? root.weight
                                font.italic: lyricsPart?.part.background ?? false
                                renderType: Text.QtRendering
                                lineHeight: 1.25
                                verticalAlignment: Text.AlignVCenter
                                color: wordRow._rowSweeping ? "white" : ((wordItem._progress >= 0.998 ? lyricsPart?.fillColor : lyricsPart?.restColor) ?? "transparent")
                                wrapMode: Text.NoWrap
                                Accessible.ignored: true

                                Behavior on y {
                                    enabled: root.animationsEnabled

                                    MatusAnim {
                                        type: MatusAnim.FastSpatial
                                    }
                                }

                                Behavior on scale {
                                    enabled: root.animationsEnabled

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
}

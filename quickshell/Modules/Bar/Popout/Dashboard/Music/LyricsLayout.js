.pragma library

// Lyrics transcript model + karaoke fill math. Rows are measured into
// per-word pixel segments so a ShaderEffect can sweep a fill edge across the
// actual glyphs (see LyricsLine.qml). Measurement objects are LineMeasure
// items exposing advanceWidth(text), lineHeight and font.
//
// Song-paced timing constants below intentionally stay raw (motion-token
// exception).

// Lyric behavior constants.
var metrics = {
    sweepLead: 0.9,
    sweepWindow: 0.24,
    sweepLookahead: 0.10,
    sweepRestAlpha: 0.35,
    lineLinger: 500,
    lineInactiveAlpha: 0.4,
    lineInactiveScale: 0.84,
    breakGap: 3.5,
    moveMin: 0.4,
    followBackstepSlack: 1.5,
    trackMaxPush: 5,
    trackPushShare: 0.06,
    trackCurve: [0.25, 0.3, 0.13, 1, 1, 1],
    scrollStiffness: Math.pow(10000 / 650, 2),
    scrollDamping: 2 * Math.sqrt(Math.pow(10000 / 650, 2)),
    scrollSettleDistance: 0.5,
    scrollSettleSpeed: 5
}

// A gap longer than breakGap seconds before a line, also before the first one, is an instrumental break.
function buildItems(lines, breakGap) {
    const items = []
    let previousEnd = 0
    for (let i = 0; i < lines.length; i++) {
        const line = lines[i]
        if (line.t - previousEnd > breakGap)
            items.push({
                kind: "break",
                line: i,
                t: previousEnd,
                e: line.t,
                move: line.move
            })
        items.push({
            kind: "line",
            line: i,
            t: line.t,
            e: line.e,
            move: line.move,
            group: line
        })
        if (Number.isFinite(line.e))
            previousEnd = Math.max(previousEnd, line.e)
    }
    return items
}

function plainItems(lines) {
    return lines.map((text, i) => ({
                kind: "plain",
                line: i,
                text
            }))
}

// The break being played wins over the line before it, and the line moving in early wins over the break.
function centreItem(items, at, followIndex) {
    let centre = 0
    for (let i = 0; i < items.length; i++) {
        const item = items[i]
        if (item.t > at && item.line > followIndex)
            break
        if (item.t <= at || (item.kind === "line" && item.line <= followIndex))
            centre = i
    }
    return centre
}

function synthesizeCues(text, startT, endT) {
    if (typeof text !== "string" || !text.trim() || !Number.isFinite(startT) || !Number.isFinite(endT) || endT <= startT)
        return []
    const pattern = /\S+\s*/g
    const chunks = []
    let match = null
    let lastIdx = 0
    while ((match = pattern.exec(text)) !== null) {
        if (chunks.length === 0 && match.index > 0)
            chunks.push(text.slice(0, match.index) + match[0])
        else
            chunks.push(match[0])
        lastIdx = match.index + match[0].length
    }
    if (lastIdx < text.length && chunks.length > 0)
        chunks[chunks.length - 1] += text.slice(lastIdx)
    if (chunks.length === 0)
        return []
    const duration = endT - startT
    const totalLen = Math.max(1, text.length)
    let curT = startT
    return chunks.map((chunk, idx) => {
        const isLast = idx === chunks.length - 1
        const span = isLast ? (endT - curT) : (duration * chunk.length / totalLen)
        const t = curT
        const e = isLast ? endT : (curT + span)
        curT = e
        return {
            t,
            e,
            x: chunk
        }
    })
}

// Cues in text order, each with its character range and an end that never runs past the next cue.
function cueSpans(part) {
    let cues = part.w ?? []
    if (cues.length === 0 && typeof part.x === "string" && part.x.trim() && Number.isFinite(part.t) && Number.isFinite(part.e) && part.e > part.t)
        cues = synthesizeCues(part.x, part.t, part.e)
    const spans = []
    let offset = 0
    for (let i = 0; i < cues.length; i++) {
        const cue = cues[i]
        const next = cues[i + 1]?.t ?? Infinity
        spans.push({
            start: offset,
            end: offset + cue.x.length,
            t: cue.t,
            e: Math.min(part.e, next, cue.e > cue.t ? cue.e : Infinity)
        })
        offset += cue.x.length
    }
    return spans
}

// Character ranges of the rows the text wraps into. CJK text without spaces breaks between cues,
// non-CJK single-word lines stay one bouncing word unless wider than maxWidth, and oversized tokens
// break between characters.
function layoutRows(text, spans, maxWidth, advance) {
    const hasCjk = /[\u2E80-\u9FFF\uAC00-\uD7AF\uF900-\uFAFF]/.test(text)
    const tokens = []
    if (/\s/.test(text.trim()) || (!hasCjk && text.trim().length > 0)) {
        const pattern = /\S+/g
        let match
        while ((match = pattern.exec(text)) !== null)
            tokens.push([match.index, match.index + match[0].length])
    } else if (hasCjk && spans.length > 0) {
        for (const span of spans) {
            if (text.slice(span.start, span.end).trim() !== "")
                tokens.push([span.start, span.end])
        }
    }
    if (tokens.length === 0 && text.length > 0)
        tokens.push([0, text.length])
    const rows = []
    let row = null
    for (const token of tokens) {
        const start = token[0]
        const end = token[1]
        if (row && advance(text.slice(row.start, end)) <= maxWidth) {
            row.end = end
            row.tokens.push([start, end])
            continue
        }
        if (row)
            rows.push(row)
        row = {
            start,
            end,
            tokens: [[start, end]]
        }
        while (row.end - row.start > 1 && advance(text.slice(row.start, row.end)) > maxWidth) {
            let cut = row.start + 1
            while (cut + 1 < row.end && advance(text.slice(row.start, cut + 1)) <= maxWidth)
                cut++
            rows.push({
                start: row.start,
                end: cut,
                tokens: [[row.start, cut]]
            })
            row = {
                start: cut,
                end: row.end,
                tokens: [[cut, row.end]]
            }
        }
    }
    if (row)
        rows.push(row)
    return rows.map(range => {
        const rowText = text.slice(range.start, range.end)
        const nonEmptyTokens = range.tokens.filter(tok => text.slice(tok[0], tok[1]).trim() !== "")
        const words = nonEmptyTokens.map((tok, idx) => {
            const wStart = tok[0]
            const wEnd = tok[1]
            const wordText = text.slice(wStart, wEnd)
            const nextTok = idx + 1 < nonEmptyTokens.length ? nonEmptyTokens[idx + 1] : null
            const gapText = nextTok && nextTok[0] > wEnd ? text.slice(wEnd, nextTok[0]) : ""
            const wordSegs = rowSegments(text, {
                start: wStart,
                end: wEnd
            }, spans, advance)
            let wEndT = -Infinity
            for (let s = 0; s < wordSegs.length; s++) {
                if (Number.isFinite(wordSegs[s].e))
                    wEndT = Math.max(wEndT, wordSegs[s].e)
            }
            return {
                text: wordText,
                width: advance(wordText),
                trailingGap: gapText !== "" ? advance(gapText) : 0,
                segments: wordSegs,
                t: wordSegs.length > 0 ? wordSegs[0].t : Infinity,
                e: wEndT
            }
        })
        return {
            text: rowText,
            width: advance(rowText),
            segments: rowSegments(text, range, spans, advance),
            words
        }
    })
}

// The pixel stretch of each cue inside a row. A cue split over two rows splits its time in proportion.
function rowSegments(text, range, spans, advance) {
    const segments = []
    for (const span of spans) {
        const from = Math.max(span.start, range.start)
        const to = Math.min(span.end, range.end)
        if (from >= to)
            continue
        const length = Math.max(1, span.end - span.start)
        const duration = Number.isFinite(span.e) ? span.e - span.t : 0
        segments.push({
            x0: advance(text.slice(range.start, from)),
            x1: advance(text.slice(range.start, to)),
            t: span.t + duration * (from - span.start) / length,
            e: span.t + duration * (to - span.start) / length
        })
    }
    return segments
}

function partLayouts(parts, width, lead, background, gap) {
    let y = 0
    return parts.map(part => {
        const metrics = part.background ? background : lead
        const rows = layoutRows(part.x || "\u00a0", cueSpans(part), width, text => metrics.advanceWidth(text))
        const rowHeight = Math.ceil(metrics.lineHeight)
        const layout = {
            part,
            rows,
            rowHeight,
            font: metrics.font,
            y
        }
        y += rows.length * rowHeight + gap
        return layout
    })
}

function layoutsHeight(layouts, gap) {
    return layouts.reduce((sum, layout) => sum + layout.rows.length * layout.rowHeight, 0) + Math.max(0, layouts.length - 1) * gap
}

function rowHeight(item, layouts, breakSize, padding, gap) {
    return (item.kind === "break" ? breakSize : layoutsHeight(layouts, gap)) + padding * 2
}

// Where the fill's edge sits: each started cue sweeps across its own span over its own time, and
// without the sweep it fills at once. The soft lead runs ahead of the edge, so the row's first cue
// starts a lead's width before its glyphs and nothing is lit before it begins.
function fillEdge(segments, at, sweep, lead) {
    let edge = -lead
    for (const segment of segments) {
        if (segment.t > at)
            continue
        const progress = sweep && segment.e > segment.t ? Math.min(1, (at - segment.t) / (segment.e - segment.t)) : 1
        const from = segment.x0 > 0 ? segment.x0 : -lead
        edge = Math.max(edge, from + (segment.x1 - from) * progress)
    }
    return edge
}

// The timing edge jumps across a word sung in a few frames and snaps to the end of one cut short.
// Averaging it over a window centred on the clock turns every jump into a glide of the window's
// length that starts half a window early, since the cue times are known ahead.
function smoothEdge(segments, at, lead, window) {
    const taps = 7
    let edge = 0
    let total = 0
    for (let i = 0; i < taps; i++) {
        const weight = Math.min(i + 1, taps - i)
        edge += weight * fillEdge(segments, at + window * (i / (taps - 1) - 0.5), true, lead)
        total += weight
    }
    return edge / total
}

// Syllable-weighted karaoke progress [0, 1] across a single word.
function wordProgress(word, at) {
    const segs = word?.segments
    if (!segs || segs.length === 0)
        return 0
    if (at <= word.t)
        return 0
    if (at >= word.e)
        return 1
    if (segs.length === 1) {
        const dur = word.e - word.t
        return dur > 0.001 ? Math.max(0, Math.min(1, (at - word.t) / dur)) : 1
    }
    let totalW = 0
    let doneW = 0
    for (let i = 0; i < segs.length; i++) {
        const seg = segs[i]
        const w = Math.max(1, seg.x1 - seg.x0)
        totalW += w
        if (at >= seg.e) {
            doneW += w
        } else if (at > seg.t) {
            const sDur = seg.e - seg.t
            doneW += w * (sDur > 0.001 ? Math.max(0, Math.min(1, (at - seg.t) / sDur)) : 1)
        }
    }
    return totalW > 0 ? Math.max(0, Math.min(1, doneW / totalW)) : 0
}

// Normalized karaoke sweep progress [0, 1] across a laid-out row of word items.
function lineProgress(words, repeater, hostWidth, at, rtl, rowOffsetX) {
    const hostW = Math.max(1, hostWidth)
    const count = repeater.count
    if (count === 0 || at < 0)
        return 0.0
    if (at === Infinity)
        return 1.0
    const offset = rowOffsetX ?? 0
    let lastEnd = 0
    for (let i = 0; i < count; i++) {
        const it = repeater.itemAt(i)
        if (!it)
            continue
        const w = words[i]
        const p = wordProgress(w, at)
        const localStart = rtl ? (hostW - (offset + it.x + it.width)) : (offset + it.x)
        const localEnd = localStart + Math.max(0, it.width - (w.trailingGap ?? 0))
        if (p < 0.998)
            return Math.max(0, Math.min(1, (localStart + (localEnd - localStart) * p) / hostW))
        lastEnd = localEnd
    }
    return Math.max(0, Math.min(1, lastEnd / hostW))
}

// The first strong character decides, so digits and punctuation do not count.
function isRtl(text) {
    for (let i = 0; i < text.length; i++) {
        const code = text.charCodeAt(i)
        if ((code >= 0x0590 && code <= 0x08FF) || (code >= 0xFB1D && code <= 0xFDFF) || (code >= 0xFE70 && code <= 0xFEFF))
            return true
        if ((code >= 0x41 && code <= 0x5A) || (code >= 0x61 && code <= 0x7A) || (code >= 0xC0 && code <= 0x58F) || (code >= 0x900 && code <= 0x1FFF) || (code >= 0x2E80 && code <= 0xA4CF) || (code >= 0xAC00 && code <= 0xD7AF))
            return false
    }
    return false
}

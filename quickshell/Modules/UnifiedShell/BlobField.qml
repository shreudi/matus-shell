pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Visual

// Single-pass SDF blob field for the unified shell chrome silhouettes.
Item {
    id: root

    property var shapes: []
    // Up to 3 frame-band dents: { x, y, radius, depth }.
    property var dents: []
    // One anchor-local dent on a body shape: { x, y, radiusX, radiusY, depth, target }.
    property var shapeDent: null
    property color tint
    property color floatTint
    property bool framed: false
    property real frameLeft: 0
    property real frameTop: 0
    property real frameRight: 0
    property real frameBottom: 0
    property real frameRadius: 0
    property real smoothing: 12
    property real outerRadius: 0
    property real floatAlpha: 1
    property bool shadowEnabled: false
    property real shadowRadius: 0
    property color shadowColor: "transparent"
    property real shadowOpacity: 0
    property real borderWidth: 0
    property color borderColor: "transparent"
    property real borderOpacity: 0
    property bool liquidGlass: false
    property bool providesBackdrop: false
    property point sceneOrigin: Qt.point(0, 0)
    property size sceneSize: Qt.size(0, 0)
    property Item backdropOverride: null
    readonly property int capacity: 12
    readonly property real reach: smoothing + 2

    property var _shapeSnapshot: []
    property var _dentSnapshot: []
    property var _shapeDentSnapshot: null
    property bool _shapesDirty: false
    property bool _dentsDirty: false
    property bool _layoutDirty: true
    property int _activeQuadCount: 0
    property Item _lentBackdrop: null
    readonly property int _poolSize: 24
    readonly property real _shadowMargin: (root.shadowEnabled && root.shadowRadius > 0 && root.shadowOpacity > 0) ? Math.ceil(root.shadowRadius) : 0
    readonly property real _pad: root.reach + root._shadowMargin
    readonly property bool _blendMaterials: root.floatAlpha < 0.999 || Math.abs(root.tint.r - root.floatTint.r) > 0.001 || Math.abs(root.tint.g - root.floatTint.g) > 0.001 || Math.abs(root.tint.b - root.floatTint.b) > 0.001
    readonly property Item _windowHost: root.QsWindow?.contentItem ?? null
    readonly property var _windowScreen: root.QsWindow?.window?.screen ?? null
    readonly property string _wallpaperUrl: root.liquidGlass ? MatusWallpaperService.wallpaperUrlForScreen(root._windowScreen) : ""
    readonly property Item _sharedBackdrop: (root.liquidGlass && root.visible && !root.providesBackdrop && root.backdropOverride === null) ? MatusGlassBackdrops.find(root._windowHost) : null
    readonly property Item _backdropSource: root.backdropOverride !== null ? root.backdropOverride : (root._sharedBackdrop !== null ? root._sharedBackdrop : backdropLoader.item)
    readonly property bool _backdropReady: root.liquidGlass && (root._backdropSource?.ready ?? false)
    readonly property real _screenW: root.sceneSize.width > 0 ? root.sceneSize.width : (root._windowScreen?.width ?? Math.max(1, root.width))
    readonly property real _screenH: root.sceneSize.height > 0 ? root.sceneSize.height : (root._windowScreen?.height ?? Math.max(1, root.height))
    readonly property real _devicePx: 1 / Math.max(0.5, root.QsWindow?.window?.devicePixelRatio ?? Screen.devicePixelRatio)
    readonly property vector4d _fieldVec: Qt.vector4d(root.smoothing, root.framed ? 1 : 0, root.outerRadius, root.frameRadius)
    readonly property vector4d _tintVec: Qt.vector4d(root.tint.r, root.tint.g, root.tint.b, 1)
    readonly property vector4d _floatTintVec: Qt.vector4d(root.floatTint.r, root.floatTint.g, root.floatTint.b, 1)
    readonly property vector4d _blendVec: Qt.vector4d(root.floatAlpha, root._blendMaterials ? 1 : 0, 0, 0)
    readonly property vector4d _shadowVec: (root.shadowEnabled && root.shadowRadius > 0 && root.shadowOpacity > 0) ? Qt.vector4d(root.shadowRadius, root.shadowOpacity, 0, 0) : Qt.vector4d(0, 0, 0, 0)
    readonly property vector4d _shadowColorVec: Qt.vector4d(root.shadowColor.r, root.shadowColor.g, root.shadowColor.b, root.shadowColor.a)
    readonly property vector4d _borderVec: (!root.liquidGlass && root.borderWidth > 0 && root.borderOpacity > 0) ? Qt.vector4d(root.borderWidth, root.borderOpacity, 0, 0) : Qt.vector4d(0, 0, 0, 0)
    readonly property vector4d _borderColorVec: Qt.vector4d(root.borderColor.r, root.borderColor.g, root.borderColor.b, root.borderColor.a)
    readonly property vector4d _sceneVec: Qt.vector4d(root.sceneOrigin.x, root.sceneOrigin.y, Math.max(1, root._screenW), Math.max(1, root._screenH))
    readonly property vector4d _lensVec: Qt.vector4d(Theming.liquidBevel, Theming.liquidDepth, Theming.liquidStrength, Theming.liquidDispersion)
    readonly property vector4d _domeVec: Qt.vector4d(Theming.liquidBulge, Theming.liquidAdapt, Theming.liquidTint, root._backdropReady ? 1 : 0)
    readonly property vector4d _sheenVec: Qt.vector4d(Theming.liquidEdgeColor.r, Theming.liquidEdgeColor.g, Theming.liquidEdgeColor.b, Theming.liquidEdgeLight * Theming.liquidRim)
    readonly property vector4d _rimVec: Qt.vector4d(Theming.liquidRimColor.r, Theming.liquidRimColor.g, Theming.liquidRimColor.b, Theming.liquidEdgeLine * Theming.liquidRim)
    readonly property vector4d _edgeLipVec: Qt.vector4d(Theming.liquidEdgeLipColor.r, Theming.liquidEdgeLipColor.g, Theming.liquidEdgeLipColor.b, Theming.liquidEdgeLip * Theming.liquidRim)
    readonly property vector4d _edgeGlassVec: Qt.vector4d(Theming.liquidEdgeWidth, root._devicePx, 0, 0)

    function _cornersEqual(a: var, b: var): bool {
        if (a === b)
            return true
        if (!a || !b)
            return false
        return a.tl === b.tl && a.tr === b.tr && a.br === b.br && a.bl === b.bl
    }

    function _joinsEqual(a: var, b: var): bool {
        if (a === b)
            return true
        if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length)
            return false
        for (let i = 0; i < a.length; i++) {
            if (a[i] !== b[i])
                return false
        }
        return true
    }

    function _shapesEqual(a: var, b: var): bool {
        const listA = a ?? []
        const listB = b ?? []
        if (listA === listB)
            return true
        if (listA.length !== listB.length)
            return false
        for (let i = 0; i < listA.length; i++) {
            const sa = listA[i]
            const sb = listB[i]
            if (sa === sb)
                continue
            if (!sa || !sb)
                return false
            if (sa.id !== sb.id || sa.x !== sb.x || sa.y !== sb.y || sa.width !== sb.width || sa.height !== sb.height || sa.radius !== sb.radius || sa.fuse !== sb.fuse || sa.material !== sb.material)
                return false
            if (!_cornersEqual(sa.corners, sb.corners) || !_joinsEqual(sa.joins, sb.joins))
                return false
        }
        return true
    }

    function _dentsEqual(a: var, b: var): bool {
        const listA = a ?? []
        const listB = b ?? []
        if (listA === listB)
            return true
        if (listA.length !== listB.length)
            return false
        for (let i = 0; i < listA.length; i++) {
            const da = listA[i]
            const db = listB[i]
            if (da === db)
                continue
            if (!da || !db)
                return false
            if (da.x !== db.x || da.y !== db.y || da.radius !== db.radius || da.depth !== db.depth)
                return false
        }
        return true
    }

    function _shapeDentEqual(a: var, b: var): bool {
        if (a === b)
            return true
        if (!a || !b)
            return false
        return a.x === b.x && a.y === b.y && a.radiusX === b.radiusX && a.radiusY === b.radiusY && a.depth === b.depth && a.target === b.target
    }

    function _computeFrameBounds(): vector4d {
        const w = root.width
        const h = root.height
        const loX = root.frameLeft <= 0 ? -2.0 : root.frameLeft
        const loY = root.frameTop <= 0 ? -2.0 : root.frameTop
        const hiX = root.frameRight <= 0 ? w + 2.0 : w - root.frameRight
        const hiY = root.frameBottom <= 0 ? h + 2.0 : h - root.frameBottom
        return Qt.vector4d((loX + hiX) * 0.5, (loY + hiY) * 0.5, Math.max((hiX - loX) * 0.5, 0), Math.max((hiY - loY) * 0.5, 0))
    }

    // Partition active strips and shapes into non-overlapping quads to avoid double-blending seams.
    function _computeQuads(shapeList: var, count: int): var {
        const w = Math.ceil(root.width)
        const h = Math.ceil(root.height)
        if (w <= 0 || h <= 0)
            return []
        if (!root.framed && count === 0)
            return []

        const pad = root._pad
        const rects = []

        if (root.framed) {
            const rIn = Math.max(0, root.frameRadius)
            const topH = root.frameTop > 0 ? Math.min(h, Math.ceil(root.frameTop + rIn + pad)) : 0
            const botH = root.frameBottom > 0 ? Math.min(h - topH, Math.ceil(root.frameBottom + rIn + pad)) : 0
            const midY = topH
            const midH = Math.max(0, h - topH - botH)
            const cornerExtra = (root.frameTop <= 0 || root.frameBottom <= 0) ? rIn : 0
            const leftW = (root.frameLeft > 0 && midH > 0) ? Math.min(w, Math.ceil(root.frameLeft + cornerExtra + pad)) : 0
            const rightW = (root.frameRight > 0 && midH > 0) ? Math.min(w - leftW, Math.ceil(root.frameRight + cornerExtra + pad)) : 0

            if (topH > 0)
                rects.push({
                    x: 0,
                    y: 0,
                    x2: w,
                    y2: topH
                })
            if (botH > 0)
                rects.push({
                    x: 0,
                    y: h - botH,
                    x2: w,
                    y2: h
                })
            if (leftW > 0)
                rects.push({
                    x: 0,
                    y: midY,
                    x2: leftW,
                    y2: midY + midH
                })
            if (rightW > 0)
                rects.push({
                    x: w - rightW,
                    y: midY,
                    x2: w,
                    y2: midY + midH
                })

            const dents = root._dentSnapshot
            const dentCount = Math.min(dents.length, 3)
            for (let i = 0; i < dentCount; i++) {
                const d = dents[i]
                if (!d || d.radius <= 0 || Math.abs(d.depth) <= 0.01)
                    continue
                const reachD = d.radius + pad
                const x1 = Math.max(0, Math.floor(d.x - reachD))
                const y1 = Math.max(0, Math.floor(d.y - reachD))
                const x2 = Math.min(w, Math.ceil(d.x + reachD))
                const y2 = Math.min(h, Math.ceil(d.y + reachD))
                if (x2 > x1 && y2 > y1)
                    rects.push({
                        x: x1,
                        y: y1,
                        x2: x2,
                        y2: y2
                    })
            }
        }

        const sd = root._shapeDentSnapshot
        const sdExtra = (sd && sd.depth < -0.01) ? Math.abs(sd.depth) : 0
        for (let i = 0; i < count; i++) {
            const s = shapeList[i]
            if (!s || s.width <= 0 || s.height <= 0)
                continue
            const shapeFuse = Number(s.fuse ?? root.smoothing)
            const shapePad = Math.max(root.reach, shapeFuse + 2) + root._shadowMargin + (sd && sd.target === s.id ? sdExtra : 0)
            const x1 = Math.max(0, Math.floor(s.x - shapePad))
            const y1 = Math.max(0, Math.floor(s.y - shapePad))
            const x2 = Math.min(w, Math.ceil(s.x + s.width + shapePad))
            const y2 = Math.min(h, Math.ceil(s.y + s.height + shapePad))
            if (x2 > x1 && y2 > y1)
                rects.push({
                    x: x1,
                    y: y1,
                    x2: x2,
                    y2: y2
                })
        }

        if (rects.length === 0)
            return []
        if (rects.length === 1)
            return [
                {
                    x: rects[0].x,
                    y: rects[0].y,
                    width: rects[0].x2 - rects[0].x,
                    height: rects[0].y2 - rects[0].y
                }
            ]

        const ySet = []
        for (let i = 0; i < rects.length; i++) {
            ySet.push(rects[i].y, rects[i].y2)
        }
        ySet.sort((a, b) => a - b)
        const ys = [ySet[0]]
        for (let i = 1; i < ySet.length; i++) {
            if (ySet[i] !== ySet[i - 1])
                ys.push(ySet[i])
        }

        const out = []
        let prevBand = []
        for (let b = 0; b < ys.length - 1; b++) {
            const yA = ys[b]
            const yB = ys[b + 1]
            if (yB <= yA)
                continue
            const spans = []
            for (let i = 0; i < rects.length; i++) {
                const r = rects[i]
                if (r.y <= yA && r.y2 >= yB)
                    spans.push({
                        x: r.x,
                        x2: r.x2
                    })
            }
            if (spans.length === 0) {
                prevBand = []
                continue
            }
            spans.sort((a, b) => a.x - b.x)
            const merged = [spans[0]]
            for (let i = 1; i < spans.length; i++) {
                const last = merged[merged.length - 1]
                if (spans[i].x <= last.x2)
                    last.x2 = Math.max(last.x2, spans[i].x2)
                else
                    merged.push(spans[i])
            }
            const curBand = []
            for (let i = 0; i < merged.length; i++) {
                const m = merged[i]
                const rw = m.x2 - m.x
                let mergedUp = false
                for (let p = 0; p < prevBand.length; p++) {
                    const prev = prevBand[p]
                    if (prev.x === m.x && prev.width === rw && prev.y + prev.height === yA) {
                        prev.height += yB - yA
                        curBand.push(prev)
                        mergedUp = true
                        break
                    }
                }
                if (!mergedUp) {
                    const q = {
                        x: m.x,
                        y: yA,
                        width: rw,
                        height: yB - yA
                    }
                    out.push(q)
                    curBand.push(q)
                }
            }
            prevBand = curBand
        }

        if (out.length > root._poolSize) {
            let minX = w
            let minY = h
            let maxX = 0
            let maxY = 0
            for (let i = 0; i < rects.length; i++) {
                const r = rects[i]
                if (r.x < minX)
                    minX = r.x
                if (r.y < minY)
                    minY = r.y
                if (r.x2 > maxX)
                    maxX = r.x2
                if (r.y2 > maxY)
                    maxY = r.y2
            }
            return [
                {
                    x: minX,
                    y: minY,
                    width: Math.max(0, maxX - minX),
                    height: Math.max(0, maxY - minY)
                }
            ]
        }
        return out
    }

    function _requestFrame() {
        const win = root.Window.window
        if (root.visible && win?.visible)
            win.update()
    }

    function _flushShapes(force: bool) {
        const nextShapes = root.shapes ?? []
        const nextDents = root.dents ?? []
        const shapesChanged = force || (root._shapesDirty && !root._shapesEqual(nextShapes, root._shapeSnapshot))
        const dentsChanged = force || (root._dentsDirty && !root._dentsEqual(nextDents, root._dentSnapshot))
        const shapeDentChanged = force || !root._shapeDentEqual(root.shapeDent, root._shapeDentSnapshot)
        const layoutChanged = force || root._layoutDirty

        root._shapesDirty = false
        root._dentsDirty = false
        root._layoutDirty = false

        if (!shapesChanged && !dentsChanged && !shapeDentChanged && !layoutChanged)
            return
        if (shapesChanged)
            root._shapeSnapshot = nextShapes
        if (dentsChanged)
            root._dentSnapshot = nextDents
        if (shapeDentChanged)
            root._shapeDentSnapshot = root.shapeDent

        const list = root._shapeSnapshot
        const n = Math.min(list.length, root.capacity)
        const dents = root._dentSnapshot
        const dentCount = Math.min(dents.length, 3)

        const quads = root._computeQuads(list, n)
        const quadCount = quads.length
        root._activeQuadCount = quadCount
        if (quadCount === 0)
            return
        const frameBounds = root._computeFrameBounds()
        const screenVec = Qt.vector4d(root.width, root.height, dentCount, 0)

        const index = {}
        let maxFuse = root.smoothing
        for (let i = 0; i < n; i++) {
            const s = list[i]
            if (s?.id !== undefined)
                index[s.id] = i
            const f = Number(s?.fuse ?? root.smoothing)
            if (f > maxFuse)
                maxFuse = f
        }
        const extentVec = Qt.vector4d(n, root.reach, root.smoothing, maxFuse)

        const zero = Qt.vector4d(0, 0, 0, 0)
        const geos = []
        const corners = []
        const links = []
        for (let i = 0; i < n; i++) {
            const s = list[i]
            if (!s) {
                geos.push(zero)
                corners.push(zero)
                links.push(zero)
                continue
            }
            geos.push(Qt.vector4d(s.x + s.width / 2, s.y + s.height / 2, s.width / 2, s.height / 2))
            const c = s.corners ?? {
                tl: s.radius ?? 0,
                tr: s.radius ?? 0,
                br: s.radius ?? 0,
                bl: s.radius ?? 0
            }
            corners.push(Qt.vector4d(c.tl, c.tr, c.br, c.bl))
            const joins = !s.joins ? [] : Array.isArray(s.joins) ? s.joins : [s.joins]
            let j0 = 0
            let j1 = 0
            if (joins[0])
                j0 = joins[0] === "frame" ? (root.framed ? -1 : 0) : (index[joins[0]] === undefined ? 0 : index[joins[0]] + 1)
            if (joins[1])
                j1 = joins[1] === "frame" ? (root.framed ? -1 : 0) : (index[joins[1]] === undefined ? 0 : index[joins[1]] + 1)
            links.push(Qt.vector4d(Number(s.fuse ?? root.smoothing), j0, j1, s.material ?? 0))
        }

        const sd = root._shapeDentSnapshot
        const sdVec = sd ? Qt.vector4d(sd.x, sd.y, sd.radiusX, sd.radiusY) : zero
        const sdDepth = sd ? sd.depth : 0
        const sdTarget = sd && index[sd.target] !== undefined ? index[sd.target] : -1

        const d0 = dentCount > 0 && dents[0] ? Qt.vector4d(dents[0].x, dents[0].y, dents[0].radius, dents[0].depth) : zero
        const d1 = dentCount > 1 && dents[1] ? Qt.vector4d(dents[1].x, dents[1].y, dents[1].radius, dents[1].depth) : zero
        const d2 = dentCount > 2 && dents[2] ? Qt.vector4d(dents[2].x, dents[2].y, dents[2].radius, dents[2].depth) : zero

        for (let q = 0; q < quadCount; q++) {
            const item = quadRepeater.itemAt(q)
            if (!item)
                continue
            const qr = quads[q]
            item.x = qr.x
            item.y = qr.y
            item.width = qr.width
            item.height = qr.height
            item.viewport = Qt.vector4d(qr.x, qr.y, qr.width, qr.height)
            item.frameBounds = frameBounds
            item.screen = screenVec
            item.extent = extentVec
            item.dent0 = d0
            item.dent1 = d1
            item.dent2 = d2
            item.shapeDent = sdVec
            item.shapeDentDepth = sdDepth
            item.shapeDentTarget = sdTarget

            for (let i = 0; i < n; i++) {
                item["shape" + i] = geos[i]
                item["corners" + i] = corners[i]
                item["link" + i] = links[i]
            }
        }
    }

    onShapesChanged: {
        root._shapesDirty = true
        root._requestFrame()
    }

    onDentsChanged: {
        root._dentsDirty = true
        root._requestFrame()
    }

    onShapeDentChanged: {
        root._requestFrame()
    }

    onWidthChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onHeightChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onFramedChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onFrameLeftChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onFrameTopChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onFrameRightChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onFrameBottomChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onFrameRadiusChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onSmoothingChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onShadowEnabledChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onShadowRadiusChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onShadowOpacityChanged: {
        root._layoutDirty = true
        root._requestFrame()
    }

    onVisibleChanged: {
        if (root.visible) {
            root._flushShapes(false)
            root._requestFrame()
        }
    }

    Component.onCompleted: {
        root._shapesDirty = true
        root._dentsDirty = true
        root._layoutDirty = true
        root._flushShapes(true)
    }

    Component.onDestruction: {
        if (root._lentBackdrop)
            MatusGlassBackdrops.unregister(root._lentBackdrop)
    }

    Connections {
        function onAfterAnimating() {
            root._flushShapes(false)
        }

        target: root.Window.window
    }

    Loader {
        id: backdropLoader

        active: root.liquidGlass && root.visible && root.backdropOverride === null && (root.providesBackdrop || root._sharedBackdrop === null) && root._wallpaperUrl !== ""
        onItemChanged: {
            if (!root.providesBackdrop)
                return
            if (backdropLoader.item)
                MatusGlassBackdrops.register(root._windowHost, backdropLoader.item)
            else
                MatusGlassBackdrops.unregister(root._lentBackdrop)
            root._lentBackdrop = backdropLoader.item
        }

        sourceComponent: MatusGlassSource {
            active: root.liquidGlass && root.visible
            preblur: true
            screen: root._windowScreen
            wallpaperUrl: root._wallpaperUrl
            blurMax: Theming.liquidBlurMax
        }
    }

    Item {
        id: noBackdrop

        width: 1
        height: 1
        visible: false
        layer.enabled: false
    }

    // Disjoint quad pool covering only active frame strips and shapes.
    Repeater {
        id: quadRepeater

        model: root._poolSize

        ShaderEffect {
            required property int index

            property vector4d viewport: Qt.vector4d(0, 0, 0, 0)
            property vector4d field: root._fieldVec
            property vector4d frameBounds: Qt.vector4d(0, 0, 0, 0)
            property vector4d screen: Qt.vector4d(0, 0, 0, 0)
            property vector4d tint: root._tintVec
            property vector4d floatTint: root._floatTintVec
            property vector4d blend: root._blendVec
            property vector4d extent: Qt.vector4d(0, root.reach, root.smoothing, 0)
            property vector4d shadow: root._shadowVec
            property vector4d shadowColor: root._shadowColorVec
            property vector4d border: root._borderVec
            property vector4d borderColor: root._borderColorVec
            property vector4d dent0: Qt.vector4d(0, 0, 0, 0)
            property vector4d dent1: Qt.vector4d(0, 0, 0, 0)
            property vector4d dent2: Qt.vector4d(0, 0, 0, 0)
            property vector4d shapeDent: Qt.vector4d(0, 0, 0, 0)
            property real shapeDentDepth: 0
            property real shapeDentTarget: -1
            property vector4d shape0: Qt.vector4d(0, 0, 0, 0)
            property vector4d shape1: Qt.vector4d(0, 0, 0, 0)
            property vector4d shape2: Qt.vector4d(0, 0, 0, 0)
            property vector4d shape3: Qt.vector4d(0, 0, 0, 0)
            property vector4d shape4: Qt.vector4d(0, 0, 0, 0)
            property vector4d shape5: Qt.vector4d(0, 0, 0, 0)
            property vector4d shape6: Qt.vector4d(0, 0, 0, 0)
            property vector4d shape7: Qt.vector4d(0, 0, 0, 0)
            property vector4d shape8: Qt.vector4d(0, 0, 0, 0)
            property vector4d shape9: Qt.vector4d(0, 0, 0, 0)
            property vector4d shape10: Qt.vector4d(0, 0, 0, 0)
            property vector4d shape11: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners0: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners1: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners2: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners3: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners4: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners5: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners6: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners7: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners8: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners9: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners10: Qt.vector4d(0, 0, 0, 0)
            property vector4d corners11: Qt.vector4d(0, 0, 0, 0)
            property vector4d link0: Qt.vector4d(0, 0, 0, 0)
            property vector4d link1: Qt.vector4d(0, 0, 0, 0)
            property vector4d link2: Qt.vector4d(0, 0, 0, 0)
            property vector4d link3: Qt.vector4d(0, 0, 0, 0)
            property vector4d link4: Qt.vector4d(0, 0, 0, 0)
            property vector4d link5: Qt.vector4d(0, 0, 0, 0)
            property vector4d link6: Qt.vector4d(0, 0, 0, 0)
            property vector4d link7: Qt.vector4d(0, 0, 0, 0)
            property vector4d link8: Qt.vector4d(0, 0, 0, 0)
            property vector4d link9: Qt.vector4d(0, 0, 0, 0)
            property vector4d link10: Qt.vector4d(0, 0, 0, 0)
            property vector4d link11: Qt.vector4d(0, 0, 0, 0)
            property vector4d scene: root._sceneVec
            property vector4d lens: root._lensVec
            property vector4d dome: root._domeVec
            property vector4d sheen: root._sheenVec
            property vector4d rim: root._rimVec
            property vector4d edgeLip: root._edgeLipVec
            property vector4d edgeGlass: root._edgeGlassVec
            property var backdrop: (root._backdropReady && root._backdropSource !== null && root._backdropSource.texture !== null) ? root._backdropSource.texture : noBackdrop

            visible: root.visible && index < root._activeQuadCount
            blending: true
            fragmentShader: Qt.resolvedUrl(root.liquidGlass ? "../../Shaders/qsb/blobfield_liquid.frag.qsb" : "../../Shaders/qsb/blobfield.frag.qsb")
        }
    }
}

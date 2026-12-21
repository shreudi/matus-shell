pragma ComponentBehavior: Bound

import "QuickToggleCatalog.js" as QuickToggleCatalog
import "QuickToggleLayout.js" as QuickToggleLayout
import QtQuick

// Transaction controller for quick-toggle reorder, resize, and layout persistence.
Item {
    id: root

    property var config: null
    property var persistedPages: []
    property int columns: 5
    property real cellWidth: 98
    property real cellHeight: 56
    property real spacing: 6
    property int maxRows: -1
    property var growToFit: null

    property bool active: false
    property string mode: "none"
    property string draggedId: ""
    property int sourcePage: -1
    property int targetPage: -1
    property int sourceIndex: -1
    property int targetIndex: -1
    property var draftPages: []
    property var originalPages: []
    property int candidateSizeW: 1
    property int candidateSizeH: 1
    property real resizePreviewBottom: 0

    // Stability thresholds
    property real reorderHysteresis: 0.25
    property int reorderSettleMs: 0
    property real reorderSettleTravel: 1.0
    readonly property var dragCellState: QuickToggleLayout.createDragCellState()

    signal draftChanged
    signal committed
    signal cancelled
    signal rejected(string reason)

    function clonePages(source) {
        const pages = source || []
        const cloned = JSON.parse(JSON.stringify(pages))
        return cloned.length > 0 ? cloned : [[]]
    }

    function clearTransaction() {
        active = false
        mode = "none"
        draggedId = ""
        sourcePage = -1
        targetPage = -1
        sourceIndex = -1
        targetIndex = -1
        candidateSizeW = 1
        candidateSizeH = 1
        resizePreviewBottom = 0
        draftPages = []
        originalPages = []
        QuickToggleLayout.resetDragCellState(dragCellState)
    }

    function beginTransaction(transactionMode) {
        const source = (root.config && root.config.pages !== undefined) ? root.config.pages : root.persistedPages
        originalPages = clonePages(source)
        draftPages = clonePages(source)
        active = true
        mode = transactionMode
    }

    function findItemInPages(pages, id) {
        for (let pageIndex = 0; pageIndex < pages.length; pageIndex++) {
            const page = pages[pageIndex] || []
            const index = QuickToggleLayout.findItem(page, id)
            if (index >= 0)
                return {
                    "page": pageIndex,
                    "index": index
                }
        }
        return {
            "page": -1,
            "index": -1
        }
    }

    function beginReorder(id, pageIndex) {
        if (typeof id !== "string" || id.length === 0)
            return false
        beginTransaction("reorder")
        const location = findItemInPages(draftPages, id)
        if (pageIndex >= 0 && pageIndex < draftPages.length && location.page !== pageIndex) {
            clearTransaction()
            rejected("reorder source item is not on the requested page")
            return false
        }
        if (location.page < 0) {
            clearTransaction()
            rejected("reorder source item does not exist")
            return false
        }
        draggedId = id
        sourcePage = location.page
        targetPage = location.page
        sourceIndex = location.index
        targetIndex = location.index
        QuickToggleLayout.resetDragCellState(dragCellState)
        return true
    }

    function previewReorder(pageIndex, index) {
        if (!active || mode !== "reorder" || draggedId.length === 0)
            return false
        if (pageIndex < 0 || pageIndex >= draftPages.length)
            return false

        const location = findItemInPages(draftPages, draggedId)
        if (location.page < 0)
            return false
        let target = Math.max(0, Math.min(Number(index), (draftPages[pageIndex] || []).length))
        if (!isFinite(target))
            target = (draftPages[pageIndex] || []).length
        target = Math.floor(target)

        if (location.page === pageIndex) {
            if (target > location.index)
                target--
            target = Math.max(0, Math.min(target, Math.max(0, draftPages[pageIndex].length - 1)))
            if (target === location.index) {
                targetPage = pageIndex
                targetIndex = target
                return false
            }
        } else {
            target = Math.max(0, Math.min(target, draftPages[pageIndex].length))
        }

        const pages = clonePages(draftPages)
        const item = pages[location.page].splice(location.index, 1)[0]
        pages[pageIndex].splice(target, 0, item)
        draftPages = pages
        targetPage = pageIndex
        targetIndex = target
        draftChanged()
        return true
    }

    function previewReorderAt(pageIndex, pointerX, pointerY, metricsOrCellWidth, cellHeight, spacing, compactHeight, compactTypes) {
        if (!active || mode !== "reorder")
            return false
        if (pageIndex < 0 || pageIndex >= draftPages.length)
            return false

        const page = draftPages[pageIndex] || []
        const draggedIndex = QuickToggleLayout.findItem(page, draggedId)
        if (draggedIndex < 0)
            return false
        const size = QuickToggleLayout.itemSize(page[draggedIndex])

        let cw = root.cellWidth
        let ch = root.cellHeight
        let sp = root.spacing
        let compH = 0
        let compTypes = null
        if (metricsOrCellWidth && typeof metricsOrCellWidth === "object") {
            cw = metricsOrCellWidth.cellWidth || metricsOrCellWidth.baseCellWidth || cw
            ch = metricsOrCellWidth.cellHeight || metricsOrCellWidth.baseCellHeight || ch
            sp = (metricsOrCellWidth.spacing !== undefined) ? metricsOrCellWidth.spacing : sp
            compH = metricsOrCellWidth.compactHeight || metricsOrCellWidth.compactRowHeight || 0
            compTypes = metricsOrCellWidth.compactTypes || metricsOrCellWidth.compactToggleTypes || null
        } else {
            cw = metricsOrCellWidth || cw
            ch = cellHeight || ch
            sp = (spacing !== undefined) ? spacing : sp
            compH = compactHeight || 0
            compTypes = compactTypes || null
        }

        let rowHeights = null
        if (compH > 0 && compTypes && compTypes.length > 0) {
            for (let ci = 0; ci < page.length; ci++) {
                if (page[ci] && compTypes.indexOf(page[ci].type) !== -1) {
                    rowHeights = QuickToggleLayout.rowPixelHeights(QuickToggleLayout.pack(page, root.columns, cw, ch, sp), ch, sp, compH, compTypes)
                    break
                }
            }
        }

        const cell = QuickToggleLayout.resolveDragCell({
            "pointerX": pointerX,
            "pointerY": pointerY,
            "columns": root.columns,
            "columnSpan": size.width,
            "rowSpan": size.height,
            "cellWidth": cw,
            "cellHeight": ch,
            "spacing": sp,
            "rowHeights": rowHeights
        }, dragCellState, {
            "hysteresis": root.reorderHysteresis,
            "settleMs": root.reorderSettleMs,
            "settleTravel": root.reorderSettleTravel,
            "now": Date.now()
        })
        if (!cell.accepted) {
            if (cell.locked)
                QuickToggleLayout.deferDragCell(dragCellState, cell)
            return false
        }

        const moved = applyDragCell(pageIndex, page, cell.row, cell.column)
        QuickToggleLayout.acceptDragCell(dragCellState, cell, pointerX, pointerY, Date.now(), moved)
        return moved
    }

    function applyDragCell(pageIndex, page, row, column) {
        const packed = QuickToggleLayout.pack(page, root.columns, root.cellWidth, root.cellHeight, root.spacing)
        return previewReorder(pageIndex, QuickToggleLayout.findInsertionIndex(packed.items, row, column, draggedId, root.columns, root.cellWidth, root.spacing))
    }

    function flushPendingReorder(pageIndex) {
        if (!active || mode !== "reorder" || !dragCellState.pendingValid)
            return false
        if (pageIndex < 0 || pageIndex >= draftPages.length)
            return false
        const page = draftPages[pageIndex] || []
        if (QuickToggleLayout.findItem(page, draggedId) < 0)
            return false
        const row = dragCellState.pendingRow
        const column = dragCellState.pendingColumn
        dragCellState.pendingValid = false
        return applyDragCell(pageIndex, page, row, column)
    }

    function moveToPage(pageIndex, index) {
        return previewReorder(pageIndex, index === undefined ? (draftPages[pageIndex] || []).length : index)
    }

    function setTargetPage(pageIndex) {
        if (!active || mode !== "reorder" || pageIndex < 0 || pageIndex >= draftPages.length)
            return false
        if (targetPage !== pageIndex)
            QuickToggleLayout.resetDragCellState(dragCellState)
        targetPage = pageIndex
        return true
    }

    function beginResize(id, pageIndex) {
        if (!beginReorder(id, pageIndex))
            return false
        mode = "resize"
        const location = findItemInPages(draftPages, draggedId)
        const data = draftPages[location.page][location.index]
        const normalized = QuickToggleCatalog.normalizeSize(data.type, data.sizeW, data.sizeH, root.columns)
        candidateSizeW = normalized[0]
        candidateSizeH = normalized[1]
        return true
    }

    function previewResize(width, height) {
        if (!active || mode !== "resize" || draggedId.length === 0)
            return false
        const location = findItemInPages(draftPages, draggedId)
        if (location.page < 0)
            return false
        const data = draftPages[location.page][location.index]
        const normalized = QuickToggleCatalog.normalizeSize(data.type, width, height, root.columns)
        if (normalized[0] === candidateSizeW && normalized[1] === candidateSizeH)
            return false

        candidateSizeW = normalized[0]
        candidateSizeH = normalized[1]
        const pages = clonePages(draftPages)
        pages[location.page][location.index].sizeW = candidateSizeW
        pages[location.page][location.index].sizeH = candidateSizeH
        draftPages = pages
        draftChanged()
        return true
    }

    function validatePages(pages, overrideMaxRows) {
        const sourcePages = QuickToggleLayout.toArray(pages)
        if (sourcePages.length < 1)
            return false
        const effectiveMaxRows = (overrideMaxRows !== undefined && overrideMaxRows !== null) ? overrideMaxRows : root.maxRows
        const ids = Object.create(null)
        for (let pageIndex = 0; pageIndex < sourcePages.length; pageIndex++) {
            const page = QuickToggleLayout.toArray(sourcePages[pageIndex])
            for (let index = 0; index < page.length; index++) {
                const data = page[index]
                if (!data || typeof data.id !== "string" || data.id.length === 0 || typeof data.type !== "string")
                    return false
                if (ids[data.id])
                    return false
                ids[data.id] = true
                if (!QuickToggleCatalog.isSizeAllowed(data.type, data.sizeW, data.sizeH, root.columns) && QuickToggleCatalog.hasType(data.type))
                    return false
            }
            if (effectiveMaxRows > 0) {
                const packed = QuickToggleLayout.pack(page, root.columns, root.cellWidth, root.cellHeight, root.spacing)
                if (packed.rowsUsed > effectiveMaxRows)
                    return false
            }
        }
        return true
    }

    function normalizedPages(pages) {
        return QuickToggleCatalog.normalizePages(pages, root.columns)
    }

    function samePages(left, right) {
        return JSON.stringify(left) === JSON.stringify(right)
    }

    function persist(pages) {
        let normalized = normalizedPages(pages)
        if (!validatePages(normalized)) {
            let grew = false
            if (typeof root.growToFit === "function") {
                grew = Boolean(root.growToFit(normalized))
                if (grew)
                    normalized = normalizedPages(pages)
            }
            if (!grew && !validatePages(normalized)) {
                rejected("refusing to persist invalid quick-toggle pages")
                return false
            } else if (grew && !validatePages(normalized, -1)) {
                rejected("refusing to persist invalid quick-toggle pages")
                return false
            }
        }
        const currentSource = root.config && root.config.pages !== undefined ? root.config.pages : root.persistedPages
        const current = normalizedPages(currentSource)
        if (samePages(current, normalized)) {
            clearTransaction()
            return true
        }
        if (!root.config) {
            rejected("quick-toggle config target is unavailable")
            return false
        }
        root.config.pages = normalized
        clearTransaction()
        committed()
        return true
    }

    function commitReorder() {
        if (!active || mode !== "reorder")
            return false
        flushPendingReorder(targetPage)
        if (targetPage >= 0 && targetPage !== sourcePage) {
            const location = findItemInPages(draftPages, draggedId)
            if (location.page !== targetPage)
                moveToPage(targetPage)
        }
        return persist(draftPages)
    }

    function commitResize() {
        if (!active || mode !== "resize")
            return false
        return persist(draftPages)
    }

    function cancel() {
        if (!active)
            return false
        clearTransaction()
        cancelled()
        return true
    }

    function updateOrPersist(mutator) {
        const source = active ? draftPages : (root.config && root.config.pages !== undefined ? root.config.pages : root.persistedPages)
        const pages = clonePages(source)
        mutator(pages)
        if (active) {
            draftPages = normalizedPages(pages)
            draftChanged()
            return true
        }
        return persist(pages)
    }

    function addToggle(type, pageIndex) {
        if (!QuickToggleCatalog.hasType(type) || pageIndex < 0)
            return false
        const mutator = function (pages) {
            if (!pages || pages.length === 0)
                pages.push([])
            const target = Math.max(0, Math.min(pageIndex, pages.length - 1))
            if (findItemInPages(pages, type).page >= 0)
                return
            pages[target].push(QuickToggleCatalog.item(type, type, undefined, undefined, root.columns))
        }
        return updateOrPersist(mutator)
    }

    function removeToggle(id) {
        if (typeof id !== "string" || id.length === 0)
            return false
        return updateOrPersist(function (pages) {
            const location = findItemInPages(pages, id)
            if (location.page >= 0)
                pages[location.page].splice(location.index, 1)
        })
    }

    function addPage() {
        const result = updateOrPersist(function (pages) {
            pages.push([])
        })
        if (result) {
            const pages = active ? draftPages : (root.config && root.config.pages !== undefined ? root.config.pages : root.persistedPages)
            targetPage = pages.length - 1
        }
        return result
    }

    function removePage(pageIndex) {
        if (pageIndex < 0)
            return false
        const sourcePages = root.config && root.config.pages !== undefined ? root.config.pages : root.persistedPages
        const pageCount = active ? draftPages.length : sourcePages.length
        if (pageCount <= 1 || pageIndex >= pageCount)
            return false
        return updateOrPersist(function (pages) {
            pages.splice(pageIndex, 1)
        })
    }

    Component.onDestruction: {
        if (active)
            clearTransaction()
    }
}

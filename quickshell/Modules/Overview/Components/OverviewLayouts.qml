pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell

// Shared geometry helpers and motion/visual constants for overview thumbnails.
Singleton {
    id: root

    readonly property real riseSeed: 0.14
    readonly property real hoverScale: 1.02
    readonly property real pressScale: 0.97
    readonly property real badgeOpacity: 0.4
    readonly property real dimmedChromeOpacity: 0.6
    readonly property real dimOpacity: 0.45
    readonly property real settleThreshold: 0.9
    readonly property real gestureVelocityWeight: 0.18

    function mix(from: real, to: real, t: real): real {
        return from + (to - from) * t
    }

    // Scrolling columns live outside the monitor: keep partially visible ones in place, park the rest just past the nearest edge
    function edgeClamp(raw: real, size: real, extent: real, fallback: real): real {
        if (extent <= 0)
            return fallback
        if (raw + size > 0 && raw < extent)
            return raw
        return raw < 0 ? -size : extent
    }

    function landing(raw: real, size: real, extent: real): real {
        if (extent <= 0 || (raw >= 0 && raw + size <= extent))
            return raw
        return (extent - size) / 2
    }

    function doLayout(windowList, outerWidth: real, outerHeight: real, gap: real, offsetX: real, offsetY: real) {
        const count = windowList.length
        if (count === 0 || outerWidth <= 0 || outerHeight <= 0)
            return []

        const usableW = outerWidth * 0.94
        const usableH = outerHeight * 0.90
        const targetAspect = 16.0 / 9.0
        const offX = offsetX || 0
        const offY = offsetY || 0

        let bestCols = 1
        let bestRows = 1
        let bestScale = 0

        for (let cols = 1; cols <= count; cols++) {
            const rows = Math.ceil(count / cols)
            const availW = usableW - gap * (cols - 1)
            const availH = usableH - gap * (rows - 1)

            if (availW <= 0 || availH <= 0)
                continue
            const cellW = availW / cols
            const cellH = availH / rows
            const scale = Math.min(cellW / targetAspect, cellH / 1.0)

            if (scale > bestScale) {
                bestScale = scale
                bestCols = cols
                bestRows = rows
            }
        }

        const finalAvailW = usableW - gap * (bestCols - 1)
        const finalAvailH = usableH - gap * (bestRows - 1)
        const maxCellW = finalAvailW / bestCols
        const maxCellH = finalAvailH / bestRows

        const totalGridH = bestRows * maxCellH + (bestRows - 1) * gap
        const startOffsetY = (outerHeight - totalGridH) / 2

        const result = []

        for (let r = 0; r < bestRows; r++) {
            const rowItems = []
            const startIndex = r * bestCols
            const endIndex = Math.min(startIndex + bestCols, count)

            if (startIndex >= count)
                break
            let totalRowW = 0

            for (let i = startIndex; i < endIndex; i++) {
                const item = windowList[i]
                const w0 = (item.width && item.width > 0) ? item.width : 100
                const h0 = (item.height && item.height > 0) ? item.height : 100
                const scale = Math.min(maxCellW / w0, maxCellH / h0)
                const thumbW = Math.round(w0 * scale)
                const thumbH = Math.round(h0 * scale)

                rowItems.push({
                    originalItem: item,
                    width: thumbW,
                    height: thumbH,
                    index: i
                })
                totalRowW += thumbW
            }

            if (rowItems.length > 1)
                totalRowW += (rowItems.length - 1) * gap

            let currentX = Math.round((outerWidth - totalRowW) / 2)
            const cellY = Math.round(startOffsetY + r * (maxCellH + gap))

            for (let k = 0; k < rowItems.length; k++) {
                const rItem = rowItems[k]
                const currentY = Math.round(cellY + (maxCellH - rItem.height) / 2)

                result.push({
                    address: (rItem.originalItem.win && rItem.originalItem.win.address) ? rItem.originalItem.win.address : ("idx_" + rItem.index),
                    win: rItem.originalItem.win,
                    x: offX + currentX,
                    y: offY + currentY,
                    width: rItem.width,
                    height: rItem.height,
                    workspaceId: rItem.originalItem.workspaceId,
                    workspaceName: rItem.originalItem.workspaceName,
                    isSpecial: rItem.originalItem.isSpecial,
                    isOnScreen: rItem.originalItem.isOnScreen,
                    lastIpcObject: rItem.originalItem.lastIpcObject
                })
                currentX += rItem.width + gap
            }
        }

        return result
    }
}

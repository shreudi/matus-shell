.pragma library

const gap = 16

function gridStep(canvasWidth, canvasHeight) {
    if (canvasWidth <= 0 || canvasHeight <= 0)
        return {
            x: 0,
            y: 0
        }
    const aspect = canvasWidth / canvasHeight
    const majorRows = (aspect >= 1.55 && aspect <= 1.68) ? 10 : 9
    const majorCols = Math.max(2, Math.round(majorRows * aspect))
    const subDivs = 4
    return {
        x: canvasWidth / (majorCols * subDivs),
        y: canvasHeight / (majorRows * subDivs)
    }
}

function snapAxis(visualPos, visualSize, canvasExtent, otherIntervals, tolerance, gridSize) {
    const minVal = 0
    const maxVal = Math.max(0, canvasExtent - visualSize)
    const clampedPos = Math.max(minVal, Math.min(maxVal, visualPos))

    if (tolerance <= 0) {
        return {
            value: clampedPos,
            guide: -1
        }
    }

    const baseVal = (gridSize > 0) ? Math.max(minVal, Math.min(maxVal, Math.round(visualPos / gridSize) * gridSize)) : clampedPos
    let bestVal = baseVal
    let bestGuide = -1
    let bestDist = tolerance

    function consider(target, offset) {
        const candidate = target - offset
        if (candidate < minVal || candidate > maxVal)
            return
        const dist = Math.abs(candidate - visualPos)
        if (dist <= bestDist) {
            bestDist = dist
            bestVal = candidate
            bestGuide = target
        }
    }

    consider(canvasExtent / 2, visualSize / 2)

    if (otherIntervals) {
        for (let i = 0; i < otherIntervals.length; i++) {
            const start = otherIntervals[i][0]
            const length = otherIntervals[i][1]
            consider(start, 0)
            consider(start + length, visualSize)
            consider(start + length / 2, visualSize / 2)
            consider(start + length + gap, 0)
            consider(start - gap, visualSize)
        }
    }

    return {
        value: bestVal,
        guide: bestGuide
    }
}

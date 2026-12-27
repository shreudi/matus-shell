.pragma library

// Motion math for the blob-field jelly.

// Close-slap gate: arms slap springs only early in a close.
var closeSlapGate = 0.35

// Slap-class tuning (clamped from 0.08/0.35 after testing).
var slapGain = 0.04
var slapMaxStretch = 0.2

// Deep-slap dent tuning for drawer and Hub miniature closes.
var deepSlapGain = 0.08
var deepSlapMaxStretch = 0.35

// Front-loaded clamp so the blob reaches full extent before the driver settles.
function jellyExtent(extent, fuse, progress) {
    const p = Math.max(0, progress)
    return Math.min(extent, (extent + fuse) * p)
}

// Blend reaches full scale once extent covers half the fuse bleed.
function fuseScale(extent, fuse) {
    return Math.min(1, extent / Math.max(1, fuse / 2))
}

// Flattens corners into the frame below 30% reveal (junction squaring).
function cornerFlatten(progress) {
    return Math.min(1, Math.max(0, progress) / 0.3)
}

// Ramps 0 → -1 over the final `threshold` of a close; 0 otherwise.
function closeDrive(open, progress, threshold = 0.15) {
    return !open && progress <= threshold ? progress / threshold - 1 : 0
}

// Band slap descriptor scaled from band thickness; null at rest.
function dent(cx, cy, reach, bandThickness, stretch) {
    const depth = (stretch - 1) * bandThickness * 4
    if (Math.abs(depth) <= 0.5)
        return null
    return {
        x: cx,
        y: cy,
        radius: reach,
        depth: depth
    }
}

function deform(deforms, key) {
    return deforms ? deforms[key] : Qt.matrix4x4()
}

// Squash/stretch silhouette rect along its motion axis, pinning the bezel edge.
// Optional crossPin: 0 = centered (default), -1 = pin start (left/top), 1 = pin end (right/bottom).
function rectFor(rect, motionVertical, stretch, atStart, compress, crossPin) {
    if (stretch === 1)
        return Qt.rect(rect.x, rect.y, rect.width, rect.height)
    const c = compress === false ? 1 : 1 / stretch
    if (motionVertical) {
        const w = rect.width * c
        const h = rect.height * stretch
        const x = crossPin === -1 ? rect.x : (crossPin === 1 ? rect.x + rect.width - w : rect.x + (rect.width - w) / 2)
        return Qt.rect(x, atStart ? rect.y : rect.y + rect.height - h, w, h)
    }
    const w = rect.width * stretch
    const h = rect.height * c
    const y = crossPin === -1 ? rect.y : (crossPin === 1 ? rect.y + rect.height - h : rect.y + (rect.height - h) / 2)
    return Qt.rect(atStart ? rect.x : rect.x + rect.width - w, y, w, h)
}

function matrixFor(width, height, motionVertical, atStart, compress, stretch, crossPin) {
    if (stretch === 1)
        return Qt.matrix4x4()
    const c = compress === false ? 1 : 1 / stretch
    if (motionVertical) {
        const tx = crossPin === -1 ? 0 : (crossPin === 1 ? width * (1 - c) : (width / 2) * (1 - c))
        const ty = atStart ? 0 : height * (1 - stretch)
        return Qt.matrix4x4(c, 0, 0, tx, 0, stretch, 0, ty, 0, 0, 1, 0, 0, 0, 0, 1)
    }
    const ty = crossPin === -1 ? 0 : (crossPin === 1 ? height * (1 - c) : (height / 2) * (1 - c))
    const tx = atStart ? 0 : width * (1 - stretch)
    return Qt.matrix4x4(stretch, 0, 0, tx, 0, c, 0, ty, 0, 0, 1, 0, 0, 0, 0, 1)
}

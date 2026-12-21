// Shared equality helpers for hot-path change-detection guards (allocation-free).

// Identity (===) comparison of flat arrays.
function flatArrayEqual(a, b) {
    if (a === b)
        return true
    if (!a || !b || a.length !== b.length)
        return false
    for (let i = 0; i < a.length; i++) {
        if (a[i] !== b[i])
            return false
    }
    return true
}

// Full-key comparison of two plain objects, key-order-insensitive (JSON.stringify semantics without the allocation).
function objectEqual(a, b) {
    if (a === b)
        return true
    if (!a || !b)
        return false
    for (const k in a) {
        if (a[k] !== b[k])
            return false
    }
    for (const k in b) {
        if (a[k] !== b[k])
            return false
    }
    return true
}

// Flat array of plain objects compared element-wise by full key.
function objectArrayEqual(a, b) {
    if (a === b)
        return true
    if (!a || !b || a.length !== b.length)
        return false
    for (let i = 0; i < a.length; i++) {
        if (!objectEqual(a[i], b[i]))
            return false
    }
    return true
}

// Nested page lists (array of arrays of plain objects), e.g. QuickToggleCatalog.normalizePages output.
function pageListsEqual(a, b) {
    if (a === b)
        return true
    if (!a || !b || a.length !== b.length)
        return false
    for (let p = 0; p < a.length; p++) {
        if (!objectArrayEqual(a[p], b[p]))
            return false
    }
    return true
}

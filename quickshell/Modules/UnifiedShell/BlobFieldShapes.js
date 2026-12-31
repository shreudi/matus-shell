.pragma library

// Mirrors BarGeometry.Orientation values (a .pragma library cannot import QML enums)
const Horizontal = 0
const Vertical = 1

// Bezel-side corners 0, free corners radius.
function edgeCorners(orientation, atStart, radius) {
    if (orientation === Vertical)
        return atStart ? {
            tl: 0,
            tr: radius,
            br: radius,
            bl: 0
        } : {
            tl: radius,
            tr: 0,
            br: 0,
            bl: radius
        }
    return atStart ? {
        tl: 0,
        tr: 0,
        br: radius,
        bl: radius
    } : {
        tl: radius,
        tr: radius,
        br: 0,
        bl: 0
    }
}

function zeroCorners() {
    return {
        tl: 0,
        tr: 0,
        br: 0,
        bl: 0
    }
}

function edgeShape(id, rect, material) {
    return {
        id: id,
        x: rect.x,
        y: rect.y,
        width: rect.width,
        height: rect.height,
        corners: zeroCorners(),
        material: material ?? 0
    }
}

// Main body descriptor for a feeder's silhouette rect. props: joins/fuse/material.
function bodyShape(id, rect, corners, props) {
    return {
        id: id,
        x: rect.x,
        y: rect.y,
        width: rect.width,
        height: rect.height,
        corners: corners,
        joins: props?.joins,
        fuse: props?.fuse,
        material: props?.material ?? 0
    }
}

// Capsule descriptor with uniform radius = height / 2.
function pillShape(id, rect, props) {
    const r = rect.height / 2
    return bodyShape(id, rect, {
        tl: r,
        tr: r,
        br: r,
        bl: r
    }, props)
}

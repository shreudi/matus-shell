// Pure edit-mode geometry and history helpers.
.pragma library

var undoLimit = 50
var minCardScale = 0.35
var maxCardScale = 0.86

// Shrunken desktop card rect beside the floating drawer (left) and toolbar band (top).
function viewportGeometry(input) {
    var drawerGap = input.drawerGap !== undefined ? input.drawerGap : 16
    var availW = input.screenWidth - input.insetLeft - input.insetRight - input.drawerWidth - drawerGap - 2 * input.margin
    var availH = input.screenHeight - input.insetTop - input.insetBottom - input.toolbarBand - 2 * input.margin
    if (availW < 50)
        availW = 50
    if (availH < 50)
        availH = 50

    var scale = Math.min(1.0, availW / input.screenWidth, availH / input.screenHeight)
    scale = Math.max(minCardScale, Math.min(maxCardScale, scale))

    var width = Math.round(input.screenWidth * scale)
    var height = Math.round(input.screenHeight * scale)

    var topBound = input.insetTop + input.toolbarBand + input.margin
    var bottomBound = input.screenHeight - input.insetBottom - input.margin
    var y = Math.round(topBound + Math.max(0, (bottomBound - topBound - height) / 2))

    var usableLeft = input.insetLeft + input.margin
    var usableRight = input.screenWidth - input.insetRight - input.margin
    var usableW = Math.max(0, usableRight - usableLeft)
    var centerX = Math.round(usableLeft + Math.max(0, (usableW - width) / 2))
    // Flush drawer pins to the inset corner; otherwise center drawer+card as a unit.
    var flushDrawer = input.flushDrawer === true
    var drawerX = flushDrawer ? input.insetLeft : Math.round(usableLeft + Math.max(0, (usableW - (width + drawerGap + input.drawerWidth)) / 2))
    var shiftedX = drawerX + input.drawerWidth + drawerGap
    var drawerY = flushDrawer ? input.insetTop : topBound
    var drawerHeight = flushDrawer ? Math.max(0, input.screenHeight - input.insetTop - input.insetBottom) : Math.max(0, bottomBound - topBound)

    return {
        scale: scale,
        x: centerX,
        centerX: centerX,
        shiftedX: shiftedX,
        y: y,
        width: width,
        height: height,
        drawerWidth: input.drawerWidth,
        drawerGap: drawerGap,
        drawerX: drawerX,
        drawerY: drawerY,
        drawerHeight: drawerHeight,
        toolbarBand: input.toolbarBand
    }
}

function cardX(geometry, drawerT) {
    var d = drawerT !== undefined ? drawerT : 0
    return geometry.centerX + (geometry.shiftedX - geometry.centerX) * d
}

// Fullscreen canvas transform interpolating from identity to the card placement.
function atProgress(geometry, t, drawerT) {
    var targetX = cardX(geometry, drawerT)
    return {
        scale: 1.0 + (geometry.scale - 1.0) * t,
        x: targetX * t,
        y: geometry.y * t
    }
}

// Local slice of the left-to-right edit-mode sweep for an item at centreX.
function revealAt(reveal, centreX, spanW, band) {
    if (reveal <= 0)
        return 0
    if (spanW <= 0)
        return Math.min(1, reveal)
    var b = band !== undefined ? band : 0.45
    var nx = centreX / spanW
    if (reveal >= 1 && nx <= 1)
        return 1
    return Math.max(0, Math.min(1, (reveal * (1 + b) - nx) / b))
}

// History stacks are reassigned, never mutated (property change notifications).
function undoPush(stack, entry) {
    var next = stack.slice()
    next.push(entry)
    if (next.length > undoLimit)
        next.shift()
    return next
}

function undoPop(stack) {
    if (stack.length === 0)
        return {
            stack: stack,
            entry: null
        }
    var next = stack.slice()
    return {
        stack: next,
        entry: next.pop()
    }
}

// Anchors panel beside rect (opposite screen half), clamped within window.
function anchorBeside(rect, panelW, panelH, winW, winH, spacingGap) {
    var gap = spacingGap !== undefined ? spacingGap : 8
    var x = rect.x + rect.width / 2 <= winW / 2 ? rect.x + rect.width + gap : rect.x - panelW - gap
    x = Math.min(Math.max(x, gap), Math.max(gap, winW - panelW - gap))
    var y = Math.min(Math.max(rect.y, gap), Math.max(gap, winH - panelH - gap))
    return {
        x: Math.round(x),
        y: Math.round(y)
    }
}

// Escape precedence ladder: first match wins.
function resolveEscape(state) {
    if (state.widgetMenuOpen)
        return "closeWidgetMenu"
    if (state.drawerOpen)
        return "closeDrawer"
    if (state.selectionActive)
        return "clearSelection"
    return "exit"
}

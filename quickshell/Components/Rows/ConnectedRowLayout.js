.pragma library

var _pending = []
var _scheduled = false

function schedule(container, defer) {
    if (!container)
        return
    if (_pending.indexOf(container) === -1)
        _pending.push(container)
    if (_scheduled)
        return
    _scheduled = true
    defer(flush)
}

function flush() {
    _scheduled = false
    var batch = _pending
    _pending = []
    for (var i = 0; i < batch.length; i++)
        layoutContainer(batch[i])
}

function layoutContainer(container) {
    if (!container || !container.children)
        return
    var children = container.children
    var run = []
    for (var i = 0; i < children.length; i++) {
        var child = children[i]
        if (!child || !child.visible)
            continue
        if (child._isConnectedRect !== true || !child.connected) {
            assignRun(run)
            run = []
            continue
        }
        // Respect explicit group boundaries when two groups sit adjacent without a header.
        if (child.first && run.length > 0) {
            assignRun(run)
            run = []
        }
        run.push(child)
        if (child.last) {
            assignRun(run)
            run = []
        }
    }
    assignRun(run)
}

function assignRun(run) {
    for (var i = 0; i < run.length; i++) {
        var row = run[i]
        row._prevRow = i > 0 ? run[i - 1] : null
        row._nextRow = i < run.length - 1 ? run[i + 1] : null
    }
}

.pragma library

// Entry-list ops shared by Images/Sticker settings; callers own config root, enabled flag, log lines.
function entryFileName(entry) {
    var p = entry.path || ""
    return p !== "" ? p.split("/").pop() : "No image selected (showing placeholder)"
}

function commitEntry(entries, id, patch) {
    var arr = (entries || []).slice()
    for (let i = 0; i < arr.length; i++) {
        if (arr[i].id === id)
            arr[i] = Object.assign({}, arr[i], patch)
    }
    return arr
}

function addEntry(entries, id, fields) {
    var arr = (entries || []).slice()
    arr.push(Object.assign({
        id: id
    }, fields))
    return arr
}

function removeEntry(entries, id) {
    return (entries || []).filter(e => e.id !== id)
}

function makeId(counter) {
    return Date.now().toString(36) + "_" + counter.toString(36)
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell.Io
import qs.Core

// Persistent checklist tasks and trash, saved via debounced FileView writes.
Item {
    id: root

    property var tasks: []
    property var trash: []
    // Maintained incrementally at mutation sites to avoid two O(n) filter passes per tasks update.
    property int doneCount: 0
    property int activeCount: 0
    readonly property int trashCount: trash.length

    property int _idCounter: 0
    // False until clean load or first create so a corrupt file is never overwritten.
    property bool _canSave: false

    // New tasks land on top so the freshest item is always visible first.
    function addTask(text, due) {
        const trimmed = (text || "").trim()
        if (trimmed === "")
            return
        const str = trimmed + Date.now()
        let hash = 0
        for (let i = 0; i < str.length; i++) {
            hash = ((hash << 5) - hash) + str.charCodeAt(i)
            hash |= 0
        }
        root.tasks = [
            {
                id: makeId(),
                text: trimmed,
                done: false,
                due: due || "",
                createdAt: Date.now(),
                shapeIndex: Math.abs(hash)
            }
        ].concat(root.tasks)
        root.activeCount++
        save()
    }

    function toggleTask(id) {
        const inTrash = root.trash.find(t => t.id === id)
        if (inTrash) {
            root.restoreTask(id)
            return
        }
        const target = root.tasks.find(t => t.id === id)
        if (target) {
            if (target.done) {
                root.doneCount--
                root.activeCount++
            } else {
                root.doneCount++
                root.activeCount--
            }
        }
        root.tasks = root.tasks.map(t => t.id === id ? {
                id: t.id,
                text: t.text,
                done: !t.done,
                due: t.due || "",
                createdAt: t.createdAt || Date.now(),
                shapeIndex: t.shapeIndex !== undefined ? t.shapeIndex : 0
            } : t)
        save()
    }

    function editTask(id, text, due) {
        const trimmed = (text || "").trim()
        if (trimmed === "")
            return
        root.tasks = root.tasks.map(t => t.id === id ? {
                id: t.id,
                text: trimmed,
                done: t.done,
                due: due !== undefined ? due : (t.due || ""),
                createdAt: t.createdAt || Date.now(),
                shapeIndex: t.shapeIndex !== undefined ? t.shapeIndex : 0
            } : t)
        save()
    }

    function removeTask(id) {
        const target = root.tasks.find(t => t.id === id)
        if (target) {
            const trashed = Object.assign({}, target, {
                deletedAt: Date.now()
            })
            root.trash = [trashed].concat(root.trash)
            if (target.done)
                root.doneCount--
            else
                root.activeCount--
            root.tasks = root.tasks.filter(t => t.id !== id)
            save()
            return
        }
        root.trash = root.trash.filter(t => t.id !== id)
        save()
    }

    function restoreTask(id) {
        const inTrash = root.trash.find(t => t.id === id)
        if (inTrash) {
            const restored = Object.assign({}, inTrash, {
                done: false
            })
            delete restored.deletedAt
            root.activeCount++
            root.trash = root.trash.filter(t => t.id !== id)
            root.tasks = [restored].concat(root.tasks)
            save()
            return
        }
        const inTasks = root.tasks.find(t => t.id === id)
        if (inTasks) {
            if (inTasks.done) {
                root.doneCount--
                root.activeCount++
            }
            root.tasks = root.tasks.map(t => t.id === id ? Object.assign({}, t, {
                    done: false
                }) : t)
            save()
        }
    }

    function permanentlyDeleteTask(id) {
        const target = root.tasks.find(t => t.id === id)
        if (target) {
            if (target.done)
                root.doneCount--
            else
                root.activeCount--
        }
        root.trash = root.trash.filter(t => t.id !== id)
        root.tasks = root.tasks.filter(t => t.id !== id)
        save()
    }

    function moveTask(id, offset) {
        const idx = root.tasks.findIndex(t => t.id === id)
        const to = idx + offset
        if (idx === -1 || to < 0 || to >= root.tasks.length)
            return
        const arr = root.tasks.slice()
        arr.splice(to, 0, arr.splice(idx, 1)[0])
        root.tasks = arr
        save()
    }

    function clearDone() {
        const completed = root.tasks.filter(t => t.done)
        if (completed.length === 0)
            return
        const trashed = completed.map(t => Object.assign({}, t, {
                deletedAt: Date.now()
            }))
        root.trash = trashed.concat(root.trash)
        root.doneCount -= completed.length
        root.tasks = root.tasks.filter(t => !t.done)
        save()
    }

    function emptyAllTrash() {
        root.trash = []
        save()
    }

    // Seeds the incremental counters after load — the only full pass over
    // tasks; every mutation site adjusts them by ±1 instead
    function _recalcCounts() {
        let done = 0
        for (let i = 0; i < root.tasks.length; i++) {
            if (root.tasks[i].done)
                done++
        }
        root.doneCount = done
        root.activeCount = root.tasks.length - done
    }

    function makeId() {
        root._idCounter++
        return Date.now().toString(36) + "_" + root._idCounter.toString(36)
    }

    function save() {
        saveTimer.restart()
    }

    // Coalesces rapid toggles into a single disk write.
    Timer {
        id: saveTimer

        interval: 300
        onTriggered: {
            if (!root._canSave) {
                MatusLogger.warn("Todo", "Skipping save — todo file failed to load")
                return
            }
            todoAdapter.tasks = root.tasks
            todoAdapter.trash = root.trash
            todoFileView.writeAdapter()
        }
    }

    FileView {
        id: todoFileView

        path: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/matushell/todo.json"
        onLoaded: {
            root._canSave = true
            // Merge defaults under loaded entries so newly added fields don't stay undefined.
            root.tasks = (todoAdapter.tasks || []).map(t => Object.assign({
                    text: "",
                    done: false,
                    due: "",
                    createdAt: Date.now(),
                    shapeIndex: 0
                }, t))
            root.trash = (todoAdapter.trash || []).map(t => Object.assign({
                    text: "",
                    done: false,
                    due: "",
                    createdAt: Date.now(),
                    shapeIndex: 0,
                    deletedAt: Date.now()
                }, t))
            root._recalcCounts()
        }
        onLoadFailed: function (error) {
            if (error === FileViewError.FileNotFound) {
                todoFileView.writeAdapter()
                root._canSave = true
            } else {
                // Keep corrupt file on disk for manual recovery.
                MatusLogger.error("Todo", "Failed to load todo file: " + error)
            }
        }

        JsonAdapter {
            id: todoAdapter

            property var tasks: []
            property var trash: []
        }
    }
}

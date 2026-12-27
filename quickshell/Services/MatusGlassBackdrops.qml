pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick

// Per-window registry sharing a single MatusGlassSource texture across sibling surfaces.
Item {
    id: root

    property var _entries: []

    function register(host: Item, source: Item): void {
        if (!host || !source)
            return
        const next = []
        for (let i = 0; i < root._entries.length; i++) {
            const entry = root._entries[i]
            if (entry.source !== source && entry.host !== host)
                next.push(entry)
        }
        next.push({
            "host": host,
            "source": source
        })
        root._entries = next
    }

    function unregister(source: Item): void {
        if (!source)
            return
        const next = []
        let removed = false
        for (let i = 0; i < root._entries.length; i++) {
            const entry = root._entries[i]
            if (entry.source === source)
                removed = true
            else
                next.push(entry)
        }
        if (removed)
            root._entries = next
    }

    function find(host: Item): Item {
        if (!host)
            return null
        for (let i = 0; i < root._entries.length; i++) {
            const entry = root._entries[i]
            if (entry.host === host)
                return entry.source
        }
        return null
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import qs.Core

// World clock city list and timezone catalog with debounced TZ offset lookup.
Item {
    id: root

    property var cities: root.defaultCities
    property var catalog: root.fallbackCatalog
    property var offsets: ({})
    property int retainedCount: 0

    readonly property int minCities: 1
    readonly property int maxCities: 6
    readonly property string storagePath: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation).toString().replace(/^file:\/\//, "") + "/matushell/worldclock.json"

    readonly property var now: systemClock.date
    readonly property bool use12hClock: MatusConfig.services.clock.format.toLowerCase().indexOf("ap") !== -1
    readonly property bool uppercaseMeridiem: MatusConfig.services.clock.format.indexOf("AP") !== -1

    readonly property var defaultCities: [
        {
            "name": "New York",
            "region": "America",
            "timeZone": "America/New_York"
        },
        {
            "name": "London",
            "region": "Europe",
            "timeZone": "Europe/London"
        },
        {
            "name": "Tokyo",
            "region": "Asia",
            "timeZone": "Asia/Tokyo"
        },
        {
            "name": "Sydney",
            "region": "Australia",
            "timeZone": "Australia/Sydney"
        }
    ]

    // Offline / non-systemd fallback — majors first so new slots get sensible picks.
    readonly property var fallbackCatalog: [
        {
            "name": "New York",
            "region": "America",
            "timeZone": "America/New_York"
        },
        {
            "name": "Los Angeles",
            "region": "America",
            "timeZone": "America/Los_Angeles"
        },
        {
            "name": "Chicago",
            "region": "America",
            "timeZone": "America/Chicago"
        },
        {
            "name": "Sao Paulo",
            "region": "America",
            "timeZone": "America/Sao_Paulo"
        },
        {
            "name": "London",
            "region": "Europe",
            "timeZone": "Europe/London"
        },
        {
            "name": "Paris",
            "region": "Europe",
            "timeZone": "Europe/Paris"
        },
        {
            "name": "Berlin",
            "region": "Europe",
            "timeZone": "Europe/Berlin"
        },
        {
            "name": "Moscow",
            "region": "Europe",
            "timeZone": "Europe/Moscow"
        },
        {
            "name": "Istanbul",
            "region": "Europe",
            "timeZone": "Europe/Istanbul"
        },
        {
            "name": "Tokyo",
            "region": "Asia",
            "timeZone": "Asia/Tokyo"
        },
        {
            "name": "Seoul",
            "region": "Asia",
            "timeZone": "Asia/Seoul"
        },
        {
            "name": "Shanghai",
            "region": "Asia",
            "timeZone": "Asia/Shanghai"
        },
        {
            "name": "Hong Kong",
            "region": "Asia",
            "timeZone": "Asia/Hong_Kong"
        },
        {
            "name": "Singapore",
            "region": "Asia",
            "timeZone": "Asia/Singapore"
        },
        {
            "name": "Dubai",
            "region": "Asia",
            "timeZone": "Asia/Dubai"
        },
        {
            "name": "Delhi",
            "region": "Asia",
            "timeZone": "Asia/Kolkata"
        },
        {
            "name": "Sydney",
            "region": "Australia",
            "timeZone": "Australia/Sydney"
        },
        {
            "name": "Auckland",
            "region": "Pacific",
            "timeZone": "Pacific/Auckland"
        },
        {
            "name": "Cairo",
            "region": "Africa",
            "timeZone": "Africa/Cairo"
        },
        {
            "name": "Johannesburg",
            "region": "Africa",
            "timeZone": "Africa/Johannesburg"
        }
    ]

    property bool _canSave: false
    property bool _zonesLoaded: false

    function retain() {
        root.retainedCount++
        if (root.retainedCount === 1) {
            root.refreshOffsets()
            root.ensureZonesLoaded()
        }
    }

    function ensureZonesLoaded() {
        if (root._zonesLoaded)
            return
        root._zonesLoaded = true
        zoneTabFile.path = "/usr/share/zoneinfo/zone1970.tab"
    }

    function release() {
        if (root.retainedCount > 0)
            root.retainedCount--
    }

    function save() {
        if (!root._canSave) {
            MatusLogger.warn("WClock", "Skipping save — cities file failed to load")
            return
        }
        cityFile.setText(JSON.stringify({
            "version": 1,
            "cities": root.cities
        }, null, 2))
    }

    // Resize the slot list; growth appends the first catalog city not shown yet.
    function setCount(count) {
        const n = Math.max(root.minCities, Math.min(root.maxCities, count))
        if (n === root.cities.length)
            return
        let next = root.cities.slice(0, n)
        while (next.length < n) {
            next.push(root.firstUnusedCity(next))
        }
        root.cities = next
        save()
        MatusLogger.log("WClock", "City count set to " + n)
    }

    function assignCity(index, entry) {
        if (index < 0 || index >= root.cities.length || !entry)
            return
        root.cities = root.cities.map((c, i) => i === index ? {
                "name": entry.name,
                "region": entry.region,
                "timeZone": entry.timeZone
            } : c)
        save()
        MatusLogger.log("WClock", "Slot " + index + " → " + entry.timeZone)
    }

    function firstUnusedCity(list) {
        const used = {}
        for (let i = 0; i < list.length; i++) {
            if (list[i]?.timeZone)
                used[list[i].timeZone] = true
        }
        for (let i = 0; i < root.catalog.length; i++) {
            if (root.catalog[i]?.timeZone && !used[root.catalog[i].timeZone])
                return root.catalog[i]
        }
        return root.catalog[0] ?? root.defaultCities[0]
    }

    // Uses `TZ=<zone> date +%z` because Quickshell's QJSEngine has no Intl object.
    function refreshOffsets() {
        offsetRefreshDebounce.restart()
    }

    function cityTimeString(tz) {
        const offset = root.offsets[tz]
        if (offset === undefined || offset === null)
            return "--:--"
        const d = new Date(root.now.getTime() + offset * 60000)
        const m = String(d.getUTCMinutes()).padStart(2, "0")
        const h = d.getUTCHours()
        if (root.use12hClock) {
            const h12 = h % 12 || 12
            const suffix = root.uppercaseMeridiem ? (h >= 12 ? "PM" : "AM") : (h >= 12 ? "pm" : "am")
            return String(h12).padStart(2, "0") + ":" + m + " " + suffix
        }
        return String(h).padStart(2, "0") + ":" + m
    }

    function cityShortTimeString(tz: string): string {
        const offset = root.offsets[tz]
        if (offset === undefined || offset === null)
            return "--:--"
        const d = new Date(root.now.getTime() + offset * 60000)
        const m = String(d.getUTCMinutes()).padStart(2, "0")
        const h = d.getUTCHours()
        if (root.use12hClock)
            return String(h % 12 || 12) + ":" + m
        return String(h).padStart(2, "0") + ":" + m
    }

    function cityDayText(tz: string): string {
        const offset = root.offsets[tz]
        if (offset === undefined || offset === null)
            return ""
        const there = new Date(root.now.getTime() + offset * 60000)
        const localDay = Date.UTC(root.now.getFullYear(), root.now.getMonth(), root.now.getDate())
        const remoteDay = Date.UTC(there.getUTCFullYear(), there.getUTCMonth(), there.getUTCDate())
        const diffDays = Math.round((remoteDay - localDay) / 86400000)
        if (diffDays === 0)
            return "Today"
        if (diffDays === 1)
            return "Tomorrow"
        if (diffDays === -1)
            return "Yesterday"
        return there.toLocaleDateString(Qt.locale(), "ddd")
    }

    function cityOffsetText(tz: string): string {
        const offset = root.offsets[tz]
        if (offset === undefined || offset === null)
            return ""
        const localOffset = -root.now.getTimezoneOffset()
        const diffMin = Math.round(offset - localOffset)
        if (diffMin === 0)
            return ""
        const sign = diffMin > 0 ? "+" : "\u2212"
        const abs = Math.abs(diffMin)
        const h = Math.floor(abs / 60)
        const m = abs % 60
        if (m === 0)
            return sign + h + " h"
        return sign + h + " h " + m + " m"
    }

    onCitiesChanged: root.refreshOffsets()

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", storagePath.substring(0, storagePath.lastIndexOf("/"))])
        cityFile.reload()
        root.refreshOffsets()
    }

    SystemClock {
        id: systemClock

        precision: SystemClock.Minutes
    }

    // DST safety: offsets drift with daylight saving, so re-sweep periodically while retained.
    Timer {
        id: offsetRefreshTimer

        interval: 600000
        repeat: true
        running: root.retainedCount > 0
        onTriggered: root.refreshOffsets()
    }

    Timer {
        id: offsetRefreshDebounce

        interval: 150
        repeat: false
        onTriggered: {
            const zones = root.cities.map(c => "'" + String(c.timeZone).replace(/['\\]/g, "") + "'").join(" ")
            if (zones === "")
                return
            offsetProc.command = ["bash", "-c", "for tz in " + zones + "; do printf '%s %s\\n' \"$tz\" \"$(TZ=\"$tz\" date +%z)\"; done"]
            offsetProc.running = true
        }
    }

    // Parsed incrementally per line, assigned once on exit (never inside a binding; performance §5).
    Process {
        id: offsetProc

        stdout: StdioCollector {
            onStreamFinished: {
                const cache = Object.assign({}, root.offsets)
                for (const line of text.trim().split("\n")) {
                    const parts = line.trim().split(" ")
                    const m = (parts[1] ?? "").match(/^([+-])(\d{2})(\d{2})$/)
                    if (parts[0])
                        cache[parts[0]] = m ? (m[1] === "-" ? -1 : 1) * (parseInt(m[2]) * 60 + parseInt(m[3])) : null
                }
                root.offsets = cache
            }
        }
    }

    // Lazy timezone catalog from zone1970.tab — loaded only on demand when
    // ensureZonesLoaded() is called or the service is retained.
    FileView {
        id: zoneTabFile

        path: ""
        watchChanges: false
        printErrors: false
        onLoaded: {
            const content = zoneTabFile.text()
            if (!content)
                return
            const lines = content.split("\n")
            const parsed = []
            for (let i = 0; i < lines.length; i++) {
                const line = lines[i].trim()
                if (line === "" || line.startsWith("#"))
                    continue
                const cols = line.split("\t")
                if (cols.length < 3)
                    continue
                const zone = cols[2].trim()
                const parts = zone.split("/")
                if (parts.length < 2)
                    continue
                parsed.push({
                    "name": parts[parts.length - 1].replace(/_/g, " "),
                    "region": parts[parts.length - 2],
                    "timeZone": zone
                })
            }
            if (parsed.length > 0) {
                parsed.sort((a, b) => a.timeZone.localeCompare(b.timeZone))
                root.catalog = parsed
                MatusLogger.log("WClock", parsed.length + " timezones indexed")
            } else {
                MatusLogger.warn("WClock", "zone1970.tab empty — using fallback catalog")
            }
        }
        onLoadFailed: {
            MatusLogger.warn("WClock", "zone1970.tab unavailable — using fallback catalog")
        }
    }

    FileView {
        id: cityFile

        path: root.storagePath
        watchChanges: false
        printErrors: false
        onLoaded: {
            try {
                const content = cityFile.text()
                if (content && content.trim() !== "") {
                    const parsed = JSON.parse(content)
                    if (parsed && Array.isArray(parsed.cities) && parsed.cities.length > 0) {
                        root.cities = parsed.cities
                    }
                }
                root._canSave = true
            } catch (e) {
                MatusLogger.warn("WClock", "Failed to parse worldclock.json: " + e)
            }
        }
        onLoadFailed: function (error) {
            if (error === FileViewError.FileNotFound) {
                root._canSave = true
                save()
            } else {
                // Keep corrupt file on disk for manual recovery.
                MatusLogger.error("WClock", "Failed to load cities file: " + error)
            }
        }
    }
}

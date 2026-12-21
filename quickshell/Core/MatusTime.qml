pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick

// Shared clock-face time formatting (h:mm:ss above 1h, mm:ss below).
QtObject {
    // Expects non-negative seconds; callers handle sign.
    function formatClock(totalSeconds) {
        const s = Math.floor(totalSeconds)
        const h = Math.floor(s / 3600)
        const m = String(Math.floor((s % 3600) / 60)).padStart(2, "0")
        const sec = String(s % 60).padStart(2, "0")
        return (h > 0 ? h + ":" : "") + m + ":" + sec
    }
}

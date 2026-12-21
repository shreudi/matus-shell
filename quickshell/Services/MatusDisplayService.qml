pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services

// Display brightness service backed by the Go daemon (matus).
Item {
    id: root

    property int brightness: 0
    property bool available: false
    property string backend: "none"
    property bool osdSuppressed: false

    function suppressOsd() {
        root.osdSuppressed = true
        osdSuppressTimer.restart()
    }

    function setBrightness(percent) {
        const clamped = Math.max(1, Math.min(100, percent))
        if (Math.round(root.brightness) === clamped)
            return
        root.brightness = clamped
        MatusLogger.log("Bri", "Setting brightness to " + clamped + "% (" + root.backend + ")")
        MatusDaemonService.send("set_brightness", {
            "percent": clamped
        })
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("display", function (data) {
            if (!data)
                return
            root.available = data.available ?? false
            root.backend = data.backend || "none"
            root.brightness = data.brightness ?? 0
            MatusLogger.log("Bri", "Display state: " + root.brightness + "% (" + root.backend + ")")
        })
        MatusDaemonService.subscribeConnected(function () {
            MatusDaemonService.send("get_display")
        })
    }

    Timer {
        id: osdSuppressTimer

        interval: 500
        onTriggered: root.osdSuppressed = false
    }
}

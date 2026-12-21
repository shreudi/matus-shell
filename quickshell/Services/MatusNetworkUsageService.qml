pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Services

// Network throughput metrics fed by the Go daemon.
Item {
    id: root

    property real downloadSpeed: 0
    property real uploadSpeed: 0
    property real downloadTotal: 0
    property real uploadTotal: 0

    function formatBytes(bytes) {
        if (bytes < 1024)
            return bytes.toFixed(1) + " B"
        if (bytes < 1024 * 1024)
            return (bytes / 1024).toFixed(1) + " KB"
        if (bytes < 1024 * 1024 * 1024)
            return (bytes / (1024 * 1024)).toFixed(1) + " MB"
        return (bytes / (1024 * 1024 * 1024)).toFixed(1) + " GB"
    }

    function formatBytesRate(bytes) {
        return formatBytes(bytes) + "/s"
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("metrics", function (data) {
            if (!data || !data.network)
                return
            var net = data.network
            root.downloadSpeed = net.downSpeed ?? 0
            root.uploadSpeed = net.upSpeed ?? 0
            root.downloadTotal = net.downTotal ?? 0
            root.uploadTotal = net.upTotal ?? 0
        })
    }
}

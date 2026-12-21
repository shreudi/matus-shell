pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services

// Audio visualiser data source backed by the Go daemon (matus).
Item {
    id: root

    property var cavaData: []
    property bool isSilent: true
    property bool active: false

    // Clamped >= 2 and even for stereo mode.
    readonly property int effectiveBars: {
        const raw = Math.max(2, Math.round(MatusConfig.visualiser.bars))
        return raw % 2 === 0 ? raw : raw + 1
    }

    // Mirrored daemon-side; re-sent after a daemon restart wipes refcounts.
    property int _retainedCount: 0

    function retain() {
        root._retainedCount++
        if (root.enabled)
            MatusDaemonService.send("cava_retain")
    }

    function release() {
        if (root._retainedCount <= 0)
            return
        root._retainedCount--
        if (root.enabled)
            MatusDaemonService.send("cava_release")
    }

    function configure() {
        MatusDaemonService.send("cava_configure", {
            "bars": root.effectiveBars,
            "fps": MatusConfig.visualiser.fps,
            "source": MatusConfig.visualiser.source
        })
    }

    onEnabledChanged: {
        if (!enabled) {
            root.cavaData = []
            root.isSilent = true
            root.active = false
            for (let i = 0; i < root._retainedCount; i++)
                MatusDaemonService.send("cava_release")
        } else {
            root.configure()
            for (let i = 0; i < root._retainedCount; i++)
                MatusDaemonService.send("cava_retain")
        }
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("cava", function (data) {
            if (data)
                root.cavaData = data
        })
        MatusDaemonService.subscribe("cava_state", function (data) {
            if (!data)
                return
            root.isSilent = data.isSilent ?? true
            root.active = data.active ?? false
            if (data.bars && data.bars.length > 0)
                root.cavaData = data.bars
        })
        MatusDaemonService.subscribeConnected(function () {
            root.configure()
            for (let i = 0; i < root._retainedCount; i++)
                MatusDaemonService.send("cava_retain")
            MatusDaemonService.send("get_cava")
        })
    }

    Timer {
        id: configDebounce

        interval: 200
        onTriggered: root.configure()
    }

    Connections {
        function onBarsChanged() {
            configDebounce.restart()
        }
        function onSourceChanged() {
            configDebounce.restart()
        }
        function onFpsChanged() {
            configDebounce.restart()
        }

        target: MatusConfig.visualiser
    }
}

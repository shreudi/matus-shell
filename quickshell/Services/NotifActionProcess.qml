pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

// Persistent notify-send -A client that self-destructs on exit or timeout.
Item {
    id: root

    property alias command: process.command

    signal actionTriggered(string key)
    signal finished // emits exactly once, always before destroy() — do not use .destroyed.connect (undefined on some created objects)

    function finish() {
        root.finished()
        root.destroy()
    }

    Component.onCompleted: process.running = true

    Process {
        id: process

        stdout: SplitParser {
            onRead: data => root.actionTriggered(data.trim())
        }

        onExited: root.finish()
    }

    // Reaps --wait clients left lingering after popup expiry or failed launch.
    Timer {
        interval: 3600000 // 1h — far beyond any realistic action window
        running: true
        onTriggered: {
            process.running = false
            root.finish()
        }
    }
}

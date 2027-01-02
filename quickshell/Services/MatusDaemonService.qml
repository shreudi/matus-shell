pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core

// Unix domain socket bridge to the Go daemon (matus).
Item {
    id: root

    readonly property bool isConnected: socketLoader.item ? socketLoader.item.connected : false
    property string socketPath: Quickshell.env("XDG_RUNTIME_DIR") ? (Quickshell.env("XDG_RUNTIME_DIR") + "/matus.sock") : "/tmp/matus.sock"

    property var _subscribers: ({})
    property var _connectCallbacks: []

    signal messageReceived(string type, var data)

    function send(action, params) {
        var sock = socketLoader.item
        if (!sock || !sock.connected) {
            MatusLogger.warn("Daemon", "Cannot send action '" + action + "': socket disconnected")
            return false
        }
        var payload = Object.assign({
            "action": action
        }, params || ({}))
        sock.write(JSON.stringify(payload) + "\n")
        sock.flush()
        return true
    }

    function subscribe(type: string, callback: var): var {
        if (!type || typeof callback !== "function")
            return function () {}
        var list = root._subscribers[type]
        if (!list) {
            list = []
            root._subscribers[type] = list
        }
        list.push(callback)
        return function () {
            var arr = root._subscribers[type]
            if (!arr)
                return
            var idx = arr.indexOf(callback)
            if (idx !== -1)
                arr.splice(idx, 1)
        }
    }

    function subscribeConnected(callback: var): var {
        if (typeof callback !== "function")
            return function () {}
        root._connectCallbacks.push(callback)
        if (root.isConnected)
            root._invokeConnected(callback)
        return function () {
            var idx = root._connectCallbacks.indexOf(callback)
            if (idx !== -1)
                root._connectCallbacks.splice(idx, 1)
        }
    }

    function _invokeConnected(callback: var) {
        try {
            callback()
        } catch (e) {
            MatusLogger.error("Daemon", "Connect callback failed: " + e)
        }
    }

    function _notifyConnected() {
        var list = root._connectCallbacks.slice()
        for (var i = 0; i < list.length; i++)
            root._invokeConnected(list[i])
    }

    function _dispatch(type, data) {
        var list = root._subscribers[type]
        if (list && list.length > 0) {
            if (list.length === 1) {
                try {
                    list[0](data)
                } catch (e) {
                    MatusLogger.error("Daemon", "Subscriber for '" + type + "' failed: " + e)
                }
            } else {
                var snapshot = list.slice()
                for (var i = 0; i < snapshot.length; i++) {
                    try {
                        snapshot[i](data)
                    } catch (e) {
                        MatusLogger.error("Daemon", "Subscriber for '" + type + "' failed: " + e)
                    }
                }
            }
        }
        // Skip 60 Hz cava frames — no onMessageReceived consumer handles them.
        if (type !== "cava")
            root.messageReceived(type, data)
    }

    onIsConnectedChanged: {
        if (root.isConnected) {
            MatusLogger.log("Daemon", "Connected to Go daemon socket at " + root.socketPath)
            root._notifyConnected()
        }
    }

    // Recreate the Socket via Loader because dead sockets ignore connected = true.
    Timer {
        id: reconnectTimer

        interval: 1500
        repeat: false
        onTriggered: socketLoader.active = true
    }

    Loader {
        id: socketLoader

        active: true

        sourceComponent: Socket {
            path: root.socketPath
            connected: true

            onConnectedChanged: {
                if (!connected) {
                    MatusLogger.warn("Daemon", "Disconnected from Go daemon socket; retrying...")
                    socketLoader.active = false
                    reconnectTimer.restart()
                }
            }

            onError: function (err) {
                MatusLogger.warn("Daemon", "Socket error encountered: " + err)
                socketLoader.active = false
                reconnectTimer.restart()
            }

            parser: SplitParser {
                splitMarker: "\n"

                onRead: function (line) {
                    var trimmed = line.trim()
                    if (trimmed.length === 0)
                        return
                    try {
                        var msg = JSON.parse(trimmed)
                        if (!msg || !msg.type)
                            return
                        root._dispatch(msg.type, msg.data)
                    } catch (e) {
                        MatusLogger.error("Daemon", "Failed to parse message: " + e + " (raw: " + trimmed + ")")
                    }
                }
            }
        }
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Core

Item {
    id: root

    property var notifications: []
    property var popups: []
    property bool popupsPaused: false
    // Deck cap shared with the popup UI: popups beyond this index have no
    // card, so their expiry must be handled here instead of by the card
    readonly property int maxPopupCount: 3
    readonly property int notificationCount: notifications.length
    readonly property int unreadCount: notificationCount
    readonly property alias dndEnabled: _internal.dndEnabled
    readonly property bool fullscreenActive: MatusHyprlandState.isMonitorFullscreen(Hyprland.focusedMonitor)
    // Live list and history are independent stores; dismissal never touches history
    property var historyList: []
    readonly property int historyCount: historyList.length

    readonly property int _maxActiveCount: 50
    property bool _addGateBusy: false
    property var _pendingQueue: []
    property real _lastPopupTick: 0
    property int _actionProcessCount: 0
    property var _daemonUnsubs: []

    signal notificationAdded(var notifData)
    signal notificationRemoved(var notifData)
    signal popupAdded(var notifData)
    signal popupRemoved(var notifData)
    signal closeListRequested

    function sendNotification(icon, title, body, critical, appName, timeout) {
        const args = ["notify-send", "-a", appName || "Matushell"]
        if (critical)
            args.push("-u", "critical")
        if (timeout && timeout > 0)
            args.push("-t", timeout.toString())
        if (icon)
            args.push("-i", icon)
        args.push(title || "", body || "")
        Quickshell.execDetached(args)
    }

    // Interactive notification: actions are [key, label] pairs; onAction receives the invoked key.
    function sendNotificationActions(icon, title, body, critical, appName, actions, onAction) {
        if (_actionProcessCount >= 3) {
            MatusLogger.warn("Notif", "Interactive notification cap hit, sending without actions")
            sendNotification(icon, title, body, critical, appName, 10000)
            return
        }
        const args = ["notify-send", "-a", appName || "Matushell"]
        if (critical)
            args.push("-u", "critical")
        if (icon)
            args.push("-i", icon)
        for (let i = 0; i < actions.length; i++)
            args.push("-A", actions[i][0] + "=" + actions[i][1])
        args.push(title || "", body || "")

        const proc = actionProcessComp.createObject(root, {
            "command": args
        })
        if (!proc) {
            MatusLogger.warn("Notif", "Failed to create action process, sending without actions")
            sendNotification(icon, title, body, critical, appName, 10000)
            return
        }
        _actionProcessCount++
        proc.finished.connect(function () {
            root._actionProcessCount--
        })
        proc.actionTriggered.connect(onAction)
    }

    function _shouldShowPopup(urgency) {
        if (urgency === 2 && MatusConfig.appearance.showCriticalAlways)
            return true
        if (_internal.dndEnabled)
            return false
        if (!MatusConfig.appearance.notifFullscreenPopups && fullscreenActive)
            return false
        return true
    }

    function toggleDnd() {
        _internal.dndEnabled = !_internal.dndEnabled
    }

    function setDnd(enabled) {
        _internal.dndEnabled = enabled
    }

    function dismissNotification(notifData) {
        if (!notifData)
            return
        MatusDaemonService.send("notif_dismiss", {
            "id": notifData.notifId
        })
        _removeFromList(notifData)
    }

    function invokeAction(notifId, actionKey) {
        MatusDaemonService.send("notif_invoke_action", {
            "id": notifId,
            "actionKey": actionKey
        })
    }

    function clearAll() {
        MatusLogger.log("Notif", "Clearing all notifications")
        MatusDaemonService.send("notif_clear_all")
        _clearLocalActive()
    }

    // Not reactive on its own: cards pair it with a 30s tick to re-render
    function relativeTime(ts) {
        if (!ts)
            return "now"
        const diff = Date.now() - ts
        const mins = Math.floor(diff / 60000)
        if (mins < 1)
            return "now"
        if (mins < 60)
            return mins + "m ago"
        const hrs = Math.floor(mins / 60)
        if (hrs < 24)
            return hrs + "h ago"
        return Math.floor(hrs / 24) + "d ago"
    }

    function removeFromHistory(notifId) {
        if (!notifId)
            return
        MatusDaemonService.send("notif_history_remove", {
            "notifIds": [notifId]
        })
    }

    function removeFromHistoryBatch(notifIds) {
        if (!notifIds || notifIds.length === 0)
            return
        MatusDaemonService.send("notif_history_remove", {
            "notifIds": notifIds
        })
    }

    function clearHistory() {
        MatusLogger.log("Notif", "Clearing notification history")
        MatusDaemonService.send("notif_history_clear")
    }

    function dismissPopup(notifData) {
        if (!notifData)
            return
        notifData.popup = false
        _removeFromPopups(notifData)
        popupRemoved(notifData)
    }

    function setPopupsPaused(paused) {
        popupsPaused = paused
        _lastPopupTick = 0
        _updatePopupTimers()
    }

    function _createNotifObject(payload) {
        return notifDataComp.createObject(root, {
            "notifId": payload.id || 0,
            "summary": payload.summary || "",
            "body": payload.body || "",
            "appName": payload.appName || "",
            "appIcon": payload.appIcon || "",
            "image": payload.image || "",
            "urgency": payload.urgency !== undefined ? payload.urgency : 1,
            "expireTimeout": payload.expireTimeout !== undefined ? payload.expireTimeout : -1,
            "rawActions": payload.actions || [],
            "hasActionIcons": !!payload.hasActionIcons,
            "resident": !!payload.resident,
            "isTransient": !!payload.transient,
            "desktopEntry": payload.desktopEntry || "",
            "createdAt": payload.createdAt || Date.now()
        })
    }

    function _findById(id) {
        for (var i = 0; i < notifications.length; i++) {
            if (notifications[i] && notifications[i].notifId === id)
                return notifications[i]
        }
        return null
    }

    function _handleDaemonState(data) {
        if (!data)
            return
        if (data.history)
            historyList = data.history

        var incoming = data.notifications || []
        var existingById = {}
        for (var i = 0; i < notifications.length; i++) {
            if (notifications[i])
                existingById[notifications[i].notifId] = notifications[i]
        }

        var nextList = []
        for (var j = 0; j < incoming.length; j++) {
            var item = incoming[j]
            var existing = existingById[item.id]
            if (existing) {
                nextList.push(existing)
                delete existingById[item.id]
            } else {
                var nd = _createNotifObject(item)
                if (nd)
                    nextList.push(nd)
            }
        }

        for (var staleId in existingById) {
            var stale = existingById[staleId]
            if (stale) {
                _removeFromPopups(stale)
                stale.dismiss()
                stale.scheduleDestroy()
            }
        }

        notifications = nextList
        MatusLogger.log("Notif", "Hydrated from daemon: " + notifications.length + " active, " + historyList.length + " history")
    }

    function _handleDaemonAdded(data) {
        if (!data || !data.notification)
            return
        var payload = data.notification

        if (data.replaced) {
            var old = _findById(payload.id)
            if (old)
                _removeFromList(old)
        }

        var notifData = _createNotifObject(payload)
        if (!notifData)
            return
        notifications = [notifData].concat(notifications)
        _enforceActiveCap()
        notificationAdded(notifData)

        if (data.history) {
            historyList = data.history
        } else if (data.historyEntry) {
            historyList = [data.historyEntry].concat(historyList)
        }

        if (!notifData.isTransient)
            MatusSoundService.play("notification")

        if (!notifData.isTransient && root._shouldShowPopup(notifData.urgency)) {
            root._addPopup(notifData)
        } else if (!notifData.isTransient) {
            root._dedupInList(notifData)
        }
    }

    function _handleDaemonClosed(data) {
        if (!data || !data.id)
            return
        var existing = _findById(data.id)
        if (existing)
            _removeFromList(existing)
    }

    function _handleDaemonClearedAll() {
        _clearLocalActive()
    }

    function _handleDaemonHistoryUpdated(data) {
        if (!data)
            return
        historyList = data.history || []
    }

    function _clearLocalActive() {
        var toRemove = notifications.slice()
        for (var i = 0; i < toRemove.length; i++) {
            if (toRemove[i]) {
                toRemove[i].dismiss()
                toRemove[i].scheduleDestroy()
            }
        }
        notifications = []
        _pendingQueue = []
        _dismissAllPopups()
    }

    function _updatePopupTimers() {
        for (var i = 0; i < popups.length; i++) {
            if (!popups[i])
                continue
            if (i < maxPopupCount) {
                if (!popupsPaused)
                    popups[i].resumeTimer()
                else
                    popups[i].pauseTimer()
            } else {
                popups[i].pauseTimer()
            }
        }
    }

    function _notifDedupKey(nd) {
        if (!nd)
            return ""

        var app = (nd.appName || "").toString()
        var summary = (nd.summary || "").toString()
        var body = (nd.body || "").toString()
        var urgency = nd.urgency
        var icon = (nd.appIcon || "").toString()
        if (!app && !summary && !body)
            return ""

        return app + "\x00" + summary + "\x00" + body + "\x00" + urgency + "\x00" + icon
    }

    function _findDuplicatePopup(notifData) {
        var key = _notifDedupKey(notifData)
        if (!key)
            return null

        for (var i = 0; i < popups.length; i++) {
            if (popups[i] && !popups[i].closed && _notifDedupKey(popups[i]) === key)
                return popups[i]
        }
        return null
    }

    function _addPopup(notifData) {
        var duplicate = _findDuplicatePopup(notifData)
        if (duplicate) {
            MatusLogger.log("Notif", "Duplicate popup, restarting timer for " + notifData.displayAppName)
            duplicate.restartTimer()
            var dupIdx = popups.indexOf(duplicate)
            if (dupIdx > 0) {
                var newP = popups.slice()
                newP.splice(dupIdx, 1)
                popups = [duplicate].concat(newP)
                _updatePopupTimers()
            }
            dismissNotification(notifData)
            return
        }

        if (_addGateBusy) {
            _pendingQueue.push(notifData)
            return
        }

        notifData.popup = true
        _lastPopupTick = 0
        notifData.popupExpired.connect(function () {
            root.dismissPopup(notifData)
        })
        notifData.closeRequested.connect(function () {
            root.dismissPopup(notifData)
        })
        popups = [notifData].concat(popups)
        popupAdded(notifData)
        _updatePopupTimers()

        _addGateBusy = true
        addGateTimer.start()
    }

    function _processPendingQueue() {
        _addGateBusy = false
        while (_pendingQueue.length > 0) {
            var next = _pendingQueue.shift()
            _addPopup(next)
            if (_addGateBusy)
                return
        }
    }

    function _removeFromPopups(notifData) {
        var idx = popups.indexOf(notifData)
        if (idx !== -1) {
            var newPopups = popups.slice()
            newPopups.splice(idx, 1)
            popups = newPopups
            if (popups.length === 0)
                setPopupsPaused(false)
            else
                _updatePopupTimers()
        }
    }

    function _dismissAllPopups() {
        var toDismiss = popups.slice()
        for (var i = 0; i < toDismiss.length; i++)
            dismissPopup(toDismiss[i])
    }

    function _enforceActiveCap() {
        while (notifications.length > _maxActiveCount) {
            var removed = false
            for (var i = notifications.length - 1; i >= 0; i--) {
                var candidate = notifications[i]
                if (candidate && !candidate.popup) {
                    _removeFromList(candidate)
                    removed = true
                    break
                }
            }
            if (!removed)
                break
        }
    }

    function _removeFromList(notifData) {
        var idx = notifications.indexOf(notifData)
        if (idx !== -1) {
            var newList = notifications.slice()
            newList.splice(idx, 1)
            notifications = newList
            notificationRemoved(notifData)
        }
        _removeFromPopups(notifData)
        var qIdx = _pendingQueue.indexOf(notifData)
        if (qIdx !== -1) {
            var newQueue = _pendingQueue.slice()
            newQueue.splice(qIdx, 1)
            _pendingQueue = newQueue
        }
        notifData.dismiss()
        notifData.scheduleDestroy()
    }

    function _dedupInList(notifData) {
        var key = _notifDedupKey(notifData)
        if (!key)
            return
        for (var i = 0; i < notifications.length; i++) {
            if (notifications[i] && notifications[i] !== notifData && !notifications[i].closed && _notifDedupKey(notifications[i]) === key) {
                dismissNotification(notifications[i])
                return
            }
        }
    }

    onDndEnabledChanged: {
        MatusConfig.appearance.dndEnabled = dndEnabled
        MatusLogger.log("Notif", "DND " + (dndEnabled ? "enabled" : "disabled"))
        if (dndEnabled)
            _dismissAllPopups()
    }

    onFullscreenActiveChanged: {
        MatusLogger.log("Notif", "Fullscreen active: " + fullscreenActive)
        if (fullscreenActive && !MatusConfig.appearance.notifFullscreenPopups) {
            MatusLogger.log("Notif", "Fullscreen entered, suppressing popups")
            _dismissAllPopups()
        }
    }

    Component.onCompleted: {
        _daemonUnsubs = [MatusDaemonService.subscribe("notif_state", _handleDaemonState), MatusDaemonService.subscribe("notif_added", _handleDaemonAdded), MatusDaemonService.subscribe("notif_closed", _handleDaemonClosed), MatusDaemonService.subscribe("notif_cleared_all", _handleDaemonClearedAll), MatusDaemonService.subscribe("notif_history_updated", _handleDaemonHistoryUpdated), MatusDaemonService.subscribeConnected(function () {
                MatusDaemonService.send("notif_sync")
            })]
        MatusLogger.log("Notif", "Notification service started (Go daemon backed)")
    }

    Component.onDestruction: {
        for (var i = 0; i < _daemonUnsubs.length; i++) {
            if (typeof _daemonUnsubs[i] === "function")
                _daemonUnsubs[i]()
        }
        _daemonUnsubs = []
    }

    Timer {
        id: addGateTimer

        interval: 80
        onTriggered: root._processPendingQueue()
    }

    // Centralized countdown timer: replaces per-notification timers with a single 100ms tick
    Timer {
        id: popupCountdownTimer

        interval: 100
        repeat: true
        running: root.popups.length > 0 && !root.popupsPaused
        onTriggered: {
            var now = Date.now()
            var delta = root._lastPopupTick > 0 ? (now - root._lastPopupTick) : interval
            root._lastPopupTick = now

            var count = Math.min(root.popups.length, root.maxPopupCount)
            for (var i = 0; i < count; i++) {
                var p = root.popups[i]
                if (!p || p.closed || p.timerPaused || p.effectiveTimeout <= 0)
                    continue
                p.remainingTime -= delta
                if (p.remainingTime <= 0) {
                    p.remainingTime = 0
                    p.popup = false
                    p.popupExpired()
                }
            }
        }
    }

    QtObject {
        id: _internal

        property bool dndEnabled: MatusConfig.appearance.dndEnabled
    }

    Connections {
        function onDndEnabledChanged() {
            _internal.dndEnabled = MatusConfig.appearance.dndEnabled
        }

        target: MatusConfig.appearance
    }

    Component {
        id: notifDataComp

        NotifData {}
    }

    Component {
        id: actionProcessComp

        NotifActionProcess {}
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services

QtObject {
    id: root

    property int notifId: 0
    property string summary: ""
    property string body: ""
    property string appName: ""
    property string appIcon: ""
    property string image: ""
    property int urgency: 1
    property real expireTimeout: -1
    property var rawActions: []
    property bool hasActionIcons: false
    property bool resident: false
    property bool isTransient: false
    property string desktopEntry: ""
    property real createdAt: Date.now()
    property bool closed: false
    property bool popup: false
    property int remainingTime: effectiveTimeout
    property bool timerPaused: false

    readonly property var actions: {
        if (!rawActions || rawActions.length === 0)
            return []
        var out = []
        for (var i = 0; i < rawActions.length; i++) {
            var a = rawActions[i]
            if (!a)
                continue
            out.push({
                "key": a.key || "",
                "text": a.text || "",
                "invoke": (function (actionKey) {
                        return function () {
                            MatusNotificationService.invokeAction(root.notifId, actionKey)
                        }
                    })(a.key || "")
            })
        }
        return out
    }
    readonly property real timeoutProgress: effectiveTimeout > 0 ? (remainingTime / effectiveTimeout) : 1.0
    readonly property bool isCritical: urgency === 2
    readonly property bool isLow: urgency === 0
    readonly property string displayAppName: appName || "Unknown"
    readonly property string cachedImagePath: image
    readonly property string cleanAppIcon: {
        if (!appIcon)
            return ""
        var s = appIcon.toString()
        if (s.startsWith("image://icon/"))
            return s.substring(13)
        return s
    }
    readonly property bool appIconIsPath: (cleanAppIcon.startsWith("/") || cleanAppIcon.startsWith("file://") || cleanAppIcon.includes("/"))
    readonly property string rawImage: {
        var candidate = image || (appIconIsPath ? cleanAppIcon : "")
        return normalizeImageSource(candidate)
    }
    readonly property string resolvedAppIconName: appIconIsPath ? "" : cleanAppIcon
    readonly property bool hasImage: {
        const raw = rawImage || ""
        if (!raw)
            return false
        return raw.startsWith("/") || raw.startsWith("file://") || raw.startsWith("image://") || raw.startsWith("http://") || raw.startsWith("https://")
    }
    readonly property string resolvedImage: {
        const raw = rawImage || ""
        if (!raw)
            return ""
        if (raw.startsWith("/") && !raw.startsWith("file://"))
            return "file://" + raw
        return raw
    }

    // Raw fdo-spec milliseconds: -1 = default (5s), 0 = never expire
    readonly property int effectiveTimeout: {
        if (expireTimeout === 0)
            return 0
        if (expireTimeout > 0)
            return expireTimeout
        return 5000
    }

    property real _deadlineMs: 0
    property Timer _reclaimTimer: Timer {
        interval: 2000
        onTriggered: root.destroy()
    }

    signal popupExpired
    signal closeRequested

    function normalizeImageSource(src) {
        if (!src)
            return ""
        var s = src.toString()
        if (s.startsWith("image://icon/")) {
            var sub = s.substring(13)
            if (sub.startsWith("/") || sub.includes("/"))
                return sub.startsWith("/") ? sub : "/" + sub
        }
        return s
    }

    function _closeInternal() {
        if (!closed) {
            closed = true
            popup = false
            _deadlineMs = 0
            closeRequested()
        }
    }

    function dismiss() {
        _closeInternal()
    }

    function expire() {
        _closeInternal()
    }

    // Delayed self-reclaim so exit animations finish reading bindings.
    function scheduleDestroy() {
        _reclaimTimer.restart()
    }

    function invokeAction(index) {
        if (index >= 0 && index < actions.length)
            actions[index].invoke()
    }

    function pauseTimer() {
        if (root.timerPaused)
            return
        if (root._deadlineMs > 0)
            root.remainingTime = Math.max(0, Math.round(root._deadlineMs - Date.now()))
        root._deadlineMs = 0
        root.timerPaused = true
    }

    function resumeTimer() {
        if (!root.timerPaused && root._deadlineMs > 0)
            return
        root.timerPaused = false
        if (root.popup && root.effectiveTimeout > 0 && root.remainingTime > 0)
            root._deadlineMs = Date.now() + root.remainingTime
    }

    // Deliberately keeps timerPaused so hover pause survives duplicate arrivals.
    function restartTimer() {
        root.popup = true
        root.remainingTime = root.effectiveTimeout
        root._deadlineMs = (!root.timerPaused && root.effectiveTimeout > 0) ? (Date.now() + root.effectiveTimeout) : 0
    }

    onPopupChanged: {
        if (popup) {
            remainingTime = effectiveTimeout
            timerPaused = false
            _deadlineMs = effectiveTimeout > 0 ? (Date.now() + effectiveTimeout) : 0
        } else {
            _deadlineMs = 0
        }
    }

    onEffectiveTimeoutChanged: {
        remainingTime = effectiveTimeout
        _deadlineMs = (popup && !timerPaused && effectiveTimeout > 0) ? (Date.now() + effectiveTimeout) : 0
    }

    Component.onCompleted: {
        MatusLogger.log("Notif", "New notification: " + root.summary + " from " + root.displayAppName)
    }
}

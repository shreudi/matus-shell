pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell
import Quickshell.Services.Notifications
import qs.Core
import qs.Services

Item {
    id: root

    required property Notification notification

    readonly property int notifId: notification ? notification.id : 0
    property string summary: notification ? notification.summary : ""
    property string body: notification ? notification.body : ""
    property string appName: notification ? notification.appName : ""
    property string appIcon: notification ? notification.appIcon : ""
    property string image: notification ? notification.image : ""
    property int urgency: notification ? notification.urgency : 1
    property real expireTimeout: notification ? notification.expireTimeout : -1
    property var actions: notification ? notification.actions : []
    property bool hasActionIcons: notification ? notification.hasActionIcons : false
    property bool resident: notification ? notification.resident : false
    property bool isTransient: notification ? notification.transient : false
    property var hints: notification ? notification.hints : ({})
    property bool closed: false
    property bool popup: false
    readonly property real createdAt: Date.now()
    property int remainingTime: effectiveTimeout
    property bool timerPaused: false
    readonly property real timeoutProgress: effectiveTimeout > 0 ? (remainingTime / effectiveTimeout) : 1.0
    readonly property bool isCritical: urgency === NotificationUrgency.Critical
    readonly property bool isLow: urgency === NotificationUrgency.Low
    readonly property string displayAppName: appName || "Unknown"

    property string cachedImagePath: ""
    property bool imageCaching: false
    readonly property string cacheDir: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation).toString().replace(/^file:\/\//, "") + "/matushell/notif-images"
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
        const raw = cachedImagePath || rawImage || ""
        if (!raw)
            return false
        return raw.startsWith("/") || raw.startsWith("file://") || raw.startsWith("image://") || raw.startsWith("qsimage://") || raw.startsWith("http://") || raw.startsWith("https://")
    }
    readonly property string resolvedImage: {
        const raw = cachedImagePath || rawImage || ""
        if (!raw)
            return ""
        if (raw.startsWith("/") && !raw.startsWith("file://"))
            return "file://" + raw
        return raw
    }

    // Raw fdo-spec milliseconds passed through by Quickshell  -1 = default
    // hint → ours is 5s, 0 = never expire
    readonly property int effectiveTimeout: {
        if (expireTimeout === 0)
            return 0
        if (expireTimeout > 0)
            return expireTimeout
        return 5000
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

    function generateHash(str) {
        if (!str)
            return ""
        var hash = 5381
        for (var i = 0; i < str.length; i++) {
            hash = ((hash << 5) + hash) + str.charCodeAt(i)
            hash = hash & 0x7FFFFFFF
        }
        return hash.toString(16).padStart(8, "0")
    }

    function cacheNotificationImage() {
        if (!rawImage || !hasImage || cachedImagePath !== "" || imageCaching || closed || (notification && notification.closed))
            return
        if (rawImage.includes("/matushell/notif-images/")) {
            cachedImagePath = rawImage
            return
        }

        var hash = generateHash(appName + "_" + summary + "_" + notifId + "_" + rawImage)
        var targetFile = cacheDir + "/" + hash + ".png"

        // Provider-backed pixels live only on the Notification object, so save via the service grabber.
        if (rawImage.startsWith("image://qsimage/")) {
            imageCaching = true
            MatusNotificationService.cacheProviderImage(rawImage, targetFile, function (savedPath) {
                imageCaching = false
                if (!savedPath)
                    return
                cachedImagePath = savedPath
                MatusNotificationService.noteImageCached(rawImage, "file://" + savedPath)
            })
            return
        }

        if (rawImage.startsWith("/") || rawImage.startsWith("file://")) {
            cachedImagePath = targetFile
            var src = rawImage.startsWith("file://") ? rawImage.substring(7) : rawImage
            Quickshell.execDetached(["cp", "-f", src, targetFile])
        }
    }

    function dismiss() {
        if (!closed) {
            if (notification)
                notification.dismiss()
            closed = true
            closeRequested()
        }
    }

    function expire() {
        if (!closed) {
            if (notification)
                notification.expire()
            closed = true
            closeRequested()
        }
    }

    // Delayed self-reclaim so exit animations finish reading bindings.
    function scheduleDestroy() {
        reclaimTimer.restart()
    }

    function invokeAction(index) {
        if (index >= 0 && index < actions.length)
            actions[index].invoke()
    }

    function pauseTimer() {
        root.timerPaused = true
    }

    function resumeTimer() {
        root.timerPaused = false
    }

    // Deliberately keeps timerPaused so hover pause survives duplicate arrivals.
    function restartTimer() {
        root.popup = true
        root.remainingTime = root.effectiveTimeout
    }

    onPopupChanged: {
        if (popup) {
            remainingTime = effectiveTimeout
            timerPaused = false
        }
    }

    onEffectiveTimeoutChanged: {
        remainingTime = effectiveTimeout
    }

    onImageChanged: {
        cacheNotificationImage()
    }

    Component.onCompleted: {
        cacheNotificationImage()
        MatusLogger.log("Notif", "New notification: " + root.summary + " from " + root.displayAppName)
    }

    Connections {
        function onAppIconChanged() {
            root.cacheNotificationImage()
        }

        function onClosed() {
            root.closed = true
            root.popup = false
            root.closeRequested()
        }

        target: root.notification
        enabled: !!root.notification
    }

    Timer {
        id: reclaimTimer

        interval: 2000
        onTriggered: root.destroy()
    }
}

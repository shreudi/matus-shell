pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Components.Visual

// Notification icon with urgency shape and image/symbol/app/letter fallbacks.
Item {
    id: root

    property var notifData: null
    property bool isCritical: false
    property bool squircle: false

    readonly property string _symbol: _resolveSymbol(root.notifData ? root.notifData.appIcon : "", root.notifData ? root.notifData.appName : "")
    readonly property bool _usesSymbol: _symbol !== ""
    readonly property string _rawSource: {
        if (!notifData)
            return ""
        const src = notifData.resolvedImage || notifData.cachedImagePath || notifData.rawImage || notifData.image || ""
        return root._normalizeImageSource(src)
    }
    readonly property string _iconSource: {
        if (!_rawSource)
            return ""
        if (_rawSource.startsWith("/") && !_rawSource.startsWith("file://"))
            return "file://" + _rawSource
        return _rawSource
    }
    readonly property bool _hasImage: _iconSource !== "" && (_iconSource.startsWith("file://") || _iconSource.startsWith("image://") || _iconSource.startsWith("qsimage://") || _iconSource.startsWith("http://") || _iconSource.startsWith("https://"))
    readonly property string _iconCandidate: notifData ? (notifData.resolvedAppIconName ?? notifData.appIcon ?? "") : ""
    readonly property bool _isIconName: _iconCandidate !== "" && !_iconCandidate.startsWith("/") && !_iconCandidate.startsWith("file://") && !_iconCandidate.includes("/")
    readonly property string _resolvedAppIcon: _isIconName ? MatusIconThemeService.resolve(_iconCandidate, root.notifData ? (root.notifData.appName || "") : "") : ""

    function _resolveSymbol(appIcon, appName) {
        const ic = (appIcon || "").toString().toLowerCase()
        const ap = (appName || "").toString().toLowerCase()
        if (ic.includes("camera-photo") || ap.includes("screenshot") || ap.includes("snip"))
            return "photo_camera"
        if (ic.includes("camera-video") || ap.includes("record"))
            return "screen_record"
        if (ap.includes("alarm"))
            return "alarm"
        if (ap.includes("timer") || ap.includes("pomodoro"))
            return "timer"
        if (ic.includes("dialog-error") || ic.includes("error"))
            return "error_outline"
        if (ic.includes("bluetooth"))
            return "bluetooth"
        if (ic.includes("network") || ic.includes("wifi"))
            return "wifi"
        if (ic.includes("battery"))
            return "battery_std"
        if (ic.includes("volume") || ic.includes("audio"))
            return "volume_up"
        return ""
    }

    function _normalizeImageSource(src) {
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

    implicitWidth: Theming.iconCircleSize
    implicitHeight: Theming.iconCircleSize

    ClippingMaterialShape {
        anchors.fill: parent
        shape: root.isCritical ? MaterialShape.Shape.SoftBurst : MaterialShape.Shape.Circle
        color: root._usesSymbol ? Theming.withAlpha(Theming.primary, 0.18) : Theming.withAlpha(Theming.primary, 0.12)

        // Image preview
        MatusMaskedImage {
            anchors.fill: parent
            anchors.margins: 2
            visible: root._hasImage
            source: root._iconSource
            sourceSize: Qt.size(Math.max(1, Math.round(width * Screen.devicePixelRatio)), Math.max(1, Math.round(height * Screen.devicePixelRatio)))
            asynchronous: !root._iconSource.startsWith("image://")
            radius: Math.round(width / 2)
            cache: false
        }

        // Smart symbol
        MatusIcon {
            anchors.centerIn: parent
            text: root._symbol
            font.pixelSize: Theming.iconSize
            color: Theming.primary
            visible: root._usesSymbol && !root._hasImage
        }

        // App icon fallback
        Image {
            id: appIconImage

            anchors.fill: parent
            anchors.margins: 5
            visible: !root._usesSymbol && !root._hasImage && status === Image.Ready
            source: root._resolvedAppIcon || (root.notifData ? root.notifData.appIcon : "")
            sourceSize: Qt.size(Math.max(1, Math.round(width * Screen.devicePixelRatio)), Math.max(1, Math.round(height * Screen.devicePixelRatio)))
            asynchronous: !source.toString().startsWith("image://")
            fillMode: Image.PreserveAspectFit
            cache: false
        }

        // Squircle fallback icon
        MatusIcon {
            anchors.centerIn: parent
            text: "notifications"
            font.pixelSize: Theming.iconSize
            color: Theming.primary
            visible: root.squircle && !root._usesSymbol && !root._hasImage && appIconImage.status !== Image.Ready
        }

        MatusText {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: Math.round(Theming.fontSizeSmall * 0.10)
            horizontalAlignment: Text.AlignHCenter
            visible: !root.squircle && !root._usesSymbol && !root._hasImage && appIconImage.status !== Image.Ready
            text: root.notifData ? root.notifData.displayAppName.charAt(0).toUpperCase() : "?"
            color: Theming.primary
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
        }
    }

    // App icon badge (outside clip to hug the edge)
    Rectangle {
        visible: !root.squircle && root._hasImage && root._resolvedAppIcon !== ""
        width: root.width * 0.5
        height: root.height * 0.5
        radius: width / 2
        color: Theming.surfaceContainerHigh
        border.width: 1.5
        border.color: Theming.surfaceContainerHigh
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.bottomMargin: -2
        anchors.rightMargin: -2

        Image {
            anchors.fill: parent
            anchors.margins: 2
            source: root._resolvedAppIcon
            sourceSize: Qt.size(Math.max(1, Math.round(width * Screen.devicePixelRatio)), Math.max(1, Math.round(height * Screen.devicePixelRatio)))
            asynchronous: !root._resolvedAppIcon.startsWith("image://")
            fillMode: Image.PreserveAspectFit
            cache: false
        }
    }
}

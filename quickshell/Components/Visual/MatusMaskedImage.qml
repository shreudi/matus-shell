pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Core

// Rounded-clipped image via ClippingRectangle with optional fallback icon
ClippingRectangle {
    id: root

    property alias source: image.source
    property alias sourceSize: image.sourceSize
    property alias cache: image.cache
    property alias fillMode: image.fillMode
    property alias status: image.status
    property alias asynchronous: image.asynchronous
    property alias retainWhileLoading: image.retainWhileLoading
    property alias smooth: image.smooth
    property alias mipmap: image.mipmap
    property int margins: 0

    property string fallbackIcon: ""
    property color fallbackIconColor: Theming.surfaceOn
    property real fallbackIconSize: Theming.iconSize
    property int fallbackIconFill: 1
    property bool _hasLoaded: false

    color: "transparent"
    clip: true

    Image {
        id: image

        anchors.fill: parent
        anchors.margins: root.margins
        // Default decode bound from displayed size; an explicit caller sourceSize (alias) overrides this binding
        sourceSize: Qt.size(Math.max(1, Math.round((root.width - root.margins * 2) * Screen.devicePixelRatio)), Math.max(1, Math.round((root.height - root.margins * 2) * Screen.devicePixelRatio)))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        retainWhileLoading: true
        smooth: true
        mipmap: true
        visible: status === Image.Ready || (retainWhileLoading && root._hasLoaded && status === Image.Loading)

        onSourceChanged: {
            if (source.toString().length === 0)
                root._hasLoaded = false
        }
        onStatusChanged: {
            if (status === Image.Ready)
                root._hasLoaded = true
            else if (status === Image.Error || status === Image.Null)
                root._hasLoaded = false
        }
    }

    MatusIcon {
        anchors.centerIn: parent
        text: root.fallbackIcon
        color: root.fallbackIconColor
        font.pixelSize: root.fallbackIconSize
        fill: root.fallbackIconFill
        visible: root.fallbackIcon !== "" && !image.visible
    }
}

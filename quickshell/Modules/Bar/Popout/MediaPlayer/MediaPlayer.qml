pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Modules.Bar
import qs.Modules.Bar.Popout

Item {
    id: root

    property var bar: null
    property alias isOpen: overlay.isOpen

    readonly property int popupWidth: 580
    readonly property int popupMaxMargin: 80
    readonly property real maxHeight: !bar || !bar.screen ? 700 : Math.max(400, bar.screen.height - popupMaxMargin)
    readonly property real contentPadding: 18 * Theming.paddingMultiplier
    readonly property int popupHeight: Math.min(maxHeight, contentInner.implicitHeight + contentPadding * 2)

    readonly property var player: MatusMprisService.activePlayer
    readonly property color chromeColor: Theming.shellSurface
    readonly property real chromeOpacity: Theming.shellSurfaceOpacity
    // Inset only non-docked edges so the shell border remains visible around the blurred art
    readonly property var _bgInsets: {
        const b = Theming.shellBorderWidth
        if (!overlay.isConnected)
            return {
                l: b,
                r: b,
                t: b,
                b: b
            }
        const start = overlay.growthEdge === BarGeometry.Edge.Start
        if (overlay.isSideOpen)
            return {
                l: start ? 0 : b,
                r: start ? b : 0,
                t: (overlay.isHugging && overlay.isDockedTop) ? 0 : b,
                b: (overlay.isHugging && overlay.isDockedBottom) ? 0 : b
            }
        return {
            l: (overlay.isHugging && overlay.isLeft) ? 0 : b,
            r: (overlay.isHugging && overlay.isRight) ? 0 : b,
            t: start ? 0 : b,
            b: start ? b : 0
        }
    }
    // Match BarPopoutBackground corner rounding (minus border inset) so blurred art never bleeds past the border
    readonly property var _bgCorners: {
        const b = Theming.shellBorderWidth
        if (!overlay.isConnected) {
            const r = Math.max(0, Theming.radiusLg - b)
            return {
                tl: r,
                tr: r,
                bl: r,
                br: r
            }
        }
        const r = Math.max(0, overlay.roundedCornerRadius - b)
        const start = overlay.growthEdge === BarGeometry.Edge.Start
        if (overlay.isSideOpen) {
            const c = {
                tl: start ? 0 : r,
                tr: start ? r : 0,
                bl: start ? 0 : r,
                br: start ? r : 0
            }
            if (overlay.isHugging) {
                if (overlay.isDockedTop)
                    c[start ? "tr" : "tl"] = 0
                if (overlay.isDockedBottom)
                    c[start ? "br" : "bl"] = 0
            }
            return c
        }
        const c = {
            tl: start ? 0 : r,
            tr: start ? 0 : r,
            bl: start ? r : 0,
            br: start ? r : 0
        }
        if (overlay.isHugging) {
            if (overlay.isLeft)
                c[start ? "bl" : "tl"] = 0
            if (overlay.isRight)
                c[start ? "br" : "tr"] = 0
        }
        return c
    }

    signal closeFinished

    function open() {
        MatusLogger.log("MP", "Opening media player")
        overlay.open()
    }

    function close() {
        MatusLogger.log("MP", "Closing media player")
        overlay.close()
    }

    function toggle() {
        toggleWithAnchor(null)
    }

    function toggleWithAnchor(widget) {
        overlay.anchorWidget = widget || null
        overlay.toggle()
    }

    anchors.fill: parent

    BarPopout {
        id: overlay

        bar: root.bar
        toggleWidgetId: "mediaPlayer"
        popupWidth: root.popupWidth
        popupHeight: root.popupHeight
        contentHeight: contentInner.implicitHeight + root.contentPadding * 2
        onCloseRequested: root.close()
        onCloseFinished: {
            overlay.anchorWidget = null
            root.closeFinished()
        }

        Item {
            anchors.fill: parent

            // Blurred album art background: single-FBO rounded clip
            ClippingRectangle {
                anchors.fill: parent
                anchors.leftMargin: root._bgInsets.l
                anchors.rightMargin: root._bgInsets.r
                anchors.topMargin: root._bgInsets.t
                anchors.bottomMargin: root._bgInsets.b
                topLeftRadius: root._bgCorners.tl
                topRightRadius: root._bgCorners.tr
                bottomLeftRadius: root._bgCorners.bl
                bottomRightRadius: root._bgCorners.br
                color: "transparent"
                opacity: root.chromeOpacity
                visible: !!(root.player && root.player.trackArtUrl.length > 0)

                // Source only for blur MultiEffect; capped decode height saves VRAM
                Image {
                    id: bgArt

                    anchors.fill: parent
                    source: root.player ? root.player.trackArtUrl : ""
                    sourceSize.height: 300
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    retainWhileLoading: true
                    visible: false
                }

                MultiEffect {
                    anchors.fill: bgArt
                    source: bgArt
                    blurEnabled: true
                    blur: 1
                    saturation: 0.3
                    brightness: -0.3
                }
            }

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: root._bgInsets.l
                anchors.rightMargin: root._bgInsets.r
                anchors.topMargin: root._bgInsets.t
                anchors.bottomMargin: root._bgInsets.b
                color: Theming.transparentize(root.chromeColor, 0.30)
                topLeftRadius: root._bgCorners.tl
                topRightRadius: root._bgCorners.tr
                bottomLeftRadius: root._bgCorners.bl
                bottomRightRadius: root._bgCorners.br
                visible: root.player && root.player.trackArtUrl.length > 0
            }

            Column {
                id: contentInner

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Theming.panelPadding + 15 * Theming.paddingMultiplier
                anchors.rightMargin: Theming.panelPadding + 15 * Theming.paddingMultiplier
                anchors.topMargin: root.contentPadding
                spacing: Theming.spacingLg
                focus: true
                Keys.onPressed: function (event) {
                    if (event.key === Qt.Key_Escape) {
                        root.close()
                        event.accepted = true
                    }
                }

                MediaPlayerContent {
                    width: parent.width
                    revealActive: root.isOpen
                    isOpen: root.isOpen
                    onFocusRequested: {
                        if (root.isOpen)
                            root.close()
                    }
                }
            }
        }
    }
}

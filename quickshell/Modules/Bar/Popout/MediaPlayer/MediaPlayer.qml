pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Core
import qs.Services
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
                radius: Theming.radiusLg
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
                color: Theming.transparentize(root.chromeColor, 0.30)
                radius: Theming.radiusLg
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

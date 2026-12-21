pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Modules.Bar.Popout
import qs.Modules.Drawers.Dock as Dock

BarPopout {
    id: root

    property var app: null
    readonly property bool cardHovered: previewHover.hovered

    property bool _pendingOpen: false
    property real _switchProgress: 1
    readonly property real _pad: 8 * Theming.paddingMultiplier
    readonly property real _thumbWidth: 244 * Theming.paddingMultiplier
    readonly property real _thumbHeight: 138 * Theming.paddingMultiplier
    readonly property real _maxWidth: bar && bar.screen ? Math.max(_thumbWidth + 2 * _pad, bar.screen.width * 0.65) : 800 * Theming.paddingMultiplier

    function showApp(widget, appData) {
        if (isOpen && anchorWidget === widget && app === appData)
            return
        if (isOpen) {
            anchorWidget = widget
            app = appData
            cardsView.resetScroll()
            reanchor()
            switchAnim.restart()
            return
        }
        anchorWidget = widget
        app = appData
        cardsView.resetScroll()
        _pendingOpen = true
        // Defer open() one frame so the cards Repeater settles implicitWidth/implicitHeight before performOpen() anchors.
        Qt.callLater(() => {
            if (root._pendingOpen && root.app !== null) {
                root._pendingOpen = false
                root.open()
            }
        })
    }

    function hidePreview() {
        _pendingOpen = false
        if (isOpen)
            close()
    }

    popupWidth: Math.round(Math.min(cardsView.implicitWidth + 2 * _pad, _maxWidth))
    popupHeight: Math.round(cardsView.implicitHeight + 2 * _pad)
    contentHeight: popupHeight

    onPopupWidthChanged: {
        if (isOpen)
            reanchor()
    }

    onContentHeightChanged: {
        if (isOpen)
            reanchor()
    }

    onCloseRequested: close()

    onCloseFinished: {
        _pendingOpen = false
        anchorWidget = null
        app = null
    }

    Component.onCompleted: MatusOverlays.taskbarPreviewPopup = root

    Component.onDestruction: {
        if (MatusOverlays.taskbarPreviewPopup === root)
            MatusOverlays.taskbarPreviewPopup = null
    }

    MatusAnim {
        id: switchAnim

        type: MatusAnim.Type.FastEffects
        target: root
        property: "_switchProgress"
        from: 0
        to: 1
    }

    HoverHandler {
        id: previewHover
    }

    Dock.DockPreviewCards {
        id: cardsView

        anchors.fill: parent
        anchors.margins: root._pad
        app: root.app
        active: root.app !== null && (root.isOpen || root._pendingOpen || root.contentSpatialProgress > 0)
        cardPadding: root._pad
        thumbWidth: root._thumbWidth
        thumbHeight: root._thumbHeight
        opacity: 0.45 + 0.55 * root._switchProgress

        transform: Translate {
            y: 6 * Theming.paddingMultiplier * (1 - root._switchProgress)
        }
    }
}

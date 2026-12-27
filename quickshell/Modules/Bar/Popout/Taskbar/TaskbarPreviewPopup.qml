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
    property real _cachedWidth: 0
    property real _cachedHeight: 0
    readonly property real _pad: 8 * Theming.paddingMultiplier
    readonly property real _thumbWidth: 244 * Theming.paddingMultiplier
    readonly property real _thumbHeight: 138 * Theming.paddingMultiplier
    readonly property real _maxWidth: 2 * _thumbWidth + 3 * _pad
    readonly property real _measuredWidth: Math.round(Math.min(cardsView.implicitWidth + 2 * _pad, _maxWidth))
    readonly property real _measuredHeight: Math.round(cardsView.implicitHeight + 2 * _pad)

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

    toggleWidgetId: "taskbar"
    // Keep last open size during close so closeSurface.dentReach doesn't collapse when cards deactivate.
    popupWidth: cardsView.active ? _measuredWidth : (_cachedWidth > 0 ? Math.round(_cachedWidth) : _measuredWidth)
    popupHeight: cardsView.active ? _measuredHeight : (_cachedHeight > 0 ? Math.round(_cachedHeight) : _measuredHeight)
    contentHeight: popupHeight

    on_MeasuredWidthChanged: {
        if (cardsView.active && cardsView.implicitWidth > 0)
            _cachedWidth = _measuredWidth
    }

    on_MeasuredHeightChanged: {
        if (cardsView.active && cardsView.implicitHeight > 0)
            _cachedHeight = _measuredHeight
    }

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
        _cachedWidth = 0
        _cachedHeight = 0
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

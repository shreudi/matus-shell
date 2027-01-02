pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Bar

// Screen-corner anchored notification popup stack.
PanelWindow {
    id: root

    required property var bar
    property bool suppressed: false

    readonly property real _windowScreenX: root._atLeft ? 0 : (root.screen ? (root.screen.width - root.width - Math.round(root._sideMargin - root._rightSwipeBuffer)) : 0)
    readonly property real _windowScreenY: root._atTop ? Math.round(root._baseVerticalMargin - root._verticalSwipeBuffer) : (root.screen ? (root.screen.height - root.height - Math.round(root._baseVerticalMargin - root._verticalSwipeBuffer)) : 0)
    readonly property int _popupWidth: 380
    readonly property int _maxVisible: MatusNotificationService.maxPopupCount
    readonly property int _peek: Math.round(6 * Theming.paddingMultiplier)
    readonly property int _fanGap: Theming.spacingXs
    readonly property int _overshootBuffer: MatusConfig.animation.overshootEnabled ? MatusMotion.panelOvershootBuffer : 0
    readonly property int _shadowBuffer: MatusConfig.appearance.shadows.enabled ? Math.ceil(Theming.shellShadowBlurMax) : 0
    readonly property int _leftSwipeBuffer: Math.max(_overshootBuffer * 4, _popupWidth, _shadowBuffer)
    readonly property int _rightSwipeBuffer: Math.max(_overshootBuffer, _shadowBuffer)
    readonly property int _verticalSwipeBuffer: Math.max(_overshootBuffer, _shadowBuffer)
    readonly property string _anchorPosition: MatusConfig.notifications.position
    readonly property bool _atTop: root._anchorPosition.startsWith("top")
    readonly property bool _atLeft: root._anchorPosition.endsWith("left")
    readonly property bool _growDown: root._atTop
    readonly property bool _barOnSameSide: bar && bar.geometry ? ((bar.geometry.isVertical) ? false : ((bar.geometry.orientation === BarGeometry.Orientation.Horizontal && bar.geometry.edge === BarGeometry.Edge.End) !== root._atTop)) : false
    readonly property bool _barOnSideSide: bar && bar.geometry && bar.geometry.isVertical ? ((bar.geometry.edge === BarGeometry.Edge.Start && root._atLeft) || (bar.geometry.edge === BarGeometry.Edge.End && !root._atLeft)) : false
    readonly property real _baseVerticalMargin: Theming.barPadding + ((bar && bar.geometry.frameInset > 0 && !bar.state.fullscreen) ? bar.geometry.frameInset : 0) + (MatusConfig.appearance.screenCorners.radius > 0 ? Math.round(MatusConfig.appearance.screenCorners.radius / 2) : 0)
    readonly property real _barClearance: (bar && !bar.state.fullscreen && root._barOnSameSide) ? (((bar.geometry.orientation === BarGeometry.Orientation.Horizontal && bar.geometry.edge === BarGeometry.Edge.End) ? (bar.geometry.windowHeight - (bar.geometry.isDynamicIslandPill ? Math.min(bar.geometry.startPos, bar.geometry.windowHeight - bar.geometry.dynamicIslandFarEdge) : bar.geometry.startPos)) : (bar.geometry.isDynamicIslandPill ? Math.max(bar.geometry.endPos, bar.geometry.dynamicIslandFarEdge) : bar.geometry.endPos)) * (bar.state.revealProgress !== undefined ? bar.state.revealProgress : 1)) : 0
    readonly property real _barSideClearance: (bar && !bar.state.fullscreen && root._barOnSideSide) ? (((bar.geometry.isVertical) ? (bar.geometry.edge === BarGeometry.Edge.Start ? bar.geometry.endPos : (bar.geometry.windowWidth - bar.geometry.startPos)) : 0) * (bar.state.revealProgress !== undefined ? bar.state.revealProgress : 1)) : 0
    // Skip frameInset when a side bar occupies that edge so it isn't double-counted.
    readonly property real _sideMargin: Theming.barPadding + ((bar && bar.geometry.frameInset > 0 && !bar.state.fullscreen && !root._barOnSideSide) ? bar.geometry.frameInset : 0) + (MatusConfig.appearance.screenCorners.radius > 0 ? Math.round(MatusConfig.appearance.screenCorners.radius / 2) : 0) + root._barSideClearance
    readonly property int _contentX: root._atLeft ? Math.round(root._sideMargin) : root._leftSwipeBuffer
    readonly property int _exitDuration: MatusMotion.durationMedium3 + 100
    readonly property var _allPopups: MatusNotificationService.popups || []
    readonly property var _visiblePopups: {
        const out = []
        for (let i = 0; i < root._allPopups.length && out.length < root._maxVisible; i++)
            out.push(root._allPopups[i])
        for (let i = 0; i < root._exitQueue.length; i++) {
            const it = root._exitQueue[i].item
            if (out.indexOf(it) < 0)
                out.push(it)
        }
        out.sort(function (a, b) {
            const diff = (b.createdAt || 0) - (a.createdAt || 0)
            if (diff !== 0)
                return diff
            return (b.notifId || 0) - (a.notifId || 0)
        })
        return out
    }
    readonly property bool _hasPopups: root._visiblePopups.length > 0 || root._allPopups.length > 0
    readonly property real _stackTopY: root._atTop ? (root._verticalSwipeBuffer + Math.round(root._barClearance)) : Math.max(0, root.height - root._verticalSwipeBuffer - Math.round(root._barClearance) - popupListView.contentHeight)
    readonly property real _stackBottomY: root._atTop ? (root._verticalSwipeBuffer + Math.round(root._barClearance) + popupListView.contentHeight) : (root.height - root._verticalSwipeBuffer - Math.round(root._barClearance))
    readonly property bool _interacted: (hoverArea.containsMouse || popupListView.cardsHovered || popupListView.dragActive) && root._hasPopups
    readonly property bool _expanded: root._interacted || fanHoldTimer.running

    property var _exitQueue: []
    property var _prevAll: []
    property real _settledStackTopY: root._stackTopY
    property real _fanProgress: root._expanded ? 1.0 : 0.0
    property bool _lastInteractionWasDrag: false
    property int _relativeTimeTick: 0

    signal closeFinished

    function _isExiting(item) {
        if (!item)
            return false
        return root._exitQueue.some(function (e) {
            return e.item === item
        })
    }

    WlrLayershell.namespace: "matushell:notifpopup"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    visible: root._hasPopups && !root.suppressed
    screen: bar ? bar.screen : null
    implicitWidth: _popupWidth + _leftSwipeBuffer + _rightSwipeBuffer
    implicitHeight: screen ? Math.round(screen.height - root._baseVerticalMargin) : 800

    on_HasPopupsChanged: {
        if (!root._hasPopups)
            root.closeFinished()
    }

    on_AllPopupsChanged: {
        const all = root._allPopups
        const now = Date.now()
        const add = []
        for (let i = 0; i < root._prevAll.length; i++) {
            const it = root._prevAll[i]
            if (all.indexOf(it) < 0 && !root._exitQueue.some(function (e) {
                return e.item === it
            }))
                add.push({
                    "item": it,
                    "t": now
                })
        }
        if (add.length > 0)
            root._exitQueue = root._exitQueue.concat(add)
        root._prevAll = all.slice()
    }

    on_InteractedChanged: {
        if (root._interacted) {
            root._lastInteractionWasDrag = false
            MatusNotificationService.setPopupsPaused(true)
        } else if (!root._lastInteractionWasDrag) {
            MatusNotificationService.setPopupsPaused(false)
        }
        fanHoldTimer.restart()
    }

    on_ExpandedChanged: {
        if (root._expanded)
            MatusNotificationService.setPopupsPaused(true)
    }

    on_FanProgressChanged: {
        if (!root._expanded && root._fanProgress <= 0)
            MatusNotificationService.setPopupsPaused(false)
    }

    on_StackTopYChanged: {
        if (root._expanded || root._fanProgress > 0)
            root._settledStackTopY = root._stackTopY
        else
            maskSettleTimer.restart()
    }

    mask: Region {
        x: popupListView.dragActive ? 0 : root._contentX
        y: Math.round(root._settledStackTopY)
        width: popupListView.dragActive ? root.width : root._popupWidth
        height: Math.round(Math.max(0, root._stackBottomY - root._settledStackTopY))
    }

    anchors {
        top: root._atTop
        bottom: !root._atTop
        left: root._atLeft
        right: !root._atLeft
    }

    WlrLayershell.margins {
        top: root._atTop ? Math.round(root._baseVerticalMargin - root._verticalSwipeBuffer) : 0
        bottom: root._atTop ? 0 : Math.round(root._baseVerticalMargin - root._verticalSwipeBuffer)
        right: root._atLeft ? 0 : Math.round(root._sideMargin - root._rightSwipeBuffer)
    }

    // Shared blur backdrop for popup cards (avoids per-delegate wallpaper blurs)
    MatusGlassSource {
        id: glassBackdrop

        active: Theming.liquidGlassActive && root.visible
        preblur: true
        screen: root.screen
        wallpaperUrl: MatusWallpaperService.wallpaperUrlForScreen(root.screen)
        blurMax: Theming.liquidBlurMax
        cacheSource: MatusWallpaperService.previewPath.length === 0
    }

    // Shared 30s tick for relative timestamps
    Timer {
        interval: 30000
        repeat: true
        running: MatusNotificationService.popups.length > 0
        onTriggered: root._relativeTimeTick++
    }

    // Exit-queue expiry timer
    Timer {
        interval: 50
        repeat: true
        running: root._exitQueue.length > 0
        onTriggered: {
            const now = Date.now()
            const keep = root._exitQueue.filter(function (e) {
                return now - e.t < root._exitDuration
            })
            if (keep.length !== root._exitQueue.length)
                root._exitQueue = keep
        }
    }

    // Minimum hold after interaction
    Timer {
        id: fanHoldTimer

        interval: 1000
    }

    // Debounces input-mask updates
    Timer {
        id: maskSettleTimer

        interval: 150
        onTriggered: root._settledStackTopY = root._stackTopY
    }

    Behavior on _fanProgress {
        NumberAnimation {
            duration: root._expanded ? MatusMotion.durationMedium4 : MatusMotion.durationMedium3
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._expanded ? MatusMotion.curveEmphasizedDecel : MatusMotion.curveEmphasizedAccel
        }
    }

    Connections {
        function onPopupAdded(notifData) {
            if ((root._expanded || root._fanProgress > 0) && notifData)
                notifData.pauseTimer()
        }

        target: MatusNotificationService
    }

    MouseArea {
        id: hoverArea

        x: root._contentX
        y: root._stackTopY
        width: root._popupWidth
        height: Math.round(root._stackBottomY - root._stackTopY)
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }

    // Popup deck ListView
    Item {
        id: listContainer

        anchors.fill: parent
        anchors.topMargin: root._atTop ? (root._verticalSwipeBuffer + Math.round(root._barClearance)) : 0
        anchors.bottomMargin: root._atTop ? 0 : (root._verticalSwipeBuffer + Math.round(root._barClearance))

        ListView {
            id: popupListView

            property real fanProgress: root._fanProgress
            property int peek: root._peek
            property int fanGap: root._fanGap
            property bool atLeft: root._atLeft
            property bool growDown: root._growDown
            property int contentX: root._contentX
            property real windowScreenX: root._windowScreenX
            property real windowScreenY: root._windowScreenY
            property real listY: listContainer.y
            property int activeDrags: 0
            property int hoveredCards: 0
            property var cardPresence: ({})
            readonly property bool dragActive: activeDrags > 0
            readonly property bool cardsHovered: hoveredCards > 0
            readonly property bool interacted: root._interacted

            function isExiting(item) {
                return root._isExiting(item)
            }

            function presenceFor(index) {
                const item = root._visiblePopups[index]
                if (!item)
                    return 0
                const val = cardPresence[item.notifId]
                return val !== undefined ? val : 1.0
            }

            function setCardPresence(notifId, value) {
                if (notifId === undefined || notifId === null)
                    return
                const cur = cardPresence[notifId]
                if (cur !== undefined && Math.abs(cur - value) < 0.005)
                    return
                const next = Object.assign({}, cardPresence)
                next[notifId] = value
                cardPresence = next
            }

            function clearCardPresence(notifId) {
                if (notifId === undefined || notifId === null || cardPresence[notifId] === undefined)
                    return
                const next = Object.assign({}, cardPresence)
                delete next[notifId]
                cardPresence = next
            }

            onDragActiveChanged: {
                if (dragActive)
                    root._lastInteractionWasDrag = true
            }

            anchors.fill: parent
            orientation: Qt.Vertical
            verticalLayoutDirection: root._atTop ? ListView.TopToBottom : ListView.BottomToTop
            spacing: 0
            clip: false
            interactive: false
            currentIndex: -1

            displaced: Transition {
                NumberAnimation {
                    property: "y"
                    duration: MatusMotion.durationMedium4
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveEmphasizedDecel
                }
            }

            model: ScriptModel {
                objectProp: "notifId"
                values: root._visiblePopups
            }

            delegate: NotificationPopupCard {
                id: card

                property bool _wasHovered: false
                property bool _wasDragging: false
                readonly property var _trackedNotifId: notifData ? notifData.notifId : null

                backdrop: glassBackdrop
                relativeTimeTick: root._relativeTimeTick

                onPresenceChanged: popupListView.setCardPresence(_trackedNotifId, presence)

                onDismissRequested: {
                    if (notifData)
                        MatusNotificationService.dismissPopup(notifData)
                }

                onDragActiveChanged: {
                    if (dragActive !== _wasDragging) {
                        _wasDragging = dragActive
                        popupListView.activeDrags = Math.max(0, popupListView.activeDrags + (dragActive ? 1 : -1))
                        fanHoldTimer.restart()
                    }
                }

                onHoveredChanged: {
                    if (card.hovered !== _wasHovered) {
                        _wasHovered = card.hovered
                        popupListView.hoveredCards = Math.max(0, popupListView.hoveredCards + (card.hovered ? 1 : -1))
                    }
                }

                Component.onCompleted: popupListView.setCardPresence(_trackedNotifId, presence)

                Component.onDestruction: {
                    popupListView.clearCardPresence(_trackedNotifId)
                    if (_wasDragging)
                        popupListView.activeDrags = Math.max(0, popupListView.activeDrags - 1)
                    if (_wasHovered)
                        popupListView.hoveredCards = Math.max(0, popupListView.hoveredCards - 1)
                }
            }
        }
    }
}

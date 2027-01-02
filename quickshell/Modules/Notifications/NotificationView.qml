pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

// Shared notification center view with active/history tabs.
FocusScope {
    id: root

    property bool isOpen: false
    property bool backdropActive: root.isOpen

    property var _notifModel: []
    property int _activeTab: 0
    property int _timeTick: 0

    signal closeRequested

    function _syncModel() {
        var active = []
        var src = MatusNotificationService.notifications
        for (let i = 0; i < src.length; i++) {
            if (!src[i].closed)
                active.push(src[i])
        }
        root._notifModel = active
    }

    function _setTab(idx) {
        if (idx === root._activeTab || tabStack.busy)
            return
        root._activeTab = idx
        if (idx === 1)
            tabStack.push(historyTab)
        else
            tabStack.pop()
    }

    function resetTab() {
        if (root._activeTab === 0)
            return
        root._activeTab = 0
        tabStack.pop(StackView.Immediate)
    }

    function _resetEntrance() {
        headerTextAnim.reset()
    }

    function _startEntrance() {
        headerTextAnim.start()
    }

    function _refresh() {
        _syncModel()
        _timeTick++
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        _refresh()
        _resetEntrance()
        Qt.callLater(_startEntrance)
    }

    on_ActiveTabChanged: headerBadge.triggerLeap()

    Component.onCompleted: {
        if (isOpen) {
            _refresh()
            Qt.callLater(_startEntrance)
        }
    }

    Keys.onPressed: function (event) {
        if (event.key === Qt.Key_Escape) {
            root.closeRequested()
            event.accepted = true
        }
    }

    // Shared blur backdrop for grouped notification cards (avoids per-delegate wallpaper blurs)
    MatusGlassSource {
        id: softBackdrop

        active: Theming.liquidGlassActive && root.backdropActive
        preblur: true
        screen: root.QsWindow?.window?.screen ?? null
        wallpaperUrl: MatusWallpaperService.wallpaperUrlForScreen(root.QsWindow?.window?.screen ?? null)
        blurMax: Theming.resolveLiquidRecipe("soft").blur
        cacheSource: MatusWallpaperService.previewPath.length === 0
    }

    // Refreshes relative timestamps while open
    Timer {
        id: timeTickTimer

        interval: 30000
        repeat: true
        running: root.isOpen
        onTriggered: root._timeTick++
    }

    Connections {
        function onCloseListRequested() {
            root.closeRequested()
        }

        function onNotificationAdded(notifData) {
            if (!notifData.closed)
                root._notifModel = [notifData].concat(root._notifModel)
        }

        function onNotificationRemoved(notifData) {
            var idx = root._notifModel.indexOf(notifData)
            if (idx >= 0) {
                const newList = root._notifModel.slice()
                newList.splice(idx, 1)
                root._notifModel = newList
            }
        }

        function onNotificationsChanged() {
            if (MatusNotificationService.notifications.length === 0)
                root._notifModel = []
        }

        target: MatusNotificationService
        enabled: root.isOpen
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Theming.spacingMd

        // Header: tinted icon badge + tab title + live count subtitle
        RowLayout {
            Layout.fillWidth: true
            spacing: Theming.spacing

            MatusIconButton {
                id: headerBadge

                Layout.alignment: Qt.AlignVCenter
                clickable: false
                buttonSize: Math.round(48 * Theming.paddingMultiplier)
                iconSize: Theming.iconSizeLg
                iconName: root._activeTab === 0 ? "notifications" : "history"
                bgColor: Theming.primaryContainer
                iconColor: Theming.primaryContainerOn
                restShape: MaterialShape.Shape.Cookie7Sided
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: Theming.spacingXs

                MatusText {
                    id: headerTitle

                    text: root._activeTab === 0 ? "Notifications" : "History"
                    size: Theming.fontSizeNormal
                    weight: MatusText.Weight.DemiBold
                    color: Theming.surfaceOn
                    onTextChanged: {
                        if (root.isOpen && !headerTextAnim.running)
                            headerChangeAnim.restart()
                    }

                    PopAnim {
                        id: headerTextAnim

                        target: headerTitle
                        delayBase: 160
                    }

                    ParallelAnimation {
                        id: headerChangeAnim

                        NumberAnimation {
                            target: headerTitle
                            property: "opacity"
                            from: 0.2
                            to: 1.0
                            duration: MatusMotion.durationFastEffects
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveFastEffects
                        }

                        NumberAnimation {
                            target: headerTitle
                            property: "scale"
                            from: 0.92
                            to: 1.0
                            duration: MatusMotion.durationFastSpatial
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveFastSpatial
                        }
                    }
                }

                MatusText {
                    text: root._activeTab === 0 ? MatusNotificationService.notificationCount + " active" : MatusNotificationService.historyCount + " entries"
                    size: Theming.fontSizeSmall
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
            }

            // Clear button
            MatusIconButton {
                Layout.alignment: Qt.AlignVCenter
                buttonSize: Math.round(34 * Theming.paddingMultiplier)
                iconSize: Theming.iconSizeLg
                iconName: "clear_all"
                restShape: MaterialShape.Shape.Square
                morphShape: MaterialShape.Shape.Slanted
                engage: MatusIconButton.Engage.Morph
                bgColor: Theming.primaryContainer
                iconColor: Theming.primaryContainerOn
                enabled: !tabStack.busy && (root._activeTab === 0 ? MatusNotificationService.notificationCount > 0 : MatusNotificationService.historyCount > 0)
                onClicked: {
                    if (root._activeTab === 1) {
                        MatusNotificationService.clearHistory()
                    } else {
                        root._notifModel = []
                        MatusNotificationService.clearAll()
                    }
                }
            }

            // Tab cycle button
            MatusIconButton {
                Layout.alignment: Qt.AlignVCenter
                buttonSize: Math.round(34 * Theming.paddingMultiplier)
                iconSize: Theming.iconSizeLg
                iconName: root._activeTab === 0 ? "history" : "arrow_back"
                restShape: MaterialShape.Shape.Circle
                morphShape: MaterialShape.Shape.Cookie6Sided
                engage: MatusIconButton.Engage.Morph
                bgColor: Theming.primaryContainer
                iconColor: Theming.primaryContainerOn
                enabled: !tabStack.busy
                onClicked: root._setTab(root._activeTab === 0 ? 1 : 0)
            }
        }

        // Animated tab stack
        StackView {
            id: tabStack

            readonly property real _tabSlideOffset: Theming.spacingXl * 2

            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: busy
            initialItem: liveTab

            pushEnter: Transition {
                PropertyAction {
                    target: historyTab.slideTransform
                    property: "x"
                    value: tabStack._tabSlideOffset
                }

                SlideAnim {
                    target: historyTab
                    slide: historyTab.slideTransform
                    offset: tabStack._tabSlideOffset
                }
            }

            pushExit: Transition {
                ParallelAnimation {
                    NumberAnimation {
                        target: liveTab
                        property: "opacity"
                        from: 1
                        to: 0
                        duration: MatusMotion.durationFastSpatial
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveFastEffects
                    }

                    NumberAnimation {
                        target: liveTab.slideTransform
                        property: "x"
                        from: 0
                        to: -tabStack._tabSlideOffset
                        duration: MatusMotion.durationFastSpatial
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandardAccel
                    }
                }
            }

            popEnter: Transition {
                PropertyAction {
                    target: liveTab.slideTransform
                    property: "x"
                    value: -tabStack._tabSlideOffset
                }

                SlideAnim {
                    target: liveTab
                    slide: liveTab.slideTransform
                    offset: -tabStack._tabSlideOffset
                }
            }

            popExit: Transition {
                ParallelAnimation {
                    NumberAnimation {
                        target: historyTab
                        property: "opacity"
                        from: 1
                        to: 0
                        duration: MatusMotion.durationFastSpatial
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveFastEffects
                    }

                    NumberAnimation {
                        target: historyTab.slideTransform
                        property: "x"
                        from: 0
                        to: tabStack._tabSlideOffset
                        duration: MatusMotion.durationFastSpatial
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandardAccel
                    }
                }
            }

            // Live notifications tab
            NotificationTab {
                id: liveTab

                listModel: root._notifModel
                panelOpen: root.isOpen
                timeTick: root._timeTick
            }

            // History tab hidden until pushed
            NotificationTab {
                id: historyTab

                visible: false
                listModel: (root.isOpen && root._activeTab === 1) ? MatusNotificationService.historyList : []
                isHistory: true
                panelOpen: root.isOpen
                timeTick: root._timeTick
            }
        }
    }

    // Active or history tab page
    component NotificationTab: Rectangle {
        id: tab

        property var listModel: []
        property bool isHistory: false
        property bool panelOpen: false
        property int timeTick: 0
        readonly property alias slideTransform: tabSlide

        readonly property var _groupedModel: tab._groupList(tab.listModel)
        readonly property bool _empty: tab._groupedModel.length === 0

        function _groupList(items) {
            if (!items || items.length === 0)
                return []

            var map = new Map()
            var order = []

            for (var i = 0; i < items.length; i++) {
                var n = items[i]
                if (!n || n.closed)
                    continue
                var key = (n.appName || n.desktopEntry || n.displayAppName || "System").trim()
                if (!key)
                    key = "System"

                var grp = map.get(key)
                if (!grp) {
                    grp = {
                        "groupKey": key,
                        "appName": (n.displayAppName || n.appName || key),
                        "appIcon": n.appIcon || "",
                        "latestTime": n.timestamp ?? n.createdAt ?? 0,
                        "isCritical": n.urgency === 2 || n.isCritical,
                        "notifications": []
                    }
                    map.set(key, grp)
                    order.push(grp)
                }

                grp.notifications.push(n)
                if (n.urgency === 2 || n.isCritical)
                    grp.isCritical = true

                var t = n.timestamp ?? n.createdAt ?? 0
                if (t > grp.latestTime)
                    grp.latestTime = t
            }

            return order
        }

        function _resetEntrance() {
            emptyTitleAnim.reset()
            emptyCaptionAnim.reset()
        }

        function _startEntrance() {
            emptyTitleAnim.start()
            emptyCaptionAnim.start()
        }

        width: tabStack.width
        height: tabStack.height
        color: "transparent"
        radius: Theming.radiusLg

        onVisibleChanged: {
            if (visible && panelOpen && _empty) {
                emptyCookie.triggerLeap()
                _resetEntrance()
                Qt.callLater(_startEntrance)
            }
        }

        onPanelOpenChanged: {
            if (panelOpen && visible && _empty)
                emptyLeapTimer.start()
        }

        on_EmptyChanged: {
            if (_empty && visible && panelOpen) {
                emptyCookie.triggerLeap()
                _resetEntrance()
                Qt.callLater(_startEntrance)
            }
        }

        transform: Translate {
            id: tabSlide
        }

        // Card list
        Item {
            anchors.fill: parent
            visible: !tab._empty

            ListView {
                id: notifListView

                anchors.fill: parent
                clip: true
                spacing: Theming.spacing
                cacheBuffer: 400
                layer.enabled: tab.panelOpen && tab.visible && contentHeight > height
                layer.effect: MatusFadeEffect {
                    view: notifListView
                }

                displaced: Transition {
                    NumberAnimation {
                        property: "y"
                        duration: MatusMotion.durationMedium2
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandard
                    }
                }

                move: Transition {
                    NumberAnimation {
                        property: "y"
                        duration: MatusMotion.durationMedium2
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandard
                    }
                }

                model: ScriptModel {
                    objectProp: "groupKey"
                    values: tab._groupedModel
                }

                delegate: NotificationGroupedCard {
                    width: notifListView.width
                    panelOpen: tab.panelOpen
                    timeTick: tab.timeTick
                    glassBackdrop: softBackdrop

                    onDismissGroupClicked: function (notifs) {
                        if (tab.isHistory) {
                            var ids = []
                            for (var i = 0; i < notifs.length; i++)
                                ids.push(notifs[i].notifId)
                            MatusNotificationService.removeFromHistoryBatch(ids)
                        } else {
                            for (var j = 0; j < notifs.length; j++)
                                MatusNotificationService.dismissNotification(notifs[j])
                        }
                    }

                    onDismissNotificationClicked: function (notif) {
                        if (tab.isHistory)
                            MatusNotificationService.removeFromHistory(notif.notifId)
                        else
                            MatusNotificationService.dismissNotification(notif)
                    }

                    onActionInvoked: {
                        MatusNotificationService.closeListRequested()
                    }

                    onLinkClicked: {
                        MatusNotificationService.closeListRequested()
                    }
                }

                ScrollBar.vertical: MatusScrollBar {
                    flickable: notifListView
                }

                MatusTrackpadWheel {
                    flickable: notifListView
                }
            }
        }

        // Empty state
        Item {
            anchors.fill: parent
            visible: tab._empty

            Item {
                anchors.fill: parent
                anchors.bottomMargin: Math.round(10 * Theming.paddingMultiplier)

                MaterialStateCookie {
                    id: emptyCookie

                    shape: MaterialShape.Shape.SoftBurst
                    contentMode: MaterialStateCookie.ContentMode.IconOnly
                    iconName: tab.isHistory ? "history" : "notifications_off"
                    containerColor: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
                    iconColor: Theming.withAlpha(Theming.surfaceOn, 0.7)
                    verticalCenterOffset: -(Theming.spacingLg + Theming.spacingMd)
                }

                Column {
                    anchors.top: emptyCookie.bottom
                    anchors.topMargin: Theming.spacingLg
                    anchors.horizontalCenter: emptyCookie.horizontalCenter
                    spacing: Theming.spacingSm

                    MatusText {
                        id: emptyTitle

                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tab.isHistory ? "No History" : "No Notifications"
                        size: Theming.fontSizeLarger
                        axes: ({
                                "wght": 800,
                                "wdth": 100
                            })

                        PopAnim {
                            id: emptyTitleAnim

                            target: emptyTitle
                            delayBase: 160
                        }
                    }

                    MatusText {
                        id: emptyCaption

                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tab.isHistory ? "Nothing here yet" : "You're all caught up"
                        color: Theming.surfaceOn
                        size: Theming.fontSizeSmallie
                        opacity: Theming.opacityHint

                        transform: Translate {
                            id: emptyCaptionTranslate

                            x: Math.round(20 * Theming.fontMultiplier)
                        }

                        SlideAnim {
                            id: emptyCaptionAnim

                            target: emptyCaption
                            slide: emptyCaptionTranslate
                            offset: Math.round(20 * Theming.fontMultiplier)
                            delayBase: 220
                        }
                    }
                }
            }
        }

        Timer {
            id: emptyLeapTimer

            interval: 100
            onTriggered: {
                if (tab.visible && tab.panelOpen && tab._empty) {
                    emptyCookie.triggerLeap()
                    tab._resetEntrance()
                    Qt.callLater(tab._startEntrance)
                }
            }
        }
    }
}

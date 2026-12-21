pragma ComponentBehavior: Bound

import "MarkdownDetect.js" as MarkdownDetect
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Notifications.Components

// Grouped notification card for a single app.
Item {
    id: root

    required property var modelData
    property real timeTick: 0
    property bool panelOpen: true

    readonly property var _groupData: modelData || null
    readonly property var _notifications: (_groupData && _groupData.notifications) ? _groupData.notifications : []
    readonly property int _notificationCount: _notifications.length
    readonly property var _latestNotif: _notificationCount > 0 ? _notifications[0] : null
    readonly property bool _isCritical: _groupData ? !!_groupData.isCritical : false
    readonly property real _latestTime: _groupData ? (_groupData.latestTime ?? 0) : 0
    readonly property real _groupSwipeThreshold: width * 0.35
    // Cap expanded groups so huge histories don't bulk-instantiate delegates.
    readonly property int _renderCap: 100
    readonly property int _visibleCount: Math.min(_expanded || _notificationCount <= 2 ? _notificationCount : 2, _renderCap)

    property bool _expanded: false
    property bool _animateHeight: false
    property real _groupSwipeX: 0
    // Held at pre-collapse count while shrinking; trimmed by expandTimer.
    property int _renderedCount: 2

    signal dismissGroupClicked(var notifications)
    signal dismissNotificationClicked(var notifData)
    signal actionInvoked
    signal linkClicked

    function _startGroupExit(left) {
        if (left === undefined)
            left = _groupSwipeX < 0
        groupExitAnim.leftExit = left
        groupExitAnim.start()
    }

    // Match delegates by `presence` marker because Repeater child slots shift on insert.
    function _itemPresence(idx) {
        let seen = -1
        for (let i = 0; i < itemsColumn.children.length; i++) {
            const n = itemsColumn.children[i]
            if (n && n.presence !== undefined) {
                seen++
                if (seen === idx)
                    return n.presence
            }
        }
        return 0
    }

    width: parent ? parent.width : 0
    implicitHeight: contentCard.height
    height: implicitHeight
    clip: true

    onPanelOpenChanged: {
        if (!panelOpen)
            _expanded = false
    }

    on_ExpandedChanged: {
        if (root._expanded)
            _renderedCount = Math.min(root._notificationCount, root._renderCap)
        _animateHeight = true
        expandTimer.restart()
    }

    on_GroupDataChanged: {
        _groupSwipeX = 0
        contentCard.opacity = 1.0
        if (root._expanded)
            _renderedCount = Math.min(root._notificationCount, root._renderCap)
    }

    Timer {
        id: expandTimer

        interval: 350
        onTriggered: {
            root._animateHeight = false
            if (!root._expanded)
                root._renderedCount = Math.min(root._notificationCount, 2)
        }
    }

    // Group background card slides on group swipe, fades on exit
    Rectangle {
        id: contentCard

        x: root._groupSwipeX
        width: root.width
        implicitHeight: groupColumn.implicitHeight + Theming.panelPaddingSm * 2
        height: implicitHeight
        radius: Theming.radiusLg
        color: Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)

        Behavior on height {
            enabled: root._animateHeight

            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
        }

        Column {
            id: groupColumn

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theming.panelPaddingSm
            spacing: Theming.spacingSm

            // Keep the footer pill glued to the list while it reflows
            move: Transition {
                NumberAnimation {
                    property: "y"
                    duration: MatusMotion.durationMedium2
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandard
                }
            }

            // Group header
            Item {
                id: groupHeader

                width: parent.width
                implicitHeight: headerLayout.implicitHeight
                height: implicitHeight

                DragHandler {
                    id: groupSwipeHandler

                    target: null
                    xAxis.enabled: true
                    yAxis.enabled: false
                    onActiveChanged: {
                        if (!active) {
                            if (Math.abs(root._groupSwipeX) > root._groupSwipeThreshold)
                                root._startGroupExit(root._groupSwipeX < 0)
                            else
                                groupSnapBackAnim.start()
                        }
                    }
                    onTranslationChanged: root._groupSwipeX = translation.x
                }

                RowLayout {
                    id: headerLayout

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theming.spacing

                    NotificationIcon {
                        Layout.alignment: Qt.AlignVCenter
                        notifData: root._latestNotif
                        isCritical: root._isCritical
                        squircle: true
                    }

                    // App name and timestamp
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theming.spacingSm

                            MatusText {
                                text: root._groupData ? root._groupData.appName : ""
                                color: Theming.primary
                                size: Theming.fontSizeNormal
                                weight: MatusText.Weight.DemiBold
                                elide: Text.ElideRight
                            }

                            MatusText {
                                text: "\u00B7"
                                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                                size: Theming.fontSizeSmall
                            }

                            MatusText {
                                text: {
                                    root.timeTick
                                    return MatusNotificationService.relativeTime(root._latestTime)
                                }
                                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                                size: Theming.fontSizeSmall
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    // Count badge
                    NotificationGroupButton {
                        id: countBadge

                        visible: root._notificationCount > 1
                        Layout.alignment: Qt.AlignVCenter
                        iconName: "expand_more"
                        text: root._notificationCount.toString()
                        rotated: root._expanded
                        onClicked: root._expanded = !root._expanded
                    }

                    // Dismiss group button
                    NotificationGroupButton {
                        Layout.alignment: Qt.AlignVCenter
                        iconName: "close"
                        onClicked: root._startGroupExit(false)
                    }
                }
            }

            // Notifications list
            Column {
                id: itemsColumn

                width: parent.width
                spacing: Theming.spacingSm

                move: Transition {
                    NumberAnimation {
                        property: "y"
                        duration: MatusMotion.durationMedium2
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandard
                    }
                }

                Repeater {
                    model: ScriptModel {
                        objectProp: "notifId"
                        values: root._notifications.slice(0, root._renderedCount)
                    }

                    delegate: NotificationItemDelegate {
                        required property var modelData
                        required property int index

                        width: itemsColumn.width
                        notifData: modelData
                        itemIndex: index
                        isSingle: root._notificationCount === 1
                        timeTick: root.timeTick
                        onDismissClicked: function (data) {
                            root.dismissNotificationClicked(data)
                        }
                        onActionInvoked: root.actionInvoked()
                        onLinkClicked: root.linkClicked()
                    }
                }
            }

            // Expand/collapse footer
            NotificationConnectedCard {
                id: footerSegment

                width: parent.width
                implicitHeight: Math.round(28 * Theming.paddingMultiplier)
                height: implicitHeight
                visible: root._notificationCount > 2
                topFree: root._visibleCount > 0 ? 1 - root._itemPresence(root._visibleCount - 1) : 1
                bottomFree: 1.0
                customColor: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
                scale: footerArea.containsPress ? 0.98 : (footerArea.containsMouse ? 1.015 : 1.0)
                transformOrigin: Item.Center

                transform: Translate {
                    y: footerArea.containsPress ? Math.round(0.8 * Theming.paddingMultiplier) : (footerArea.containsMouse ? Math.round(-1 * Theming.paddingMultiplier) : 0)

                    Behavior on y {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }
                }

                Behavior on scale {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                // Hover/press state layer, corners track the connected segment
                Rectangle {
                    anchors.fill: parent
                    topLeftRadius: footerSegment.topLeftRadius
                    topRightRadius: footerSegment.topRightRadius
                    bottomLeftRadius: footerSegment.bottomLeftRadius
                    bottomRightRadius: footerSegment.bottomRightRadius
                    color: Theming.withAlpha(Theming.surfaceTint, footerArea.containsPress ? Theming.opacityPress : footerArea.containsMouse ? Theming.opacityHover : 0)

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: Theming.spacingSm

                    MatusIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "expand_more"
                        font.pixelSize: Theming.iconSizeSm
                        color: footerArea.containsMouse ? Theming.surfaceOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                        fill: footerArea.containsMouse ? 1.0 : 0.0
                        rotation: root._expanded ? 180 : 0

                        Behavior on fill {
                            MatusAnim {
                                type: MatusAnim.FastSpatial
                            }
                        }

                        Behavior on rotation {
                            MatusAnim {
                                type: MatusAnim.FastSpatial
                            }
                        }

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    MatusText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root._expanded ? "Show less" : ("+ " + (root._notificationCount - 2) + " more")
                        color: footerArea.containsMouse ? Theming.surfaceOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                        size: Theming.fontSizeSmaller
                        weight: MatusText.Weight.Medium

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }
                }

                MatusRipple {
                    id: footerRipple

                    anchors.fill: parent
                    cornerRadius: footerSegment.bottomLeftRadius
                    rippleColor: Theming.surfaceTint
                }

                MouseArea {
                    id: footerArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: mouse => footerRipple.triggerRipple(mouse.x, mouse.y)
                    onClicked: root._expanded = !root._expanded
                }
            }
        }

        NumberAnimation {
            id: groupSnapBackAnim

            target: root
            property: "_groupSwipeX"
            to: 0
            duration: MatusMotion.durationFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastSpatial
        }

        ParallelAnimation {
            id: groupExitAnim

            property bool leftExit: true

            onStopped: root.dismissGroupClicked(root._notifications)

            NumberAnimation {
                target: root
                property: "_groupSwipeX"
                to: groupExitAnim.leftExit ? -root.width * 1.5 : root.width * 1.5
                duration: MatusMotion.durationMedium1
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveStandardAccel
            }

            NumberAnimation {
                target: contentCard
                property: "opacity"
                to: 0
                duration: MatusMotion.durationMedium1
            }
        }
    }

    // Inner notification card delegate
    component NotificationItemDelegate: Item {
        id: itemRoot

        required property var notifData
        required property int itemIndex
        property bool isSingle: false
        property color contentColor: Theming.surfaceOn
        property real timeTick: 0
        readonly property real presence: (1 - _depart) * (innerCard.implicitHeight > 0 ? Math.min(1, height / innerCard.implicitHeight) : 0)

        readonly property real _notifTime: notifData ? (notifData.timestamp ?? notifData.createdAt ?? 0) : 0
        readonly property bool _hasActions: !!(notifData && notifData.actions && notifData.actions.length > 0)
        readonly property bool _hasSummary: !!(notifData && notifData.summary && notifData.summary.length > 0)
        readonly property bool _hasBody: !!(notifData && notifData.body && notifData.body.length > 0)
        readonly property string _imageSrc: {
            if (!notifData)
                return ""
            const raw = notifData.resolvedImage || notifData.cachedImagePath || notifData.image || ""
            if (raw.startsWith("/") && !raw.startsWith("file://"))
                return "file://" + raw
            return raw
        }
        readonly property bool _hasPreviewImage: !!(notifData && notifData.image && notifData.image !== "" && notifData.image !== notifData.appIcon && _imageSrc !== "")
        readonly property real _itemSwipeThreshold: width * 0.35
        readonly property bool _isHidden: !root._expanded && itemIndex >= root._visibleCount
        readonly property real _depart: _itemSwipeThreshold > 0 ? Math.min(1, Math.abs(_itemSwipeX) / _itemSwipeThreshold) : 0
        readonly property real _topEdgePresence: itemIndex > 0 ? root._itemPresence(itemIndex - 1) : 0
        readonly property real _bottomEdgePresence: itemIndex + 1 < root._visibleCount ? root._itemPresence(itemIndex + 1) : root._notificationCount > 2 ? 1 : 0
        readonly property real _topFree: Math.max(_depart, 1 - _topEdgePresence)
        readonly property real _bottomFree: Math.max(_depart, 1 - _bottomEdgePresence)
        property real _itemSwipeX: 0

        signal dismissClicked(var data)
        signal actionInvoked
        signal linkClicked

        function _startItemExit(left) {
            if (left === undefined)
                left = _itemSwipeX < 0
            itemExitAnim.leftExit = left
            itemExitAnim.start()
        }

        onNotifDataChanged: {
            _itemSwipeX = 0
            innerCard.opacity = 1.0
        }

        width: parent ? parent.width : 0
        implicitHeight: _isHidden ? 0 : innerCard.implicitHeight
        height: implicitHeight
        visible: height > 0
        clip: _isHidden || (root._animateHeight && height < innerCard.implicitHeight)
        opacity: _isHidden ? 0 : 1.0

        Behavior on height {
            enabled: root._animateHeight

            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: MatusMotion.durationFastEffects
            }
        }

        DragHandler {
            id: itemSwipeHandler

            target: null
            xAxis.enabled: true
            yAxis.enabled: false
            onActiveChanged: {
                if (!active) {
                    if (Math.abs(itemRoot._itemSwipeX) > itemRoot._itemSwipeThreshold)
                        itemRoot._startItemExit(itemRoot._itemSwipeX < 0)
                    else
                        itemSnapBackAnim.start()
                }
            }
            onTranslationChanged: itemRoot._itemSwipeX = translation.x
        }

        NumberAnimation {
            id: itemSnapBackAnim

            target: itemRoot
            property: "_itemSwipeX"
            to: 0
            duration: MatusMotion.durationFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastSpatial
        }

        ParallelAnimation {
            id: itemExitAnim

            property bool leftExit: true

            onStopped: itemRoot.dismissClicked(itemRoot.notifData)

            NumberAnimation {
                target: itemRoot
                property: "_itemSwipeX"
                to: itemExitAnim.leftExit ? -itemRoot.width * 1.5 : itemRoot.width * 1.5
                duration: MatusMotion.durationMedium1
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveStandardAccel
            }

            NumberAnimation {
                target: innerCard
                property: "opacity"
                to: 0
                duration: MatusMotion.durationMedium1
            }
        }

        NotificationConnectedCard {
            id: innerCard

            x: itemRoot._itemSwipeX
            width: itemRoot.width
            implicitHeight: itemColumn.implicitHeight + Theming.panelPaddingSm * 2
            height: implicitHeight
            customColor: Theming.withAlpha(innerHover.hovered ? Theming.surfaceContainerHighest : Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
            topFree: itemRoot._topFree
            bottomFree: itemRoot._bottomFree
            animatedCorners: !itemSwipeHandler.active
            scale: itemSwipeHandler.active ? 1.0 : (innerHover.hovered ? 1.010 : 1.0)
            transformOrigin: Item.Center
            z: innerHover.hovered ? 2 : 1

            transform: Translate {
                y: itemSwipeHandler.active ? 0 : (innerHover.hovered ? Math.round(-1 * Theming.paddingMultiplier) : 0)

                Behavior on y {
                    enabled: !itemSwipeHandler.active

                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }
            }

            Behavior on scale {
                enabled: !itemSwipeHandler.active

                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            HoverHandler {
                id: innerHover
            }

            ColumnLayout {
                id: itemColumn

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theming.panelPaddingSm
                spacing: Theming.spacingSm

                // Summary and dismiss row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theming.spacingSm
                    visible: itemRoot._hasSummary

                    MatusText {
                        Layout.fillWidth: true
                        text: itemRoot.notifData ? itemRoot.notifData.summary : ""
                        color: itemRoot.contentColor
                        size: Theming.fontSizeSmall
                        weight: MatusText.Weight.DemiBold
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    MatusText {
                        visible: !itemRoot.isSingle && itemRoot._notifTime > 0
                        text: {
                            itemRoot.timeTick
                            return MatusNotificationService.relativeTime(itemRoot._notifTime)
                        }
                        color: Theming.withAlpha(itemRoot.contentColor, Theming.opacityHint)
                        size: Theming.fontSizeSmaller
                    }

                    NotificationGroupButton {
                        visible: !itemRoot.isSingle
                        Layout.alignment: Qt.AlignVCenter
                        buttonHeight: Math.round(24 * Theming.paddingMultiplier)
                        iconName: "close"
                        contentColor: itemRoot.contentColor
                        onClicked: itemRoot._startItemExit(false)
                    }
                }

                // Body text and thumbnail
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theming.spacingSm
                    visible: itemRoot._hasBody || itemRoot._hasPreviewImage

                    MatusText {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignTop
                        text: itemRoot.notifData ? itemRoot.notifData.body : ""
                        visible: itemRoot._hasBody
                        color: Theming.withAlpha(itemRoot.contentColor, Theming.opacitySecondary)
                        size: Theming.fontSizeSmall
                        wrapMode: Text.WordWrap
                        maximumLineCount: root._expanded ? 10 : 3
                        elide: Text.ElideRight
                        textFormat: (itemRoot.notifData && MarkdownDetect.isMarkdown(itemRoot.notifData.body)) ? Text.MarkdownText : Text.RichText
                        onLinkActivated: function (link) {
                            if (link.startsWith("http://") || link.startsWith("https://"))
                                Qt.openUrlExternally(link)
                            itemRoot.linkClicked()
                        }
                    }

                    // Preview thumbnail
                    Rectangle {
                        visible: itemRoot._hasPreviewImage
                        Layout.alignment: Qt.AlignTop
                        implicitWidth: Theming.iconCircleSize
                        implicitHeight: Theming.iconCircleSize
                        radius: Math.round(width / 2)
                        color: Theming.surfaceContainerHigh

                        MatusMaskedImage {
                            anchors.fill: parent
                            source: itemRoot._imageSrc
                            sourceSize: Qt.size(Theming.iconCircleSize * 2, Theming.iconCircleSize * 2)
                            radius: parent.radius
                            cache: false
                        }
                    }
                }

                // Action buttons
                NotificationActions {
                    Layout.fillWidth: true
                    visible: itemRoot._hasActions
                    notifData: itemRoot.notifData
                    onInvoked: itemRoot.actionInvoked()
                }
            }
        }
    }
}

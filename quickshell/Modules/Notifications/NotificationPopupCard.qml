pragma ComponentBehavior: Bound

import "MarkdownDetect.js" as MarkdownDetect
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Notifications.Components

// Notification popup toast card.
Item {
    id: root

    required property var modelData
    required property int index
    property Item backdrop: null
    property int relativeTimeTick: 0
    readonly property var notifData: modelData || null
    readonly property bool hovered: hoverArea.containsMouse || chevronBtn.hovered
    readonly property bool dragActive: swipeHandler.active
    readonly property real presence: 1.0 - root._depart

    readonly property bool _isCritical: notifData ? notifData.isCritical : false
    readonly property int _cardWidth: 380
    readonly property real _swipeThreshold: _cardWidth * 0.35
    property bool _expanded: false
    property bool _expanding: false
    readonly property bool _hasBody: !!(root.notifData && root.notifData.body && root.notifData.body !== "")
    readonly property bool _hasActions: !!(root.notifData && root.notifData.actions && root.notifData.actions.length > 0)
    readonly property real _singleLineHeight: Math.ceil(singleLineMetrics.height)
    readonly property real _collapsedBodyHeight: Math.min(_singleLineHeight, bodyText.implicitHeight)
    readonly property bool _hasExpandableContent: (root._hasBody && bodyText.implicitHeight > (root._collapsedBodyHeight + 2)) || root._hasActions
    readonly property real _fanProgress: ListView.view ? ListView.view.fanProgress : 0.0
    readonly property int _peek: ListView.view ? ListView.view.peek : Math.round(6 * Theming.paddingMultiplier)
    readonly property int _fanGap: ListView.view ? ListView.view.fanGap : Theming.spacingXs
    readonly property bool _atLeft: ListView.view ? ListView.view.atLeft : false
    readonly property bool _growDown: ListView.view ? ListView.view.growDown : false
    readonly property int _restX: ListView.view ? ListView.view.contentX : root._leftSwipeBuffer
    readonly property real _depart: (root.dragActive || root._removing || root._snapping) && root._swipeThreshold > 0 ? Math.min(1, Math.abs(contentItem.x) / root._swipeThreshold) : 0
    readonly property real _leadingNeighborPresence: ListView.view ? ListView.view.presenceFor(root.index - 1) : 0
    readonly property real _trailingNeighborPresence: ListView.view ? ListView.view.presenceFor(root.index + 1) : 0
    readonly property real _topNeighborPresence: root._growDown ? root._leadingNeighborPresence : root._trailingNeighborPresence
    readonly property real _bottomNeighborPresence: root._growDown ? root._trailingNeighborPresence : root._leadingNeighborPresence
    readonly property real _groupAmount: ListView.view && ListView.view.count > 1 ? Math.min(1, root._fanProgress) : 0
    readonly property real _leadingFree: Math.max(root._depart, 1.0 - root._leadingNeighborPresence * root._groupAmount)
    readonly property real _trailingFree: Math.max(root._depart, 1.0 - root._trailingNeighborPresence * root._groupAmount)
    readonly property real _topFree: root._growDown ? root._leadingFree : root._trailingFree
    readonly property real _bottomFree: root._growDown ? root._trailingFree : root._leadingFree
    readonly property bool _animateTopCorners: !root.dragActive && !root._removing && !root._snapping && root._topNeighborPresence >= 0.999
    readonly property bool _animateBottomCorners: !root.dragActive && !root._removing && !root._snapping && root._bottomNeighborPresence >= 0.999
    property bool _removing: false
    property int _lastDepth: 0
    readonly property int _depth: (root._removing || root.dragActive) ? root._lastDepth : root.index
    readonly property bool _front: root._depth === 0
    readonly property bool _isInteractive: root._front || root._fanProgress > 0.3
    readonly property real _targetCardHeight: Math.max(70, layout.implicitHeight + Theming.panelPaddingSm * 2)
    readonly property real _collapsedSlotHeight: root._front ? root._targetCardHeight : root._peek
    readonly property real _fannedSlotHeight: root._targetCardHeight + (root._front ? 0 : root._fanGap)
    readonly property real _baseSlotHeight: root._collapsedSlotHeight + (root._fannedSlotHeight - root._collapsedSlotHeight) * root._fanProgress
    readonly property string _relativeTime: {
        void root.relativeTimeTick
        return MatusNotificationService.relativeTime(root.notifData ? root.notifData.createdAt : 0)
    }
    readonly property int _overshootBuffer: MatusConfig.animation.overshootEnabled ? MatusMotion.panelOvershootBuffer : 0
    readonly property int _shadowBuffer: MatusConfig.appearance.shadows.enabled ? Math.ceil(Theming.shellShadowBlurMax) : 0
    readonly property int _leftSwipeBuffer: Math.max(_overshootBuffer * 4, _cardWidth, _shadowBuffer)
    readonly property int _rightSwipeBuffer: Math.max(_overshootBuffer, _shadowBuffer)
    readonly property bool _exiting: ListView.view ? ListView.view.isExiting(root.notifData) : false
    property real _dragX: 0
    property bool _snapping: false

    signal dismissRequested

    function _startExit() {
        if (root._removing)
            return
        root._removing = true
        if (root.notifData)
            root.notifData.pauseTimer()
        exitAnim.start()
    }

    z: 100 - root._depth
    clip: false
    implicitWidth: _cardWidth + _leftSwipeBuffer + _rightSwipeBuffer
    implicitHeight: root._baseSlotHeight

    on_DepthChanged: {
        if (!root._removing)
            root._lastDepth = root._depth
    }

    on_ExitingChanged: {
        if (root._exiting)
            root._startExit()
    }

    on_ExpandedChanged: {
        root._expanding = root._expanded
        if (root._expanded && root.notifData) {
            root.notifData.pauseTimer()
        } else if (!root._expanded && !root.dragActive && (!ListView.view || !ListView.view.interacted) && root.notifData) {
            root.notifData.resumeTimer()
        }
    }

    Component.onCompleted: {
        root._lastDepth = root._depth
        entryAnim.start()
    }

    TextMetrics {
        id: singleLineMetrics

        font.family: Theming.fontFamily
        font.pixelSize: Theming.fontSizeSmall
        font.variableAxes: Theming.fontAxes(Theming.fontSizeSmall, Theming.fontAxisWeight("regular"), Theming.fontRoundForSize(Theming.fontSizeSmall))
        text: "Ag"
    }

    NumberAnimation {
        id: entryAnim

        target: contentItem
        property: "x"
        from: (root._atLeft ? -1 : 1) * (root._cardWidth + root._leftSwipeBuffer + root._rightSwipeBuffer)
        to: 0
        duration: MatusMotion.durationMedium4
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveEmphasizedDecel
    }

    ParallelAnimation {
        id: snapBackAnim

        onStopped: {
            root._dragX = 0
            root._snapping = false
        }

        NumberAnimation {
            target: contentItem
            property: "x"
            to: 0
            duration: MatusMotion.durationMedium4
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveEmphasizedDecel
        }

        MatusAnim {
            target: contentItem
            property: "opacity"
            to: 1
            type: MatusAnim.DefaultEffects
        }
    }

    ParallelAnimation {
        id: exitAnim

        NumberAnimation {
            target: contentItem
            property: "x"
            to: (root._atLeft ? -1 : 1) * (root._cardWidth * 2 + root._leftSwipeBuffer + root._rightSwipeBuffer)
            duration: MatusMotion.durationMedium3
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveEmphasizedAccel
        }

        NumberAnimation {
            target: contentCard
            property: "opacity"
            to: 0
            duration: MatusMotion.durationMedium3
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveEmphasizedAccel
        }
    }

    // Horizontal swipe-to-dismiss
    DragHandler {
        id: swipeHandler

        enabled: root._isInteractive && !root._removing
        target: null
        xAxis.enabled: true
        yAxis.enabled: false

        onActiveChanged: {
            if (!active && !root._removing) {
                if (Math.abs(root._dragX) > root._swipeThreshold) {
                    root.dismissRequested()
                } else {
                    root._snapping = true
                    snapBackAnim.start()
                }
            }
        }
        onTranslationChanged: {
            if (!root._removing && !root._snapping) {
                root._dragX = translation.x
                contentItem.x = translation.x
            }
        }
    }

    Binding {
        target: contentItem
        property: "opacity"
        value: 1 - Math.min(1, Math.abs(root._dragX) / root._cardWidth)
        when: !root._snapping && !root._removing
    }

    // Sliding content wrapper offset by swipe buffers
    Item {
        id: contentItem

        y: root._growDown ? root.height - height : 0
        width: root._cardWidth + root._leftSwipeBuffer + root._rightSwipeBuffer
        height: contentCard.height

        Item {
            id: contentCard

            x: root._restX
            width: root._cardWidth
            height: root._targetCardHeight
            opacity: 1.0 - root._depth * 0.15 * (1.0 - root._fanProgress)

            // Shadowed glass card background (decoupled from content; MultiEffect matches per-corner radii and translucent glass)
            Item {
                id: cardBgGroup

                readonly property real _pad: root._shadowBuffer

                x: -cardBgGroup._pad
                y: -cardBgGroup._pad
                width: parent.width + cardBgGroup._pad * 2
                height: parent.height + cardBgGroup._pad * 2
                opacity: Theming.liquidGlassActive ? 1.0 : Theming.shellSurfaceOpacity
                layer.enabled: visible && (MatusConfig.appearance.shadows.enabled || (!Theming.liquidGlassActive && Theming.shellSurfaceOpacity < 0.999))
                layer.smooth: true

                layer.effect: MultiEffect {
                    shadowEnabled: MatusConfig.appearance.shadows.enabled
                    blurMax: Theming.shellShadowBlurMax
                    shadowColor: Theming.shellShadowColor
                    shadowOpacity: Theming.shellShadowOpacity
                }

                MatusLiquidGlassContainer {
                    id: cardBg

                    x: cardBgGroup._pad
                    y: cardBgGroup._pad
                    width: cardBgGroup.width - cardBgGroup._pad * 2
                    height: cardBgGroup.height - cardBgGroup._pad * 2
                    preset: ""
                    rimEnabled: true
                    backdrop: root.backdrop
                    tint: Theming.surface
                    materialColor: Theming.surface
                    materialBorderWidth: Theming.shellBorderEnabled ? Theming.shellBorderWidth : 0
                    materialBorderColor: Theming.shellBorderLayerColor
                    autoTrackScenePos: false
                    screenX: (root.ListView.view ? root.ListView.view.windowScreenX : 0) + root.x + contentItem.x + contentCard.x
                    screenY: (root.ListView.view ? (root.ListView.view.windowScreenY + root.ListView.view.listY - root.ListView.view.contentY) : 0) + root.y + contentItem.y + contentCard.y

                    topLeftRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * root._topFree
                    topRightRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * root._topFree
                    bottomLeftRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * root._bottomFree
                    bottomRightRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * root._bottomFree

                    Behavior on topLeftRadius {
                        enabled: root._animateTopCorners

                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on topRightRadius {
                        enabled: root._animateTopCorners

                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on bottomLeftRadius {
                        enabled: root._animateBottomCorners

                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on bottomRightRadius {
                        enabled: root._animateBottomCorners

                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }
                }
            }

            MouseArea {
                id: hoverArea

                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.RightButton | Qt.MiddleButton
                z: 0

                onClicked: function (mouse) {
                    if (mouse.button === Qt.RightButton) {
                        if (root._hasExpandableContent)
                            root._expanded = !root._expanded
                    } else if (mouse.button === Qt.MiddleButton) {
                        root.dismissRequested()
                    }
                }
            }

            Column {
                id: layout

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theming.panelPaddingSm
                spacing: Theming.spacingSm
                opacity: root._front ? 1.0 : root._fanProgress

                // Header row
                RowLayout {
                    id: headerRow

                    width: parent.width
                    spacing: Theming.spacingSm

                    NotificationIcon {
                        Layout.alignment: Qt.AlignTop
                        notifData: root.notifData
                        isCritical: root._isCritical
                        squircle: true
                    }

                    // App metadata and summary
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theming.spacingXs

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theming.spacingSm

                            MatusText {
                                text: root.notifData ? root.notifData.displayAppName : ""
                                color: Theming.primary
                                size: Theming.fontSizeSmall
                                weight: MatusText.Weight.DemiBold
                                elide: Text.ElideRight
                            }

                            MatusText {
                                text: "\u00B7"
                                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                                size: Theming.fontSizeSmall
                                weight: MatusText.Weight.Bold
                            }

                            MatusText {
                                text: root._relativeTime
                                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                                size: Theming.fontSizeSmall
                            }
                        }

                        MatusText {
                            Layout.fillWidth: true
                            text: root.notifData ? root.notifData.summary : ""
                            color: Theming.surfaceOn
                            size: Theming.fontSizeSmall
                            weight: MatusText.Weight.DemiBold
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }

                    // Expand chevron
                    MatusIconButton {
                        id: chevronBtn

                        Layout.alignment: Qt.AlignTop
                        visible: root._hasExpandableContent && root._isInteractive
                        iconName: "expand_more"
                        iconColor: Theming.surfaceOn
                        bgColor: Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)
                        rotation: root._expanded ? 180 : 0
                        restShape: MaterialShape.Shape.Circle
                        morphShape: MaterialShape.Shape.Circle
                        onClicked: root._expanded = !root._expanded

                        Behavior on rotation {
                            NumberAnimation {
                                duration: root._expanded ? MatusMotion.durationMedium4 : MatusMotion.durationShort3
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: root._expanded ? MatusMotion.curveEmphasizedDecel : MatusMotion.curveEmphasizedAccel
                            }
                        }
                    }
                }

                // Expandable body and actions
                Item {
                    id: bodyContainer

                    x: Theming.iconCircleSize + Theming.spacing
                    width: parent.width - (Theming.iconCircleSize + Theming.spacing)
                    height: root._expanded ? expandedContent.implicitHeight : (root._hasBody ? root._collapsedBodyHeight : 0)
                    visible: root._hasBody || root._hasActions
                    clip: true

                    Behavior on height {
                        NumberAnimation {
                            duration: root._expanded ? MatusMotion.durationMedium4 : MatusMotion.durationShort3
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: root._expanded ? MatusMotion.curveEmphasizedDecel : MatusMotion.curveEmphasizedAccel
                        }
                    }

                    Column {
                        id: expandedContent

                        width: parent.width
                        spacing: Theming.spacingSm

                        MatusText {
                            id: bodyText

                            width: parent.width
                            visible: root._hasBody
                            text: root.notifData ? root.notifData.body : ""
                            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                            size: Theming.fontSizeSmall
                            wrapMode: Text.WordWrap
                            maximumLineCount: 10
                            elide: Text.ElideRight
                            textFormat: (root.notifData && MarkdownDetect.isMarkdown(root.notifData.body)) ? Text.MarkdownText : Text.RichText
                            onLinkActivated: function (link) {
                                if (link.startsWith("http://") || link.startsWith("https://"))
                                    Qt.openUrlExternally(link)
                            }
                        }

                        NotificationActions {
                            id: notifActions

                            width: parent.width
                            visible: root._hasActions && root._isInteractive && root._expanded
                            notifData: root.notifData
                            enabled: root._isInteractive && root._expanded
                            onInvoked: root.dismissRequested()
                        }
                    }
                }
            }
        }
    }
}

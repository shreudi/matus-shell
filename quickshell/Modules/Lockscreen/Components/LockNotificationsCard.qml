pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Notifications.Components as NotifComponents

Item {
    id: root

    property Item backdrop: null
    property Item materialFrost: null
    readonly property bool overflowVisible: overflowPill.visible && overflowPill.width > 0 && overflowPill.height > 0
    readonly property rect overflowRect: Qt.rect(mainLayout.x + overflowPill.x, mainLayout.y + overflowPill.y, overflowPill.width, overflowPill.height)

    // Keep persisted history visible on the lock screen even under DND
    readonly property var _activeItems: MatusNotificationService.dndEnabled || MatusNotificationService.notifications.length === 0 ? MatusNotificationService.historyList : MatusNotificationService.notifications
    readonly property int _totalCount: root._activeItems.length
    readonly property int _maxStacked: 3
    readonly property int _maxFanned: 8
    readonly property var _displayItems: root._activeItems.slice(0, root._maxFanned)
    readonly property bool _hasNotifications: root._totalCount > 0

    readonly property int _cardWidth: Math.round(380 * Theming.paddingMultiplier)
    readonly property real _peek: Math.round(14 * Theming.paddingMultiplier)
    readonly property real _fanGap: Math.round(4 * Theming.spacingMultiplier)
    readonly property real _minCardHeight: Math.round(74 * Theming.paddingMultiplier)
    property var _cardHeights: []

    readonly property int _visibleStackedCount: Math.min(root._displayItems.length, root._maxStacked)
    readonly property real _topCardHeight: root._displayItems.length > 0 ? root._cardHeightAt(0) : root._minCardHeight
    readonly property real _collapsedDeckHeight: root._visibleStackedCount > 0 ? (root._topCardHeight + (root._visibleStackedCount - 1) * root._peek) : 0
    readonly property real _fannedDeckHeight: root._computeFannedDeckHeight()
    readonly property real _currentDeckHeight: root._collapsedDeckHeight + (root._fannedDeckHeight - root._collapsedDeckHeight) * root._fanProgress

    readonly property bool _hovered: hoverArea.containsMouse
    readonly property bool _expanded: root._hovered || fanHoldTimer.running
    property real _fanProgress: root._expanded ? 1.0 : 0.0

    readonly property int _remainingCount: root._fanProgress > 0.5 ? (root._totalCount - root._displayItems.length) : (root._totalCount - root._visibleStackedCount)

    function _noteCardHeight(index: int, h: real): void {
        if (index < 0 || index >= root._cardHeights.length || root._cardHeights[index] === h)
            return
        const next = root._cardHeights.slice()
        next[index] = h
        root._cardHeights = next
    }

    function _cardHeightAt(index: int): real {
        return root._cardHeights[index] || root._minCardHeight
    }

    function _fannedY(targetIndex: int): real {
        let y = 0
        for (let i = 0; i < targetIndex && i < root._displayItems.length; i++)
            y += root._cardHeightAt(i) + root._fanGap
        return y
    }

    function _computeFannedDeckHeight(): real {
        let h = 0
        for (let i = 0; i < root._displayItems.length; i++) {
            h += root._cardHeightAt(i)
            if (i > 0)
                h += root._fanGap
        }
        return h
    }

    function _cardY(index: int): real {
        const collapsedY = Math.min(index, root._maxStacked - 1) * root._peek
        const targetFannedY = root._fannedY(index)
        return collapsedY + (targetFannedY - collapsedY) * root._fanProgress
    }

    function _resetCardHeights(): void {
        const next = []
        for (let i = 0; i < root._displayItems.length; i++)
            next.push(root._minCardHeight)
        root._cardHeights = next
    }

    implicitWidth: root._cardWidth
    implicitHeight: mainLayout.implicitHeight
    width: implicitWidth
    height: implicitHeight
    visible: root._hasNotifications

    on_DisplayItemsChanged: root._resetCardHeights()

    Behavior on _fanProgress {
        MatusAnim {
            type: MatusAnim.Emphasized
        }
    }

    // Hold timer prevents jitter on edge exits
    Timer {
        id: fanHoldTimer

        interval: 350
    }

    MouseArea {
        id: hoverArea

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onContainsMouseChanged: {
            if (containsMouse)
                fanHoldTimer.stop()
            else
                fanHoldTimer.restart()
        }
    }

    ColumnLayout {
        id: mainLayout

        anchors.fill: parent
        spacing: Math.round(10 * Theming.spacingMultiplier)

        // Stacked / fanned card deck
        Item {
            id: deckContainer

            Layout.fillWidth: true
            implicitHeight: root._currentDeckHeight
            height: implicitHeight
            clip: false

            Repeater {
                model: root._displayItems

                delegate: Item {
                    id: cardItem

                    required property var modelData
                    required property int index

                    readonly property bool _isCritical: !!(modelData && (modelData.isCritical || modelData.urgency === 2))
                    readonly property color _contentColor: cardItem._isCritical ? Theming.errorContainerOn : Theming.surfaceOn
                    readonly property real _cardMargin: Math.round(12 * Theming.paddingMultiplier)
                    readonly property real _targetHeight: Math.max(root._minCardHeight, cardContent.implicitHeight + 2 * cardItem._cardMargin)
                    readonly property real _currentHeight: root._topCardHeight + (cardItem._targetHeight - root._topCardHeight) * root._fanProgress
                    readonly property bool _isBeyondStack: cardItem.index >= root._maxStacked

                    readonly property real _groupAmount: root._displayItems.length > 1 ? Math.min(1, root._fanProgress) : 0
                    readonly property real _topFree: cardItem.index === 0 ? 1.0 : (1.0 - cardItem._groupAmount)
                    readonly property real _bottomFree: cardItem.index === root._displayItems.length - 1 ? 1.0 : (1.0 - cardItem._groupAmount)

                    width: deckContainer.width
                    height: cardItem._currentHeight
                    y: root._cardY(cardItem.index)
                    z: 100 - cardItem.index
                    scale: cardItem._isBeyondStack ? (1.0 - (2 * 0.035) * (1.0 - root._fanProgress)) : (1.0 - (cardItem.index * 0.035) * (1.0 - root._fanProgress))
                    opacity: cardItem._isBeyondStack ? root._fanProgress : 1.0
                    transformOrigin: Item.Top

                    Component.onCompleted: root._noteCardHeight(cardItem.index, cardItem._targetHeight)
                    on_TargetHeightChanged: root._noteCardHeight(cardItem.index, cardItem._targetHeight)

                    // Frosted wallpaper slice behind the card in translucent Material mode
                    ClippingRectangle {
                        id: cardFrost

                        anchors.fill: parent
                        z: -2
                        color: "transparent"
                        visible: root.materialFrost !== null && !Theming.liquidGlassActive && cardBgGroup._alpha < 0.999
                        topLeftRadius: cardBg.topLeftRadius
                        topRightRadius: cardBg.topRightRadius
                        bottomLeftRadius: cardBg.bottomLeftRadius
                        bottomRightRadius: cardBg.bottomRightRadius

                        ShaderEffectSource {
                            anchors.fill: parent
                            sourceItem: root.materialFrost
                            sourceRect: Qt.rect(root.x + mainLayout.x + deckContainer.x + cardItem.x, root.y + mainLayout.y + deckContainer.y + cardItem.y, cardFrost.width, cardFrost.height)
                            live: cardFrost.visible
                            smooth: true
                            recursive: false
                        }
                    }

                    // Shadowed glass card background (decoupled from text; group-opacity keeps Material shadow from bleeding through)
                    Item {
                        id: cardBgGroup

                        readonly property real _alpha: cardItem._isCritical ? 0.90 : Theming.shellSurfaceOpacity
                        readonly property real _pad: (!Theming.liquidGlassActive && MatusConfig.appearance.shadows.enabled) ? Math.ceil(Theming.shellShadowBlurMax) : 0

                        x: -cardBgGroup._pad
                        y: -cardBgGroup._pad
                        width: parent.width + cardBgGroup._pad * 2
                        height: parent.height + cardBgGroup._pad * 2
                        opacity: Theming.liquidGlassActive ? 1.0 : cardBgGroup._alpha
                        layer.enabled: visible && !Theming.liquidGlassActive && cardBgGroup._alpha < 0.999

                        MatusLiquidGlassContainer {
                            id: cardBg

                            x: cardBgGroup._pad
                            y: cardBgGroup._pad
                            width: cardBgGroup.width - cardBgGroup._pad * 2
                            height: cardBgGroup.height - cardBgGroup._pad * 2
                            backdrop: root.backdrop
                            tint: cardItem._isCritical ? Theming.errorContainer : Theming.surface
                            materialColor: cardItem._isCritical ? Theming.errorContainer : Theming.surface
                            materialBorderWidth: Theming.shellBorderEnabled ? Theming.shellBorderWidth : 0
                            materialBorderColor: cardItem._isCritical ? Theming.withAlpha(Theming.error, 0.5) : Theming.shellBorderLayerColor

                            topLeftRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * cardItem._topFree
                            topRightRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * cardItem._topFree
                            bottomLeftRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * cardItem._bottomFree
                            bottomRightRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * cardItem._bottomFree
                        }

                        MatusShellShadow {
                            anchors.fill: cardBg
                            radius: cardBg.radius
                            color: Theming.withAlpha(Theming.shellShadowColor, Theming.shellShadowOpacity * 0.35)
                        }
                    }

                    RowLayout {
                        id: cardContent

                        anchors.fill: parent
                        anchors.margins: cardItem._cardMargin
                        spacing: Math.round(10 * Theming.spacingMultiplier)
                        opacity: cardItem.index === 0 ? 1.0 : root._fanProgress
                        clip: true

                        NotifComponents.NotificationIcon {
                            Layout.preferredWidth: Math.round(36 * Theming.paddingMultiplier)
                            Layout.preferredHeight: Math.round(36 * Theming.paddingMultiplier)
                            Layout.alignment: Qt.AlignTop
                            notifData: cardItem.modelData
                            squircle: true
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            spacing: Math.round(2 * Theming.spacingMultiplier)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theming.spacingSm

                                MatusText {
                                    Layout.fillWidth: true
                                    text: (cardItem.modelData.displayAppName || cardItem.modelData.appName || "Notification").toUpperCase()
                                    color: cardItem._isCritical ? Theming.error : Theming.withAlpha(cardItem._contentColor, Theming.opacitySecondary)
                                    size: Theming.fontSizeSmallest
                                    weight: MatusText.Weight.DemiBold
                                    elide: Text.ElideRight
                                }

                                MatusText {
                                    Layout.alignment: Qt.AlignRight
                                    text: MatusNotificationService.relativeTime(cardItem.modelData.createdAt || cardItem.modelData.timestamp)
                                    color: Theming.withAlpha(cardItem._contentColor, Theming.opacityHint)
                                    size: Theming.fontSizeSmallest
                                }
                            }

                            MatusText {
                                Layout.fillWidth: true
                                visible: (cardItem.modelData.summary || "") !== ""
                                text: cardItem.modelData.summary || ""
                                color: cardItem._contentColor
                                size: Theming.fontSizeSmall
                                weight: MatusText.Weight.DemiBold
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            MatusText {
                                Layout.fillWidth: true
                                visible: (cardItem.modelData.body || "") !== ""
                                text: cardItem.modelData.body || ""
                                color: Theming.withAlpha(cardItem._contentColor, Theming.opacitySecondary)
                                size: Theming.fontSizeSmallie
                                wrapMode: Text.WordWrap
                                elide: Text.ElideRight
                                maximumLineCount: 3
                                lineHeight: 1.15
                            }
                        }
                    }
                }
            }
        }

        // Overflow count pill
        Item {
            id: overflowPill

            Layout.alignment: Qt.AlignHCenter
            visible: root._remainingCount > 0
            implicitWidth: pillLayout.implicitWidth + Math.round(24 * Theming.paddingMultiplier)
            implicitHeight: Math.round(28 * Theming.paddingMultiplier)

            RowLayout {
                id: pillLayout

                anchors.centerIn: parent
                spacing: Theming.spacingXs

                MatusIcon {
                    Layout.alignment: Qt.AlignVCenter
                    text: "notifications"
                    font.pixelSize: Theming.fontSizeSmallest
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                }

                MatusText {
                    Layout.alignment: Qt.AlignVCenter
                    text: "+" + root._remainingCount + " more notifications"
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    size: Theming.fontSizeSmallie
                    weight: MatusText.Weight.Medium
                }
            }
        }
    }
}

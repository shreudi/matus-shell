pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations

// Dock hover preview content
Item {
    id: root

    property var app: null
    property real maxWidth: 0
    property bool dockAtTop: false
    property string dockPosition: dockAtTop ? "top" : "bottom"
    readonly property bool isVertical: root.dockPosition === "left" || root.dockPosition === "right"
    readonly property bool dockAtStart: root.dockPosition === "top" || root.dockPosition === "left"
    readonly property bool shown: app !== null && app.toplevelCount > 0
    readonly property bool hovered: previewHover.hovered

    readonly property real cardPadding: 8 * Theming.paddingMultiplier
    readonly property real thumbWidth: 244 * Theming.paddingMultiplier
    readonly property real thumbHeight: 138 * Theming.paddingMultiplier

    readonly property bool bgVisible: root.shown || root._spatialProgress > 0
    readonly property real bgWidth: root.isVertical ? (root.shown ? (root._floatHeroWidth + (root.width - root._floatHeroWidth) * root._spatialProgress) : (root.width * root._spatialProgress)) : (root.shown ? root.width : root.width * root._floatCloseScale)
    readonly property real bgHeight: root.isVertical ? (root.shown ? root.height : root.height * root._floatCloseScale) : (root.shown ? (root._floatHeroHeight + (root.height - root._floatHeroHeight) * root._spatialProgress) : (root.height * root._spatialProgress))
    readonly property real bgX: root.isVertical ? (root.dockAtStart ? root.x : (root.x + Math.max(0, root.width - root.bgWidth))) : (root.x + (!root.shown ? (root.width - root.bgWidth) / 2 : 0))
    readonly property real bgY: root.isVertical ? (root.y + (!root.shown ? (root.height - root.bgHeight) / 2 : 0)) : (root.dockAtTop ? root.y : (root.y + Math.max(0, root.height - root.bgHeight)))
    readonly property real floatOffsetX: root.isVertical ? (root.dockAtStart ? -root._floatSlideDist : root._floatSlideDist) : 0
    readonly property real floatOffsetY: root.isVertical ? 0 : (root.dockAtTop ? -root._floatSlideDist : root._floatSlideDist)

    property var _displayApp: null
    property real _spatialProgress: 0
    property int _animDuration: MatusMotion.durationMedium4
    property var _animCurve: MatusMotion.curveEmphasizedDecel
    readonly property real _floatHeroWidth: Math.min(root.width, Math.round(root.width * 0.45))
    readonly property real _floatHeroHeight: Math.min(root.height, Math.round(root.height * 0.45))
    readonly property real _floatSlideDist: 35 * Theming.paddingMultiplier * (1 - root._spatialProgress)
    readonly property real _floatOpenRamp: Math.max(0, Math.min(1, (root._spatialProgress - 0.35) / 0.65))
    readonly property real _floatOpenScale: 0.94 + 0.06 * root._floatOpenRamp
    readonly property real _floatOpenInwardSettle: 16 * Theming.paddingMultiplier * (1 - root._floatOpenRamp)
    readonly property real _floatCloseScale: root.isVertical ? Math.max(0, Math.min(1, root.bgWidth / Math.max(1, root.width))) : Math.max(0, Math.min(1, root.bgHeight / Math.max(1, root.height)))

    onAppChanged: {
        cardsView.resetScroll()
        if (app !== null)
            _displayApp = app
    }

    onShownChanged: {
        if (shown) {
            _animDuration = MatusMotion.durationMedium4
            _animCurve = MatusMotion.curveEmphasizedDecel
            _spatialProgress = 1
        } else {
            _animDuration = MatusMotion.durationMedium3
            _animCurve = MatusMotion.curveEmphasizedAccel
            _spatialProgress = 0
        }
    }

    implicitWidth: Math.min(cardsView.implicitWidth + 2 * cardPadding, maxWidth)
    implicitHeight: cardsView.implicitHeight + 2 * cardPadding
    visible: root.bgVisible

    Behavior on _spatialProgress {
        NumberAnimation {
            duration: root._animDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._animCurve
        }
    }

    // Morph only while open; snap when closed.
    Behavior on implicitWidth {
        enabled: root.shown || root._spatialProgress > 0

        NumberAnimation {
            duration: MatusMotion.durationFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandard
        }
    }

    Behavior on implicitHeight {
        enabled: root.shown || root._spatialProgress > 0

        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    HoverHandler {
        id: previewHover
    }

    // Floating popout motion wrapper
    Item {
        id: animatedWrapper

        x: root.isVertical ? (root.dockAtStart ? 0 : Math.max(0, root.width - root.bgWidth)) : 0
        y: root.isVertical ? 0 : (root.dockAtTop ? 0 : Math.max(0, root.height - root.bgHeight))
        width: root.isVertical ? Math.max(0, root.bgWidth) : root.width
        height: root.isVertical ? root.height : Math.max(0, root.bgHeight)

        transform: Translate {
            x: root.floatOffsetX
            y: root.floatOffsetY
        }

        Item {
            id: contentClip

            width: root.isVertical ? Math.max(0, root.bgWidth) : root.width
            height: root.isVertical ? root.height : Math.max(0, root.bgHeight)
            clip: !root.shown && root._spatialProgress < 1

            Item {
                id: contentSlot

                x: root.isVertical ? (root.dockAtStart ? 0 : (contentClip.width - width)) : 0
                y: root.isVertical ? 0 : (root.dockAtTop ? 0 : (contentClip.height - height))
                width: root.width
                height: root.height
                opacity: root.shown ? root._floatOpenRamp : root._floatCloseScale * root._spatialProgress
                visible: opacity > 0

                transform: [
                    Scale {
                        origin.x: root.isVertical ? (root.dockAtStart ? 0 : contentSlot.width) : contentSlot.width / 2
                        origin.y: root.isVertical ? contentSlot.height / 2 : (root.dockAtTop ? 0 : contentSlot.height)
                        xScale: root.shown ? root._floatOpenScale : root._floatCloseScale
                        yScale: root.shown ? root._floatOpenScale : root._floatCloseScale
                    },
                    Translate {
                        x: root.isVertical && root.shown ? (root.dockAtStart ? -root._floatOpenInwardSettle : root._floatOpenInwardSettle) : 0
                        y: !root.isVertical && root.shown ? (root.dockAtTop ? -root._floatOpenInwardSettle : root._floatOpenInwardSettle) : 0
                    }
                ]

                // Clips scrolling cards to card radius
                ClippingRectangle {
                    id: clipContainer

                    anchors.fill: parent
                    color: "transparent"
                    radius: MatusConfig.dock.floatRadius

                    DockPreviewCards {
                        id: cardsView

                        anchors.fill: parent
                        // Avoid stealing hover from the dock while sliding across the gap.
                        enabled: root.shown && Math.abs(root.floatOffsetX) <= Theming.spacing && Math.abs(root.floatOffsetY) <= Theming.spacing
                        app: root._displayApp
                        active: root.visible
                        cardPadding: root.cardPadding
                        thumbWidth: root.thumbWidth
                        thumbHeight: root.thumbHeight
                    }
                }
            }
        }
    }
}

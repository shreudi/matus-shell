pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// M3 slider; vertical orientation rotates the horizontal control -90°.
T.Slider {
    id: root

    enum Variant {
        XXS,
        XS,
        S,
        M
    }

    enum IconMode {
        None,
        Inset
    }

    property int variant: MatusSlider.Variant.S
    // Rotated -90° for vertical so Qt maps input through unchanged.
    property bool isVertical: false
    property bool active: true
    property bool revealActive: true
    property string icon: ""
    property int iconMode: MatusSlider.IconMode.None
    property bool iconClickable: false
    property var tone: null
    property bool showValueIndicator: true
    property string unit: ""
    property bool flipIndicator: false
    property bool soundEnabled: true
    readonly property bool isIndicatorVisible: valueIndicator.visible
    property color inactiveColor: Theming.withAlpha(root.effTone ? root.effTone.bg : Theming.secondaryContainer, MatusConfig.appearance.layerTransparency)
    property real animPosition: revealActive ? root.visualPosition : 0.0
    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null

    readonly property real _trackHeight: {
        if (root.isVertical)
            return Math.max(Math.round(44 * Theming.paddingMultiplier), Math.round(root.availableHeight - 16 * Theming.paddingMultiplier))
        switch (variant) {
        case MatusSlider.Variant.XXS:
            return Math.round(10 * Theming.paddingMultiplier)
        case MatusSlider.Variant.XS:
            return Math.round(16 * Theming.paddingMultiplier)
        case MatusSlider.Variant.S:
            return Math.round(24 * Theming.paddingMultiplier)
        case MatusSlider.Variant.M:
            return Math.round(36 * Theming.paddingMultiplier)
        default:
            return Math.round(24 * Theming.paddingMultiplier)
        }
    }

    readonly property real _shape: {
        if (root.isVertical)
            return root._trackHeight / 2
        switch (variant) {
        case MatusSlider.Variant.XXS:
        case MatusSlider.Variant.XS:
        case MatusSlider.Variant.S:
            return Theming.radiusSm
        case MatusSlider.Variant.M:
            return Theming.radius
        default:
            return Theming.radiusSm
        }
    }

    readonly property real _handleSize: {
        if (root.isVertical)
            return Math.min(root.availableHeight, Math.round(root._trackHeight + 8 * Theming.paddingMultiplier))
        switch (variant) {
        case MatusSlider.Variant.XXS:
            return Math.round(18 * Theming.paddingMultiplier)
        case MatusSlider.Variant.XS:
            return Math.round(28 * Theming.paddingMultiplier)
        case MatusSlider.Variant.S:
            return Math.round(36 * Theming.paddingMultiplier)
        case MatusSlider.Variant.M:
            return Math.round(44 * Theming.paddingMultiplier)
        default:
            return Math.round(36 * Theming.paddingMultiplier)
        }
    }

    readonly property int _iconSize: {
        switch (variant) {
        case MatusSlider.Variant.M:
            return Theming.iconSizeLg
        default:
            return Theming.iconSizeSm
        }
    }

    readonly property int _iconPadding: {
        switch (variant) {
        case MatusSlider.Variant.XXS:
            return Math.round(2 * Theming.spacingMultiplier)
        case MatusSlider.Variant.M:
            return Math.round(6 * Theming.spacingMultiplier)
        default:
            return Math.round(4 * Theming.spacingMultiplier)
        }
    }

    readonly property real _remainingOpacity: Math.min(_emptyLength, 12) / 12
    readonly property real _thickness: {
        if (root.isVertical)
            return pressed ? Math.round(3 * Theming.paddingMultiplier) : Math.round(5 * Theming.paddingMultiplier)
        return pressed ? 2 : Math.max(Theming.radiusTrack, 3)
    }
    readonly property real _handleGap: {
        if (root.isVertical)
            return pressed ? Math.round(8 * Theming.paddingMultiplier) : Math.round(7 * Theming.paddingMultiplier)
        if (variant === MatusSlider.Variant.XXS)
            return pressed ? Math.round(4 * Theming.paddingMultiplier) : Math.round(3 * Theming.paddingMultiplier)
        return pressed ? Math.round(7 * Theming.paddingMultiplier) : Math.round(6 * Theming.paddingMultiplier)
    }
    readonly property real _mainAvailable: availableWidth - (_handleGap * 2)
    readonly property real _filledLength: Math.max(0, _handleGap + (animPosition * _mainAvailable) - (_thickness / 2 + _handleGap))
    readonly property real _emptyLength: Math.max(0, _handleGap + ((1 - animPosition) * _mainAvailable) - (_thickness / 2 + _handleGap))
    readonly property real _handlePos: _handleGap + (animPosition * _mainAvailable)
    readonly property real _indicatorGap: Math.round(6 * Theming.spacingMultiplier)
    readonly property real _indicatorHeight: Math.round(38 * Theming.paddingMultiplier)
    readonly property real _requiredIndicatorClearance: root._indicatorHeight + root._indicatorGap
    property real _containerTopY: 0
    property bool _insufficientTopClearance: false
    property bool _wasPressed: false
    readonly property bool _effectiveFlipBelow: !root.isVertical && (root.flipIndicator || root._insufficientTopClearance)
    readonly property real _handleTrackCenter: root.handle ? root.handle.x + (root.handle.width / 2) : 0
    readonly property real _indicatorWidth: Math.max(root._indicatorHeight, indicatorText.implicitWidth + Math.round(28 * Theming.spacingMultiplier))
    readonly property real _indicatorNormalAboveY: (root.handle ? root.handle.y : 0) - root._indicatorHeight - root._indicatorGap
    readonly property real _indicatorFlippedBelowY: root.height + root._indicatorGap
    readonly property bool _indicatorIsFlipped: root._effectiveFlipBelow
    readonly property color _activeColor: root.active ? (root.effTone ? root.effTone.acc : Theming.primary) : Theming.outlineVariant
    readonly property color _inactiveColor: root.inactiveColor
    readonly property color _disabledColor: Theming.outlineVariant

    signal iconClicked

    function _updateIndicatorPlacement() {
        var item = root.parent
        var clipAncestor = null
        while (item) {
            if (item.flickableDirection === Flickable.VerticalFlick || (item.clip && item.height !== undefined && item.contentY !== undefined)) {
                clipAncestor = item
                break
            } else if (item.clip && !clipAncestor) {
                clipAncestor = item
            }
            item = item.parent
        }

        var topY = root.mapToItem(clipAncestor, 0, 0).y

        root._containerTopY = topY
        root._insufficientTopClearance = topY < root._requiredIndicatorClearance
    }

    leftPadding: 0
    rightPadding: 0
    topPadding: 0
    bottomPadding: 0

    rotation: root.isVertical ? -90 : 0

    implicitHeight: _handleSize
    implicitWidth: 200
    z: root.showValueIndicator && root.pressed ? 2 : 0

    // Placement only matters while pressed; recompute on structural changes.
    onIsVerticalChanged: root._updateIndicatorPlacement()
    onParentChanged: root._updateIndicatorPlacement()
    onPressedChanged: {
        if (root.pressed) {
            root._wasPressed = true
            root._updateIndicatorPlacement()
        } else if (root._wasPressed) {
            root._wasPressed = false
            if (root.soundEnabled)
                MatusSoundService.playUi("ui-tick")
        }
    }
    Component.onCompleted: root._updateIndicatorPlacement()

    background: Item {
        width: root.availableWidth
        height: root.availableHeight
        x: root.leftPadding
        y: root.topPadding

        Loader {
            id: insetIconLoader

            z: 9
            active: root.iconMode === MatusSlider.IconMode.Inset
            visible: active
            width: root._iconSize
            height: root._iconSize
            x: root._iconPadding * 2
            y: (parent.height - height) / 2

            sourceComponent: Item {
                visible: root.icon !== "" && root._iconSize > 0

                // Counter-rotate so the glyph reads upright when vertical.
                MatusIcon {
                    rotation: root.isVertical ? 90 : 0
                    text: root.icon
                    color: root.active && root.visualPosition > 0 ? (root.effTone ? root.effTone.accOn : Theming.primaryOn) : Theming.surfaceVariantOn
                    font.pixelSize: root._iconSize

                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: root.iconClickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (root.iconClickable) {
                            root.iconClicked()
                        }
                    }
                }
            }
        }

        Rectangle {
            width: root._filledLength
            height: root._trackHeight

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            color: root.enabled ? root._activeColor : root._disabledColor

            topLeftRadius: root._shape
            bottomLeftRadius: root._shape
            topRightRadius: 2
            bottomRightRadius: 2
        }

        Rectangle {
            width: root._emptyLength
            height: root._trackHeight

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            color: root.enabled ? root._inactiveColor : root._disabledColor

            topLeftRadius: 2
            bottomLeftRadius: 2
            topRightRadius: root._shape
            bottomRightRadius: root._shape
        }

        Rectangle {
            id: endDot

            visible: root.enabled && root.active
            width: Math.round((root.isVertical ? 6 : 4) * Theming.paddingMultiplier * root._remainingOpacity)
            height: width
            radius: width / 2
            color: root._activeColor
            opacity: root._remainingOpacity

            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: Math.round((root.isVertical ? 10 : 4) * Theming.paddingMultiplier * root._remainingOpacity)
        }
    }

    handle: Rectangle {
        width: root._thickness
        height: root._handleSize
        x: root._handlePos - (width / 2)
        y: (root.availableHeight - height) / 2
        color: root.enabled ? root._activeColor : root._disabledColor
        radius: width / 2

        Behavior on width {
            MatusAnim {
                type: MatusAnim.DefaultSpatial
            }
        }

        Behavior on height {
            MatusAnim {
                type: MatusAnim.DefaultSpatial
            }
        }
    }

    Rectangle {
        id: valueIndicator

        readonly property bool isIndicatorActive: root.showValueIndicator && root.pressed

        width: root._indicatorWidth
        height: root._indicatorHeight
        radius: height / 2
        color: Theming.surfaceContainerHigh
        z: 99
        rotation: root.isVertical ? 90 : 0

        x: {
            if (!root.isVertical)
                return root.width > width ? Math.max(0, Math.min(root.width - width, root._handleTrackCenter - (width / 2))) : root._handleTrackCenter - (width / 2)

            const center = Math.max(height / 2, Math.min(root.width - (height / 2), root._handleTrackCenter + (height / 2) + root._indicatorGap))
            return center - (width / 2)
        }
        y: {
            if (root.isVertical)
                return (root.height - height) / 2
            return root._indicatorIsFlipped ? root._indicatorFlippedBelowY : root._indicatorNormalAboveY
        }

        transformOrigin: root.isVertical ? Item.Center : (root._indicatorIsFlipped ? Item.Top : Item.Bottom)
        scale: isIndicatorActive ? 1 : 0
        opacity: isIndicatorActive ? 1 : 0
        visible: opacity > 0

        Behavior on scale {
            NumberAnimation {
                duration: valueIndicator.isIndicatorActive ? MatusMotion.durationFastSpatial : MatusMotion.durationShort2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: valueIndicator.isIndicatorActive ? MatusMotion.curveEmphasizedDecel : MatusMotion.curveEmphasizedAccel
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: valueIndicator.isIndicatorActive ? MatusMotion.durationFastEffects : MatusMotion.durationShort2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: valueIndicator.isIndicatorActive ? MatusMotion.curveFastEffects : MatusMotion.curveFastSpatial
            }
        }

        MatusText {
            id: indicatorText

            anchors.centerIn: parent
            text: Math.round(root.value) + root.unit
            color: Theming.surfaceOn
            size: Theming.fontSizeNormal
            weight: MatusText.Weight.Medium
        }
    }

    Behavior on animPosition {
        enabled: !pressed

        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    HoverHandler {
        cursorShape: root.pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
    }
}

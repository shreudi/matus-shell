pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Bar

// Shared rounded-capsule battery gauge with detached cap and external charging bolt.
Item {
    id: root

    property int percentage: MatusBatteryService.percentage
    property bool isCharging: MatusBatteryService.isCharging
    property bool showPercentage: true
    property int orientation: BarGeometry.Orientation.Horizontal
    property real bodyWidth: Math.round(30 * Theming.paddingMultiplier)
    property real bodyHeight: Math.round(18 * Theming.paddingMultiplier)
    property color fillColor: (root.percentage < 20 && !root.isCharging) ? Theming.error : Theming.primary
    property color fillOnColor: Qt.colorEqual(root.fillColor, Theming.error) ? Theming.errorOn : Theming.primaryOn
    property color trackColor: Theming.withAlpha(Theming.surfaceVariant, 0.75)
    property color trackOnColor: Theming.surfaceVariantOn
    property color capColor: Theming.withAlpha(Theming.surfaceVariantOn, 0.5)
    property color boltColor: root.fillColor

    readonly property bool _isVertical: root.orientation === BarGeometry.Orientation.Vertical
    readonly property real _clampedPct: Math.max(0, Math.min(100, root.percentage))
    readonly property real _capGap: Math.round(2 * Theming.paddingMultiplier)
    readonly property real _capThickness: Math.max(2, Math.round(2.5 * Theming.paddingMultiplier))
    readonly property real _capLength: Math.round(root.bodyHeight * 0.4)
    readonly property real _boltGap: Math.round(2 * Theming.paddingMultiplier)
    readonly property real _boltSize: Math.round(13 * Theming.paddingMultiplier)
    readonly property real _tipSpan: root._capGap + root._capThickness + (root.isCharging ? root._boltGap + root._boltSize : 0)
    readonly property real _longAxis: root.bodyWidth + root._tipSpan
    readonly property real _shortAxis: root.bodyHeight
    readonly property real _bodyY: root._isVertical ? root._tipSpan : 0
    readonly property real _bodyRadius: Math.round(root.bodyHeight * 0.3)

    implicitWidth: root._isVertical ? root._shortAxis : root._longAxis
    implicitHeight: root._isVertical ? root._longAxis : root._shortAxis

    // Rounded capsule track with crisp edge-to-edge fill
    ClippingRectangle {
        id: capsuleBody

        x: 0
        y: root._bodyY
        width: root._isVertical ? root.bodyHeight : root.bodyWidth
        height: root._isVertical ? root.bodyWidth : root.bodyHeight
        radius: root._bodyRadius
        color: root.trackColor

        Rectangle {
            id: fillRect

            x: 0
            y: root._isVertical ? parent.height - height : 0
            width: root._isVertical ? parent.width : parent.width * (root._clampedPct / 100)
            height: root._isVertical ? parent.height * (root._clampedPct / 100) : parent.height
            color: root.fillColor

            Behavior on width {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Behavior on height {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Behavior on color {
                MatusBarColorAnimation {}
            }
        }
    }

    // Detached terminal cap (always visible)
    Rectangle {
        id: terminalCap

        x: root._isVertical ? Math.round((parent.width - width) / 2) : capsuleBody.width + root._capGap
        y: root._isVertical ? root._bodyY - root._capGap - height : Math.round((parent.height - height) / 2)
        width: root._isVertical ? root._capLength : root._capThickness
        height: root._isVertical ? root._capThickness : root._capLength
        radius: Math.min(width, height) / 2
        color: root.capColor
    }

    // Charging bolt — sits outside on the tip side, clear of the cap
    MatusIcon {
        id: boltIcon

        visible: root.isCharging
        x: root._isVertical ? Math.round((parent.width - width) / 2) : terminalCap.x + terminalCap.width + root._boltGap
        y: root._isVertical ? terminalCap.y - root._boltGap - height : Math.round((parent.height - height) / 2)
        width: root._boltSize
        height: root._boltSize
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: "bolt"
        fill: 1
        font.pixelSize: root._boltSize
        color: root.boltColor

        Behavior on color {
            MatusBarColorAnimation {}
        }
    }

    // Centered percentage — dual-color clipped at the exact fill edge
    Item {
        id: percentageText

        visible: root.showPercentage
        anchors.centerIn: capsuleBody
        width: percentageLabel.implicitWidth
        height: percentageLabel.implicitHeight

        MatusText {
            id: percentageLabel

            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.percentage
            color: root.trackOnColor
            size: Theming.fontSizeSmaller
            weight: MatusText.Weight.DemiBold
            features: ({
                    "tnum": 1
                })

            Behavior on color {
                MatusBarColorAnimation {}
            }
        }

        Item {
            readonly property real _filledW: Math.max(0, Math.min(percentageText.width, fillRect.width - (capsuleBody.width - percentageText.width) / 2))
            readonly property real _filledH: Math.max(0, Math.min(percentageText.height, fillRect.height - (capsuleBody.height - percentageText.height) / 2))

            x: 0
            y: root._isVertical ? percentageText.height - _filledH : 0
            width: root._isVertical ? parent.width : _filledW
            height: root._isVertical ? _filledH : parent.height
            clip: true

            MatusText {
                y: root._isVertical ? -(percentageText.height - parent.height) : 0
                width: percentageText.width
                height: percentageText.height
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: percentageLabel.text
                color: root.fillOnColor
                size: Theming.fontSizeSmaller
                weight: MatusText.Weight.DemiBold
                features: ({
                        "tnum": 1
                    })

                Behavior on color {
                    MatusBarColorAnimation {}
                }
            }
        }
    }
}

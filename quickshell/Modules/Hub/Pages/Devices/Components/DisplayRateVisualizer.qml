pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Modules.Hub

// Half-second refresh rate tick strip: one vertical line per picture drawn.
Rectangle {
    id: root

    property var tone: null
    property real hz: 60
    property color tickColor: root.effTone.acc

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("devices")
    readonly property int _tickCount: Math.max(10, Math.min(180, Math.round(root.hz * 0.5)))
    readonly property int _majorCount: Math.ceil(root._tickCount / 10)
    readonly property real _majorWidth: 2.5
    readonly property real _minorWidth: 1.5
    readonly property real _totalTickWidth: root._majorCount * root._majorWidth + (root._tickCount - root._majorCount) * root._minorWidth

    implicitHeight: Math.round(32 * Theming.paddingMultiplier)
    radius: Math.round(12 * Theming.radiusMultiplier)
    color: root.effTone.well
    clip: true

    Row {
        id: tickRow

        anchors.fill: parent
        anchors.leftMargin: Math.round(10 * Theming.paddingMultiplier)
        anchors.rightMargin: Math.round(10 * Theming.paddingMultiplier)
        anchors.topMargin: Math.round(7 * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round(7 * Theming.paddingMultiplier)
        spacing: Math.max(1, (width - root._totalTickWidth) / Math.max(1, root._tickCount - 1))

        Repeater {
            model: root._tickCount

            Rectangle {
                required property int index

                readonly property bool major: (index % 10 === 0)

                width: major ? root._majorWidth : root._minorWidth
                height: major ? tickRow.height : (tickRow.height * 0.58)
                anchors.verticalCenter: tickRow.verticalCenter
                radius: width / 2
                color: major ? root.tickColor : Theming.withAlpha(root.tickColor, 0.5)

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }
    }
}

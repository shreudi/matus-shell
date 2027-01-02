pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Modules.Bar

// Shared cava frequency-bars renderer downsampled from MatusCavaService.
Item {
    id: root

    property int barCount: 12
    property int orientation: 0
    property real dotSize: Math.round(3 * Theming.paddingMultiplier)
    property real maxBarHeight: Theming.barPillHeight * 0.7
    property real gain: MatusConfig.bar.widgets.audioVisualiser.pillGain

    readonly property real barSpacing: Theming.spacingSm
    // Explicit slot width avoids binding loops with implicitWidth under layout sizing.
    property real slotWidth: dotSize
    property real slotHeight: dotSize
    readonly property bool isSilent: MatusCavaService.isSilent

    property var _heights: []
    property int _frame: 0
    property bool _wasActive: false

    function _updateBars() {
        const count = root.barCount
        const dot = root.dotSize
        let heights = root._heights
        if (heights.length !== count) {
            heights = new Array(count)
            root._heights = heights
        }

        if (!root.visible || root.opacity <= 0.01) {
            for (let i = 0; i < count; i++)
                heights[i] = dot
            root._frame++
            return
        }

        const data = MatusCavaService.cavaData
        const maxH = root.maxBarHeight
        const dataLen = data.length

        if (dataLen === 0) {
            for (let i = 0; i < count; i++)
                heights[i] = dot
            root._frame++
            return
        }

        const binSize = dataLen / count
        for (let i = 0; i < count; i++) {
            const start = Math.floor(i * binSize)
            const end = Math.min(dataLen, Math.max(start + 1, Math.floor((i + 1) * binSize)))
            let sum = 0
            for (let j = start; j < end; j++)
                sum += data[j]
            const avg = sum / (end - start)
            const val = Math.min(1.0, avg * root.gain)
            heights[i] = Math.max(dot, val * maxH)
        }
        root._frame++
    }

    implicitWidth: root.orientation === BarGeometry.Orientation.Vertical ? maxBarHeight : barCount * slotWidth + (barCount - 1) * barSpacing
    implicitHeight: root.orientation === BarGeometry.Orientation.Vertical ? (barCount * slotHeight + (barCount - 1) * barSpacing) : maxBarHeight

    onVisibleChanged: {
        root._wasActive = root.visible && root.opacity > 0.01
        root._updateBars()
    }
    onOpacityChanged: {
        const active = root.visible && root.opacity > 0.01
        if (active !== root._wasActive) {
            root._wasActive = active
            root._updateBars()
        }
    }
    onBarCountChanged: root._updateBars()
    Component.onCompleted: {
        root._wasActive = root.visible && root.opacity > 0.01
        root._updateBars()
    }

    Connections {
        function onCavaDataChanged() {
            root._updateBars()
        }

        target: MatusCavaService
        enabled: root.visible && root.opacity > 0.01
    }

    // Fixed cell slots with center-pinned bars to prevent recentering bounce.
    Row {
        visible: root.orientation !== BarGeometry.Orientation.Vertical
        anchors.centerIn: parent
        spacing: root.barSpacing

        Repeater {
            model: root.orientation === BarGeometry.Orientation.Vertical ? 0 : root.barCount

            Item {
                id: slot

                required property int index

                width: root.slotWidth
                height: root.maxBarHeight

                Rectangle {
                    width: root.dotSize
                    height: {
                        // Touch _frame to re-evaluate after in-place _heights updates.
                        void root._frame
                        return root._heights[slot.index] ?? root.dotSize
                    }
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: Math.round(1.2 * Theming.fontMultiplier)
                    radius: root.dotSize / 2
                    color: Theming.primary
                    opacity: root.isSilent ? 0.3 : 0.85

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.SlowEffects
                        }
                    }
                }
            }
        }
    }

    Column {
        visible: root.orientation === BarGeometry.Orientation.Vertical
        anchors.centerIn: parent
        spacing: root.barSpacing

        Repeater {
            model: root.orientation === BarGeometry.Orientation.Vertical ? root.barCount : 0

            Item {
                id: vslot

                required property int index

                width: root.maxBarHeight
                height: root.slotHeight

                Rectangle {
                    width: {
                        // Touch _frame to re-evaluate after in-place _heights updates.
                        void root._frame
                        return root._heights[vslot.index] ?? root.dotSize
                    }
                    height: root.dotSize
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    radius: root.dotSize / 2
                    color: Theming.primary
                    opacity: root.isSilent ? 0.3 : 0.85

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.SlowEffects
                        }
                    }
                }
            }
        }
    }
}

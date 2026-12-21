pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Modules.Bar.Components
import qs.Modules.Bar.Widgets as BarWidgets

Item {
    id: root

    readonly property string groupStyle: MatusConfig.bar.island.groupStyle
    readonly property string centeredWidget: MatusConfig.bar.island.centeredWidget

    // Filtered to known glances; defaults to clock so the row never empties.
    readonly property var glances: {
        const known = ["clock", "weather", "network", "notifications", "battery", "dotSpacer"]
        const list = (MatusConfig.bar.island.layout || []).filter(id => known.indexOf(id) >= 0)
        return list.length > 0 ? list : ["clock"]
    }
    readonly property int _midIndex: centeredWidget !== "" ? glances.indexOf(centeredWidget) : -1
    readonly property bool _centerPinned: _midIndex >= 0
    readonly property var _leftHalf: _centerPinned ? glances.slice(0, _midIndex) : []
    readonly property var _rightHalf: _centerPinned ? glances.slice(_midIndex + 1) : []
    readonly property real _slotSpacing: {
        if (root.groupStyle === "segmented")
            return Math.round(2 * Theming.spacingMultiplier)
        if (root.groupStyle === "pills")
            return Math.round(MatusConfig.bar.groupPillSpacing * Theming.spacingMultiplier)
        return Theming.spacing
    }

    // Cancel simple clock/weather side padding in "none" mode so _slotSpacing owns gaps.
    function slotPadCompensation(id) {
        if (root.groupStyle !== "none")
            return 0
        if (id === "clock")
            return MatusConfig.bar.island.clock.style === "simple" ? -Math.round(10 * Theming.paddingMultiplier) : 0
        if (id === "weather")
            return MatusConfig.bar.island.weather.style === "simple" ? -Math.round(10 * Theming.paddingMultiplier) : 0
        return 0
    }

    function glanceComponent(id) {
        switch (id) {
        case "clock":
            return clockGlance
        case "weather":
            return weatherGlance
        case "network":
            return networkGlance
        case "battery":
            return batteryGlance
        case "notifications":
            return notificationGlance
        default:
            return dotGlance
        }
    }

    implicitWidth: {
        if (!_centerPinned)
            return normalRow.implicitWidth
        const leftW = _leftHalf.length > 0 ? (leftRow.implicitWidth + _slotSpacing) : 0
        const rightW = _rightHalf.length > 0 ? (rightRow.implicitWidth + _slotSpacing) : 0
        return 2 * Math.max(leftW, rightW) + middleSlot.implicitWidth
    }
    implicitHeight: _centerPinned ? Math.max(middleSlot.implicitHeight, leftRow.implicitHeight, rightRow.implicitHeight) : normalRow.implicitHeight
    width: implicitWidth
    height: implicitHeight

    // Sequential layout when no glance is pinned
    RowLayout {
        id: normalRow

        visible: !root._centerPinned
        anchors.centerIn: parent
        spacing: root._slotSpacing

        Repeater {
            model: root._centerPinned ? [] : root.glances
            delegate: GlanceSlot {
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: _padCompensation
                Layout.rightMargin: _padCompensation
            }
        }
    }

    // Left half — anchored to the pinned glance's left edge
    RowLayout {
        id: leftRow

        visible: root._centerPinned
        spacing: root._slotSpacing
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: middleSlot.left
        anchors.rightMargin: root._slotSpacing

        Repeater {
            model: root._centerPinned ? root._leftHalf : []
            delegate: GlanceSlot {
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: _padCompensation
                Layout.rightMargin: _padCompensation
            }
        }
    }

    // Pinned center glance
    GlanceSlot {
        id: middleSlot

        visible: root._centerPinned
        anchors.centerIn: parent
        modelData: root._centerPinned ? root.glances[root._midIndex] : ""
        index: root._centerPinned ? root._midIndex : 0
    }

    // Right half — anchored to the pinned glance's right edge
    RowLayout {
        id: rightRow

        visible: root._centerPinned
        spacing: root._slotSpacing
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: middleSlot.right
        anchors.leftMargin: root._slotSpacing

        Repeater {
            model: root._centerPinned ? root._rightHalf : []
            delegate: GlanceSlot {
                indexOffset: root._midIndex + 1
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: _padCompensation
                Layout.rightMargin: _padCompensation
            }
        }
    }

    Component {
        id: clockGlance

        BarWidgets.Clock {
            clockStyle: MatusConfig.bar.island.clock.style
            clockFormat: MatusConfig.services.clock.format
            showDate: MatusConfig.bar.island.clock.showDate
            pillSide: MatusConfig.bar.island.clock.pillSide
            interactive: false
        }
    }

    Component {
        id: weatherGlance

        BarWidgets.Weather {
            weatherStyle: MatusConfig.bar.island.weather.style
            iconSide: MatusConfig.bar.island.weather.iconSide
            showIcon: MatusConfig.bar.island.weather.showIcon
            interactive: false
        }
    }

    Component {
        id: networkGlance

        IslandNetwork {}
    }

    Component {
        id: batteryGlance

        IslandBattery {}
    }

    Component {
        id: notificationGlance

        IslandNotificationIndicator {}
    }

    // Pure separator — never draws background group chrome in any bar mode
    Component {
        id: dotGlance

        BarWidgets.DotSpacer {
            groupStyle: root.groupStyle
        }
    }

    component GlanceSlot: MatusBarGroup {
        id: slot

        required property string modelData
        required property int index
        property int indexOffset: 0

        readonly property int _padCompensation: root.slotPadCompensation(slot.modelData)

        groupStyle: root.groupStyle
        positionIndex: slot.indexOffset + slot.index
        positionCount: root.glances.length

        Loader {
            active: slot.modelData !== ""
            sourceComponent: slot.modelData !== "" ? root.glanceComponent(slot.modelData) : null
            onLoaded: slot.bindWidget(item, "Island", slot.modelData)
        }
    }
}

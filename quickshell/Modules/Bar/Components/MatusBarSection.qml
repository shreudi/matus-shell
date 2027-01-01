import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Modules.Bar

// Repeater-based bar section loading widgets into MatusBarGroup slots.
Item {
    id: section

    property var bar: null
    property var layout: []
    property string sectionName: ""
    // Optional widget ID pinned to the section center; empty disables pinning.
    property string centeredWidget: ""
    property int orientation: 0

    readonly property string _sectionGroupRole: {
        if (MatusConfig.bar.unifyGroupColors)
            return MatusConfig.bar.groupColor
        if (section.sectionName === "left")
            return MatusConfig.bar.leftGroupColor
        if (section.sectionName === "middle")
            return MatusConfig.bar.middleGroupColor
        if (section.sectionName === "right")
            return MatusConfig.bar.rightGroupColor
        return MatusConfig.bar.groupColor
    }
    readonly property color sectionGroupColor: Theming.resolveBarGroupColor(_sectionGroupRole)
    readonly property color _sectionGroupOnColor: groupStyle === "none" ? Theming.surfaceOn : Theming.resolveBarGroupOnColor(_sectionGroupRole)
    readonly property string groupStyle: {
        if (MatusConfig.bar.unifyGroupStyle)
            return MatusConfig.bar.groupStyle
        if (section.sectionName === "left")
            return MatusConfig.bar.leftGroupStyle
        if (section.sectionName === "middle")
            return MatusConfig.bar.middleGroupStyle
        return MatusConfig.bar.rightGroupStyle
    }
    // Inter-group spacing: configured pill gap, none spacing, or near-touching for segmented.
    readonly property real groupSpacing: {
        if (groupStyle === "pills")
            return Math.round(MatusConfig.bar.groupPillSpacing * Theming.spacingMultiplier)
        if (groupStyle === "none")
            return Math.round(MatusConfig.bar.groupNoneSpacing * Theming.spacingMultiplier)
        return Math.round(2 * Theming.spacingMultiplier)
    }
    readonly property var visibleLayout: {
        const list = layout || []
        if (!section.bar)
            return list
        return list.filter(id => section.bar.isWidgetVisible(id))
    }
    readonly property int midIndex: centeredWidget !== "" ? visibleLayout.indexOf(centeredWidget) : -1
    readonly property bool centerPinned: midIndex >= 0
    readonly property var leftHalf: centerPinned ? visibleLayout.slice(0, midIndex) : []
    readonly property var rightHalf: centerPinned ? visibleLayout.slice(midIndex + 1) : []

    // Span width of visible content (used by isolated island background sizing)
    readonly property real contentWidth: {
        if (visibleLayout.length === 0)
            return 0
        if (!centerPinned)
            return section.orientation === BarGeometry.Orientation.Vertical ? normalCol.implicitWidth : normalRow.implicitWidth
        if (section.orientation === BarGeometry.Orientation.Vertical) {
            const topW = leftCol.implicitWidth + groupSpacing
            const bottomW = rightCol.implicitWidth + groupSpacing
            return Math.max(leftHalf.length > 0 ? topW : 0, rightHalf.length > 0 ? bottomW : 0, middleGroup.implicitWidth)
        }
        const leftW = leftHalf.length > 0 ? (leftRow.implicitWidth + groupSpacing) : 0
        const rightW = rightHalf.length > 0 ? (rightRow.implicitWidth + groupSpacing) : 0
        return 2 * Math.max(leftW, rightW) + middleGroup.implicitWidth
    }
    readonly property real contentHeight: {
        if (visibleLayout.length === 0)
            return 0
        if (!centerPinned)
            return section.orientation === BarGeometry.Orientation.Vertical ? normalCol.implicitHeight : normalRow.implicitHeight
        if (section.orientation === BarGeometry.Orientation.Vertical) {
            const topH = leftHalf.length > 0 ? leftCol.implicitHeight : 0
            const bottomH = rightHalf.length > 0 ? rightCol.implicitHeight : 0
            const gaps = (leftHalf.length > 0 ? 1 : 0) + (rightHalf.length > 0 ? 1 : 0)
            return topH + bottomH + middleGroup.implicitHeight + gaps * groupSpacing
        }
        return Math.max(middleGroup.implicitHeight, leftRow.implicitHeight, rightRow.implicitHeight)
    }

    // Retain cava here so orientation flips don't churn retain/release on widget recreation.
    property bool cavaRetained: false

    function syncCavaRetain() {
        const shouldHold = section.visible && section.visibleLayout.indexOf("audioVisualiser") !== -1
        if (shouldHold && !section.cavaRetained) {
            section.cavaRetained = true
            MatusCavaService.retain()
        } else if (!shouldHold && section.cavaRetained) {
            section.cavaRetained = false
            MatusCavaService.release()
        }
    }

    function getWidgetItem(widgetId) {
        if (!section.centerPinned) {
            const repeater = section.orientation === BarGeometry.Orientation.Vertical ? normalColRepeater : normalRepeater
            for (let i = 0; i < repeater.count; i++) {
                const slot = repeater.itemAt(i)
                if (slot && slot.modelData === widgetId && slot.widgetItem)
                    return slot.widgetItem
            }
        } else {
            if (section.visibleLayout.length > section.midIndex && section.visibleLayout[section.midIndex] === widgetId) {
                if (middleLoader && middleLoader.item)
                    return middleLoader.item
            }
            const topRepeater = section.orientation === BarGeometry.Orientation.Vertical ? leftColRepeater : leftRepeater
            for (let i = 0; i < topRepeater.count; i++) {
                const slot = topRepeater.itemAt(i)
                if (slot && slot.modelData === widgetId && slot.widgetItem)
                    return slot.widgetItem
            }
            const bottomRepeater = section.orientation === BarGeometry.Orientation.Vertical ? rightColRepeater : rightRepeater
            for (let i = 0; i < bottomRepeater.count; i++) {
                const slot = bottomRepeater.itemAt(i)
                if (slot && slot.modelData === widgetId && slot.widgetItem)
                    return slot.widgetItem
            }
        }
        return null
    }

    // In pinned mode, collapse along-axis size to 0 so parent center aligns with middleGroup.
    implicitWidth: centerPinned ? (section.orientation === BarGeometry.Orientation.Vertical ? section.contentWidth : 0) : (section.orientation === BarGeometry.Orientation.Vertical ? normalCol.implicitWidth : normalRow.implicitWidth)
    implicitHeight: centerPinned ? (section.orientation === BarGeometry.Orientation.Vertical ? 0 : Math.max(middleGroup.implicitHeight, leftRow.implicitHeight, rightRow.implicitHeight)) : (section.orientation === BarGeometry.Orientation.Vertical ? normalCol.implicitHeight : normalRow.implicitHeight)
    width: implicitWidth
    height: implicitHeight

    onVisibleChanged: section.syncCavaRetain()
    onVisibleLayoutChanged: section.syncCavaRetain()

    Component.onCompleted: section.syncCavaRetain()

    Component.onDestruction: {
        if (section.cavaRetained)
            MatusCavaService.release()
    }

    // Plain sequential layout — left / right / even-count middle
    RowLayout {
        id: normalRow

        visible: !section.centerPinned && section.orientation !== BarGeometry.Orientation.Vertical
        spacing: section.groupSpacing

        Repeater {
            id: normalRepeater

            model: section.centerPinned || section.orientation === BarGeometry.Orientation.Vertical ? [] : section.visibleLayout
            delegate: GroupSlot {
                runCount: normalRepeater.count
            }
        }
    }

    ColumnLayout {
        id: normalCol

        visible: !section.centerPinned && section.orientation === BarGeometry.Orientation.Vertical
        spacing: section.groupSpacing

        Repeater {
            id: normalColRepeater

            model: section.centerPinned || section.orientation !== BarGeometry.Orientation.Vertical ? [] : section.visibleLayout
            delegate: GroupSlot {
                runCount: normalColRepeater.count
            }
        }
    }

    // Left half — anchored to the middle widget's left edge
    RowLayout {
        id: leftRow

        visible: section.centerPinned && section.orientation !== BarGeometry.Orientation.Vertical
        spacing: section.groupSpacing
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: middleGroup.left
        anchors.rightMargin: section.groupSpacing

        Repeater {
            id: leftRepeater

            model: section.centerPinned && section.orientation !== BarGeometry.Orientation.Vertical ? section.leftHalf : []
            delegate: GroupSlot {
                runCount: section.visibleLayout.length
            }
        }
    }

    // Top half — anchored to the middle widget's top edge
    ColumnLayout {
        id: leftCol

        visible: section.centerPinned && section.orientation === BarGeometry.Orientation.Vertical
        spacing: section.groupSpacing
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: middleGroup.top
        anchors.bottomMargin: section.groupSpacing

        Repeater {
            id: leftColRepeater

            model: section.centerPinned && section.orientation === BarGeometry.Orientation.Vertical ? section.leftHalf : []
            delegate: GroupSlot {
                runCount: section.visibleLayout.length
            }
        }
    }

    // The centered widget itself
    MatusBarGroup {
        id: middleGroup

        groupColor: section.sectionGroupColor
        groupOnColor: section._sectionGroupOnColor
        groupStyle: section.groupStyle
        orientation: section.orientation
        positionIndex: section.midIndex
        positionCount: section.visibleLayout.length
        visible: section.centerPinned
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter

        Loader {
            id: middleLoader

            active: section.centerPinned
            source: section.centerPinned && section.bar && section.visibleLayout.length > section.midIndex ? section.bar.getWidgetUrl(section.visibleLayout[section.midIndex]) : ""
            onLoaded: middleGroup.bindWidget(item, "Bar", "Center widget")
        }
    }

    // Right half — anchored to the middle widget's right edge
    RowLayout {
        id: rightRow

        visible: section.centerPinned && section.orientation !== BarGeometry.Orientation.Vertical
        spacing: section.groupSpacing
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: middleGroup.right
        anchors.leftMargin: section.groupSpacing

        Repeater {
            id: rightRepeater

            model: section.centerPinned && section.orientation !== BarGeometry.Orientation.Vertical ? section.rightHalf : []
            delegate: GroupSlot {
                indexOffset: section.midIndex + 1
                runCount: section.visibleLayout.length
            }
        }
    }

    // Bottom half — anchored to the middle widget's bottom edge
    ColumnLayout {
        id: rightCol

        visible: section.centerPinned && section.orientation === BarGeometry.Orientation.Vertical
        spacing: section.groupSpacing
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: middleGroup.bottom
        anchors.topMargin: section.groupSpacing

        Repeater {
            id: rightColRepeater

            model: section.centerPinned && section.orientation === BarGeometry.Orientation.Vertical ? section.rightHalf : []
            delegate: GroupSlot {
                indexOffset: section.midIndex + 1
                runCount: section.visibleLayout.length
            }
        }
    }

    // Group-wrapped widget slot; runCount comes from the Repeater, not parent.children.
    component GroupSlot: MatusBarGroup {
        id: slot

        required property string modelData
        required property int index
        // Slot count and offset in the containing run — drives the seam radii
        property int indexOffset: 0
        property int runCount: 1
        readonly property Item widgetItem: slotLoader.item

        groupColor: section.sectionGroupColor
        groupOnColor: section._sectionGroupOnColor
        groupStyle: section.groupStyle
        orientation: section.orientation
        positionIndex: slot.indexOffset + slot.index
        positionCount: slot.runCount
        Layout.alignment: section.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter

        Loader {
            id: slotLoader

            active: section.bar ? section.bar.isWidgetVisible(slot.modelData) : true
            source: section.bar ? section.bar.getWidgetUrl(slot.modelData) : ""
            onLoaded: slot.bindWidget(item, "Bar", slot.modelData)
        }
    }
}

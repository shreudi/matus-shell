pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Bar

Item {
    id: root

    property int orientation: 0
    // Expand direction from host bar section (middle splits at center)
    readonly property string expandSide: {
        if (root.orientation === BarGeometry.Orientation.Vertical) {
            if (MatusConfig.bar.leftLayout.indexOf("systemTray") >= 0)
                return "bottom"
            if (MatusConfig.bar.rightLayout.indexOf("systemTray") >= 0)
                return "top"
            const m = MatusConfig.bar.middleLayout
            const i = m.indexOf("systemTray")
            if (i < 0)
                return "bottom"
            const mid = Math.floor(m.length / 2)
            if (m.length % 2 === 1)
                return i <= mid ? "top" : "bottom"
            return i < m.length / 2 ? "top" : "bottom"
        }
        if (MatusConfig.bar.leftLayout.indexOf("systemTray") >= 0)
            return "right"
        if (MatusConfig.bar.rightLayout.indexOf("systemTray") >= 0)
            return "left"

        const m = MatusConfig.bar.middleLayout
        const i = m.indexOf("systemTray")
        if (i < 0)
            return "right"

        const mid = Math.floor(m.length / 2)
        if (m.length % 2 === 1)
            return i <= mid ? "left" : "right"

        return i < m.length / 2 ? "left" : "right"
    }

    readonly property real s: Theming.paddingMultiplier
    readonly property int padH: Math.round(4 * Theming.paddingMultiplier)
    readonly property int compactPad: Math.round(padH * 0.5)
    readonly property int itemSpacing: Math.round(Theming.spacingXs)
    readonly property real itemsWidth: SystemTray.items.values.length === 0 ? 0 : SystemTray.items.values.length * (Theming.barPillHeight + itemSpacing) - itemSpacing
    readonly property real itemsHeight: root.itemsWidth
    // Single collapse proxy prevents layout-fighting width/height Behaviors
    property real collapseSize: !MatusConfig.bar.widgets.tray.compact || root.expanded ? root.itemsWidth : 0
    readonly property real targetWidth: {
        if (SystemTray.items.values.length === 0)
            return 0

        if (!MatusConfig.bar.widgets.tray.compact)
            return root.collapseSize + padH * 2

        const arrowWidth = Theming.barPillHeight
        if (root.itemsWidth === 0)
            return Theming.barPillHeight

        const fullWidth = arrowWidth + itemSpacing + itemsWidth + compactPad * 2
        return Theming.barPillHeight + (root.collapseSize / itemsWidth) * (fullWidth - Theming.barPillHeight)
    }
    readonly property real targetHeight: {
        if (SystemTray.items.values.length === 0)
            return 0

        if (!MatusConfig.bar.widgets.tray.compact)
            return root.collapseSize + padH * 2

        const arrowHeight = Theming.barPillHeight
        if (root.itemsHeight === 0)
            return Theming.barPillHeight

        const fullHeight = arrowHeight + itemSpacing + itemsHeight + compactPad * 2
        return Theming.barPillHeight + (root.collapseSize / itemsHeight) * (fullHeight - Theming.barPillHeight)
    }
    property real currentLeftMargin: {
        if (!MatusConfig.bar.widgets.tray.compact)
            return padH

        return expanded ? compactPad : 0
    }
    property real currentTopMargin: root.currentLeftMargin
    property real arrowContainerWidth: {
        if (!MatusConfig.bar.widgets.tray.compact)
            return Theming.iconSizeSm

        return Theming.barPillHeight
    }
    property real arrowContainerHeight: root.arrowContainerWidth
    // Base arrow angle per expand side (+180° when expanded)
    readonly property real arrowBaseAngle: root.orientation === BarGeometry.Orientation.Vertical ? (root.expandSide === "bottom" ? 180 : 0) : (root.expandSide === "right" ? 90 : 270)

    property bool expanded: false
    readonly property bool containsMouse: hoverHandler.hovered

    function isAnyMenuOpen() {
        for (let i = 0; i < itemsRepeater.count; i++) {
            const widget = itemsRepeater.itemAt(i)
            if (widget && widget.popupOpen)
                return true
        }
        return false
    }

    LayoutMirroring.enabled: root.orientation !== BarGeometry.Orientation.Vertical && root.expandSide === "left"
    LayoutMirroring.childrenInherit: true

    implicitWidth: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : targetWidth
    implicitHeight: root.orientation === BarGeometry.Orientation.Vertical ? targetHeight : Theming.barPillHeight
    width: implicitWidth
    height: implicitHeight
    visible: SystemTray.items.values.length > 0
    onContainsMouseChanged: {
        if (containsMouse) {
            collapseTimer.stop()
            if (MatusConfig.bar.widgets.tray.compact && !MatusConfig.bar.widgets.tray.clickExpand)
                root.expanded = true
        } else {
            if (!MatusConfig.bar.widgets.tray.clickExpand)
                collapseTimer.start()
        }
    }
    Component.onCompleted: {
        MatusLogger.log("Tray", "SystemTray widget loaded. Active items count: " + SystemTray.items.values.length)
        for (let i = 0; i < SystemTray.items.values.length; i++) {
            const item = SystemTray.items.values[i]
            MatusLogger.log("Tray", "  - [" + i + "] id: " + item.id + " | title: " + item.title + " | icon: " + item.icon)
        }
    }

    Timer {
        id: collapseTimer

        interval: 150
        repeat: false
        onTriggered: {
            if (!root.containsMouse && !root.isAnyMenuOpen())
                root.expanded = false
        }
    }

    Connections {
        function onValuesChanged() {
            MatusLogger.log("Tray", "SystemTray items changed. Total: " + SystemTray.items.values.length)
            for (let i = 0; i < SystemTray.items.values.length; i++) {
                const item = SystemTray.items.values[i]
                MatusLogger.log("Tray", "  - [" + i + "] id: " + item.id + " | title: " + item.title)
            }
        }

        target: SystemTray.items
    }

    HoverHandler {
        id: hoverHandler
    }

    // Content column: expand arrow (compact mode) + tray items. Grid transposes Row into Column.
    GridLayout {
        id: mainRow

        columns: root.orientation === BarGeometry.Orientation.Vertical ? 1 : -1
        rows: root.orientation === BarGeometry.Orientation.Vertical ? -1 : 1
        x: root.orientation === BarGeometry.Orientation.Vertical ? ((parent.width - width) / 2) : root.currentLeftMargin
        y: root.orientation === BarGeometry.Orientation.Vertical ? root.currentTopMargin : ((parent.height - height) / 2)
        width: root.orientation === BarGeometry.Orientation.Vertical ? parent.width : implicitWidth
        height: root.orientation === BarGeometry.Orientation.Vertical ? implicitHeight : parent.height
        columnSpacing: (root.orientation !== BarGeometry.Orientation.Vertical && root.expandSide === "left" && MatusConfig.bar.widgets.tray.compact && !root.expanded) ? 0 : root.itemSpacing
        rowSpacing: (root.orientation === BarGeometry.Orientation.Vertical && root.expandSide === "top" && MatusConfig.bar.widgets.tray.compact && !root.expanded) ? 0 : root.itemSpacing

        // Compact-mode expand/collapse arrow toggle
        Item {
            id: expandArrowContainer

            Layout.column: 0
            Layout.row: root.orientation === BarGeometry.Orientation.Vertical && root.expandSide === "top" ? 1 : 0
            Layout.preferredWidth: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : root.arrowContainerWidth
            Layout.preferredHeight: root.orientation === BarGeometry.Orientation.Vertical ? root.arrowContainerHeight : Theming.barPillHeight
            visible: MatusConfig.bar.widgets.tray.compact

            // Arrow hover/press highlight
            Rectangle {
                id: expandHoverBg

                anchors.fill: parent
                radius: height / 2
                color: Theming.withAlpha(Theming.surfaceOn, ma.containsPress ? Theming.opacityPress : ma.containsMouse ? Theming.opacityHover : 0)
                visible: color.a > 0

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MatusRipple {
                id: expandRipple

                anchors.fill: parent
                cornerRadius: parent.height / 2
                rippleColor: Theming.primary
            }

            MaterialShape {
                id: expandIcon

                anchors.centerIn: parent
                shapeString: "Arrow"
                color: Theming.primary
                implicitSize: Theming.iconSizeSm
                rotation: root.expanded ? root.arrowBaseAngle + 180 : root.arrowBaseAngle
                z: 1

                Behavior on rotation {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MouseArea {
                id: ma

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: function (mouse) {
                    expandRipple.triggerRipple(mouse.x, mouse.y)
                }
                onClicked: {
                    root.expanded = !root.expanded
                }
            }
        }

        // Tray items column (collapses to zero along the expand axis in compact mode)
        GridLayout {
            id: itemsRow

            Layout.column: root.orientation === BarGeometry.Orientation.Vertical ? 0 : 1
            Layout.row: root.orientation === BarGeometry.Orientation.Vertical && root.expandSide === "top" ? 0 : (root.orientation === BarGeometry.Orientation.Vertical ? 1 : 0)
            Layout.preferredWidth: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : root.collapseSize
            Layout.preferredHeight: root.orientation === BarGeometry.Orientation.Vertical ? root.collapseSize : Theming.barPillHeight
            columns: root.orientation === BarGeometry.Orientation.Vertical ? 1 : -1
            rows: root.orientation === BarGeometry.Orientation.Vertical ? -1 : 1
            columnSpacing: root.itemSpacing
            rowSpacing: root.itemSpacing
            clip: true
            enabled: !MatusConfig.bar.widgets.tray.compact || root.expanded
            opacity: {
                if (!MatusConfig.bar.widgets.tray.compact)
                    return 1

                return root.expanded ? 1 : 0
            }

            Repeater {
                id: itemsRepeater

                model: SystemTray.items

                delegate: SystemTrayItemWidget {
                    required property var modelData

                    orientation: root.orientation
                    enabled: itemsRow.enabled
                    trayItemData: modelData
                    onPopupOpenChanged: {
                        if (!popupOpen && !root.containsMouse && !root.isAnyMenuOpen())
                            collapseTimer.start()
                    }
                }
            }

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    // Non-overshooting curve avoids negative-clamp freeze when collapsing to zero (gotchas §3.2)
    Behavior on collapseSize {
        MatusAnim {
            type: MatusAnim.StandardSmall
        }
    }

    Behavior on currentLeftMargin {
        MatusAnim {
            type: MatusAnim.StandardSmall
        }
    }

    Behavior on arrowContainerWidth {
        MatusAnim {
            type: MatusAnim.StandardSmall
        }
    }
}

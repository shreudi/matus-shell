pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Modules.Bar
import qs.Modules.Bar.Components

// Alternative workspace indicators ("gnome" pill and "ticks" marks).
Item {
    id: root

    property string style: "gnome"
    property var wsMap: ({})
    property int count: 6
    property int activeWsIndex: -1
    property bool animationsEnabled: true
    // Sticky pager base (workspaces past count wrap into next page)
    readonly property int groupOffset: root.activeWsIndex >= 0 && root.count > 0 ? Math.floor(root.activeWsIndex / root.count) * root.count : 0

    readonly property real s: Theming.paddingMultiplier
    property int orientation: 0
    readonly property real slot: Math.round(16 * root.s)
    // Extra clearance when the active gnome pill overflows its slot
    readonly property real gnomeExtra: (root.style === "gnome" && root.activeWsIndex >= 0) ? Math.round(24 * root.s) : 0
    readonly property int padH: Math.round(16 * root.s)

    readonly property color activeColor: Theming.primary
    readonly property color occupiedColor: Theming.withAlpha(Theming.surfaceVariantOn, 0.85)
    readonly property color emptyColor: Theming.withAlpha(Theming.surfaceVariantOn, 0.35)
    readonly property real contentWidth: root.count * root.slot + root.gnomeExtra

    signal focusRequested(string wsName)
    signal wheelScrolled(var wheel)

    function indexAt(position) {
        const local = position - root.padH
        if (local < 0 || local >= root.contentWidth || root.count <= 0)
            return -1

        if (root.gnomeExtra === 0)
            return Math.min(root.count - 1, Math.max(0, Math.floor(local / root.slot)))

        const active = root.activeWsIndex
        if (active < 0)
            return Math.min(root.count - 1, Math.max(0, Math.floor(local / root.slot)))

        const activeEnd = (active + 1) * root.slot + root.gnomeExtra
        if (local < active * root.slot)
            return Math.min(root.count - 1, Math.max(0, Math.floor(local / root.slot)))
        if (local < activeEnd)
            return active

        const remaining = local - activeEnd
        return Math.min(root.count - 1, Math.max(0, active + 1 + Math.floor(remaining / root.slot)))
    }

    implicitWidth: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : (root.contentWidth + root.padH * 2)
    implicitHeight: root.orientation === BarGeometry.Orientation.Vertical ? (root.contentWidth + root.padH * 2) : Theming.barPillHeight

    // Full-span hit area tracking mouse hover and click dispatch
    MouseArea {
        id: mouseArea

        readonly property int hoverIndex: root.indexAt(root.orientation === BarGeometry.Orientation.Vertical ? mouseY : mouseX)

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton

        onPressed: {
            const idx = hoverIndex
            if (idx >= 0 && idx < root.count)
                root.focusRequested(String(root.groupOffset + idx + 1))
        }

        onWheel: wheel => root.wheelScrolled(wheel)
    }

    // Workspace cells container
    Item {
        id: contentContainer

        x: root.orientation === BarGeometry.Orientation.Vertical ? 0 : root.padH
        y: root.orientation === BarGeometry.Orientation.Vertical ? root.padH : 0
        width: root.orientation === BarGeometry.Orientation.Vertical ? parent.width : root.contentWidth
        height: root.orientation === BarGeometry.Orientation.Vertical ? root.contentWidth : parent.height

        Repeater {
            model: root.visible ? root.count : 0

            delegate: Item {
                id: cell

                required property int index

                readonly property string wsName: String(root.groupOffset + cell.index + 1)
                readonly property var ws: root.wsMap[cell.wsName] || null
                readonly property bool active: root.groupOffset + cell.index === root.activeWsIndex
                readonly property bool isOccupied: !cell.active && Boolean(cell.ws && cell.ws.toplevels && cell.ws.toplevels.values && cell.ws.toplevels.values.length > 0)
                readonly property bool hovered: mouseArea.containsMouse && mouseArea.hoverIndex === cell.index
                readonly property color tone: cell.active ? root.activeColor : (cell.isOccupied ? root.occupiedColor : root.emptyColor)

                property real cellStart: cell.index * root.slot + (root.groupOffset + cell.index > root.activeWsIndex ? root.gnomeExtra : 0)
                property real cellLength: root.slot + (cell.active ? root.gnomeExtra : 0)

                x: root.orientation === BarGeometry.Orientation.Vertical ? 0 : cell.cellStart
                y: root.orientation === BarGeometry.Orientation.Vertical ? cell.cellStart : 0
                width: root.orientation === BarGeometry.Orientation.Vertical ? root.width : cell.cellLength
                height: root.orientation === BarGeometry.Orientation.Vertical ? cell.cellLength : root.height

                Behavior on cellStart {
                    enabled: root.style === "gnome" && root.animationsEnabled

                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                Behavior on cellLength {
                    enabled: root.style === "gnome" && root.animationsEnabled

                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                // GNOME style mark: pill that expands from 10x10 circle to 26x10 capsule pill
                Rectangle {
                    id: gnomeMark

                    readonly property real shortSide: Math.round(10 * root.s)
                    readonly property real longSide: cell.active ? Math.round(38 * root.s) : shortSide

                    anchors.centerIn: parent
                    visible: root.style === "gnome"
                    width: root.orientation === BarGeometry.Orientation.Vertical ? shortSide : longSide
                    height: root.orientation === BarGeometry.Orientation.Vertical ? longSide : shortSide
                    radius: shortSide / 2
                    color: cell.tone
                    opacity: cell.active || cell.isOccupied || cell.hovered ? 1 : 0.8

                    Behavior on width {
                        enabled: root.style === "gnome" && root.animationsEnabled

                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on height {
                        enabled: root.style === "gnome" && root.animationsEnabled

                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on color {
                        MatusBarColorAnimation {}
                    }
                }

                // Ticks style mark: vertical tick (height: 8 empty -> 14 occupied -> 22 active, +4 on hover)
                Rectangle {
                    id: tickMark

                    readonly property real thickness: Math.max(3, Math.round(5 * root.s))
                    readonly property real longSide: (cell.active ? Math.round(22 * root.s) : cell.isOccupied ? Math.round(14 * root.s) : Math.round(8 * root.s)) + (cell.hovered ? Math.round(4 * root.s) : 0)

                    anchors.centerIn: parent
                    visible: root.style === "ticks"
                    width: root.orientation === BarGeometry.Orientation.Vertical ? longSide : thickness
                    height: root.orientation === BarGeometry.Orientation.Vertical ? thickness : longSide
                    radius: thickness / 2
                    color: cell.tone

                    Behavior on width {
                        enabled: root.style === "ticks" && root.animationsEnabled

                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on height {
                        enabled: root.style === "ticks" && root.animationsEnabled

                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on color {
                        MatusBarColorAnimation {}
                    }
                }
            }
        }
    }
}

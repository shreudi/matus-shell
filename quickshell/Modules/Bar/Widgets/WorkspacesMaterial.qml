pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Modules.Bar
import qs.Modules.Bar.Components

Item {
    id: root

    required property var wsMap
    required property int shownCount
    property int orientation: 0

    readonly property real s: Theming.paddingMultiplier
    readonly property real cellSize: 24 * root.s
    readonly property real cellSpacing: Math.round(8 * root.s)
    readonly property real pad: Math.round(4 * root.s)
    readonly property real activeShapeScale: 2 / 3
    readonly property real occupiedShapeScale: 2 / 5
    readonly property real emptyShapeScale: 1 / 4

    readonly property var funShapes: [MaterialShape.Shape.Slanted, MaterialShape.Shape.Arch, MaterialShape.Shape.Oval, MaterialShape.Shape.Pill, MaterialShape.Shape.Triangle, MaterialShape.Shape.Arrow, MaterialShape.Shape.Diamond, MaterialShape.Shape.Pentagon, MaterialShape.Shape.Gem, MaterialShape.Shape.VerySunny, MaterialShape.Shape.Sunny, MaterialShape.Shape.Cookie4Sided, MaterialShape.Shape.Cookie6Sided, MaterialShape.Shape.Cookie7Sided, MaterialShape.Shape.Cookie9Sided, MaterialShape.Shape.Cookie12Sided, MaterialShape.Shape.Clover4Leaf, MaterialShape.Shape.Clover8Leaf, MaterialShape.Shape.SoftBurst, MaterialShape.Shape.Ghostish]

    readonly property string activeWsName: Hyprland.focusedWorkspace?.name ?? ""
    readonly property int activeWsNumber: {
        const n = parseInt(root.activeWsName, 10)
        return isNaN(n) ? 0 : n
    }
    readonly property int activeWsIndex: root.activeWsNumber - root.groupOffset - 1
    property int groupOffset: 0
    readonly property var wsNames: {
        const names = []
        for (let i = 0; i < root.shownCount; i++)
            names.push(String(root.groupOffset + i + 1))
        return names
    }

    property int hoveredIndex: -1
    readonly property real hoverTargetIndex: root.hoveredIndex >= 0 ? root.hoveredIndex : root.activeWsIndex
    // Dual-speed trailing indices: lead races ahead while follow lags behind
    property real activeLead: root.activeWsIndex
    property real activeFollow: root.activeWsIndex
    property real hoverLead: root.hoverTargetIndex
    property real hoverFollow: root.hoverTargetIndex

    function pillX(lead, follow) {
        return row.x + Math.min(lead, follow) * (root.cellSize + root.cellSpacing)
    }

    function pillY(lead, follow) {
        return row.y + Math.min(lead, follow) * (root.cellSize + root.cellSpacing)
    }

    function pillWidth(lead, follow) {
        return Math.abs(lead - follow) * (root.cellSize + root.cellSpacing) + root.cellSize
    }

    // Nearest-cell mapping for the root hover area
    function cellIndexAt(mx) {
        const pitch = root.cellSize + root.cellSpacing
        const pos = root.orientation === BarGeometry.Orientation.Vertical ? mx - row.y - root.cellSize / 2 : mx - row.x - root.cellSize / 2
        const idx = Math.round(pos / pitch)
        return Math.max(0, Math.min(root.shownCount - 1, idx))
    }

    // Focus a workspace by name, the name is Lua-quoted inside the dispatch expression.
    function focusWorkspace(wsName) {
        const quoted = wsName.replace(/\\/g, "\\\\").replace(/"/g, "\\\"")
        MatusLogger.log("Ws", "Clicked: " + wsName)
        Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + quoted + "\" })")
    }

    function updateGroupOffset() {
        if (root.activeWsNumber < 1)
            return
        root.groupOffset = Math.floor((root.activeWsNumber - 1) / root.shownCount) * root.shownCount
    }

    implicitWidth: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : (row.contentWidth + root.pad * 2)
    implicitHeight: root.orientation === BarGeometry.Orientation.Vertical ? (row.contentHeight + root.pad * 2) : Theming.barPillHeight
    width: implicitWidth
    height: implicitHeight

    Component.onCompleted: updateGroupOffset()
    onActiveWsNumberChanged: updateGroupOffset()

    // Dual-speed trailing glides
    Behavior on activeLead {
        enabled: MatusOverlays.barContent && MatusOverlays.barContent.state.revealProgress > 0.99

        NumberAnimation {
            duration: MatusMotion.durationShort2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on activeFollow {
        enabled: MatusOverlays.barContent && MatusOverlays.barContent.state.revealProgress > 0.99

        NumberAnimation {
            duration: MatusMotion.durationMedium2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on hoverLead {
        enabled: MatusOverlays.barContent && MatusOverlays.barContent.state.revealProgress > 0.99

        NumberAnimation {
            duration: MatusMotion.durationShort2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on hoverFollow {
        enabled: MatusOverlays.barContent && MatusOverlays.barContent.state.revealProgress > 0.99

        NumberAnimation {
            duration: MatusMotion.durationMedium2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    // Hover pill trails while hovering
    Rectangle {
        id: hoverPill

        x: root.orientation === BarGeometry.Orientation.Vertical ? row.x : Math.round(root.pillX(root.hoverLead, root.hoverFollow))
        y: root.orientation === BarGeometry.Orientation.Vertical ? Math.round(root.pillY(root.hoverLead, root.hoverFollow)) : row.y
        width: root.orientation === BarGeometry.Orientation.Vertical ? root.cellSize : Math.round(root.pillWidth(root.hoverLead, root.hoverFollow))
        height: root.orientation === BarGeometry.Orientation.Vertical ? Math.round(root.pillWidth(root.hoverLead, root.hoverFollow)) : root.cellSize
        radius: root.orientation === BarGeometry.Orientation.Vertical ? width / 2 : height / 2
        color: "transparent"
        visible: root.activeWsNumber >= 1 && root.activeWsIndex >= 0 && root.activeWsIndex < root.shownCount

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theming.withAlpha(Theming.primary, 0.18)
            opacity: root.hoveredIndex >= 0 ? 1 : 0

            Behavior on opacity {
                enabled: MatusOverlays.barContent && MatusOverlays.barContent.state.revealProgress > 0.99

                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    // Trailing highlight that stretches between cells and contracts onto the
    // active workspace cell
    Rectangle {
        id: activePill

        x: root.orientation === BarGeometry.Orientation.Vertical ? row.x : Math.round(root.pillX(root.activeLead, root.activeFollow))
        y: root.orientation === BarGeometry.Orientation.Vertical ? Math.round(root.pillY(root.activeLead, root.activeFollow)) : row.y
        width: root.orientation === BarGeometry.Orientation.Vertical ? root.cellSize : Math.round(root.pillWidth(root.activeLead, root.activeFollow))
        height: root.orientation === BarGeometry.Orientation.Vertical ? Math.round(root.pillWidth(root.activeLead, root.activeFollow)) : root.cellSize
        radius: root.orientation === BarGeometry.Orientation.Vertical ? width / 2 : height / 2
        color: Theming.primary
        visible: root.activeWsNumber >= 1 && root.activeWsIndex >= 0 && root.activeWsIndex < root.shownCount
    }

    // Lazy list of workspace cells
    ListView {
        id: row

        x: root.orientation === BarGeometry.Orientation.Vertical ? ((parent.width - width) / 2) : root.pad
        y: root.orientation === BarGeometry.Orientation.Vertical ? root.pad : 0
        width: root.orientation === BarGeometry.Orientation.Vertical ? root.cellSize : contentWidth
        height: root.orientation === BarGeometry.Orientation.Vertical ? contentHeight : root.cellSize
        anchors.verticalCenter: root.orientation === BarGeometry.Orientation.Vertical ? undefined : parent.verticalCenter

        orientation: root.orientation === BarGeometry.Orientation.Vertical ? ListView.Vertical : ListView.Horizontal
        interactive: false
        spacing: root.cellSpacing

        model: ScriptModel {
            values: root.visible ? root.wsNames : []
        }

        delegate: WorkspaceCell {}
    }

    // Mouse area for hover tracking
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: mouse => root.hoveredIndex = root.cellIndexAt(root.orientation === BarGeometry.Orientation.Vertical ? mouse.y : mouse.x)
        onContainsMouseChanged: if (!containsMouse)
            root.hoveredIndex = -1
    }

    component WorkspaceCell: Item {
        id: cell

        required property string modelData

        readonly property var ws: root.wsMap[cell.modelData] ?? null
        readonly property bool isActive: cell.modelData === root.activeWsName
        readonly property bool isOccupied: cell.ws ? (!cell.ws.active && cell.ws.toplevels?.values?.length > 0) : false
        readonly property real shapeScale: isActive ? root.activeShapeScale : isOccupied ? root.occupiedShapeScale : root.emptyShapeScale

        property int currentShape: MaterialShape.Shape.Circle

        function applyShape() {
            if (isActive)
                currentShape = root.funShapes[Math.floor(Math.random() * root.funShapes.length)]
            else
                currentShape = isOccupied ? MaterialShape.Shape.Square : MaterialShape.Shape.Circle
        }

        width: root.cellSize
        height: root.cellSize

        onIsActiveChanged: applyShape()
        onIsOccupiedChanged: applyShape()
        Component.onCompleted: applyShape()

        // Morphing shape , use the fun shape when active, square when occupied,
        // circle when empty.
        MaterialShape {
            anchors.centerIn: parent
            implicitSize: cell.width
            scale: cell.shapeScale
            shape: cell.currentShape
            color: cell.isActive ? Theming.primaryOn : cell.isOccupied ? Theming.withAlpha(Theming.surfaceVariantOn) : Theming.withAlpha(Theming.surfaceVariantOn, Theming.opacityHint)

            Behavior on color {
                MatusBarColorAnimation {}
            }

            Behavior on scale {
                enabled: MatusOverlays.barContent && MatusOverlays.barContent.state.revealProgress > 0.99

                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        // Click hit area (slightly oversized)
        MouseArea {
            anchors.fill: parent
            anchors.margins: -Math.round(4 * root.s)
            z: 2
            cursorShape: Qt.PointingHandCursor
            onClicked: root.focusWorkspace(cell.modelData)
        }
    }
}

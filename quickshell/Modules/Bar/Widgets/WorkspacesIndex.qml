pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Bar
import qs.Modules.Bar.Components

Item {
    id: root

    required property var wsMap
    required property int shownCount
    property int orientation: 0

    readonly property real activeSize: Math.round(Theming.barPillHeight * 0.52)
    readonly property real restSize: Math.max(Math.round(9 * Theming.fontMultiplier), Math.round(Theming.barPillHeight * 0.3))
    readonly property real hoverLift: Math.round(Theming.barPillHeight * 0.08)
    readonly property real pad: Math.round(8 * Theming.paddingMultiplier)
    // Fixed width from widest active label so switching numerals never reflows
    readonly property real slotWidth: Math.max(Math.round(Theming.barPillHeight * 0.46), Math.ceil(widestMetrics.implicitWidth) + Math.round(6 * Theming.paddingMultiplier))

    readonly property string activeWsName: Hyprland.focusedWorkspace?.name ?? ""
    readonly property int activeWsNumber: {
        const n = parseInt(root.activeWsName, 10)
        return isNaN(n) ? 0 : n
    }
    property int groupOffset: 0
    readonly property string widestLabel: {
        let widest = "1"
        for (let i = 0; i < root.shownCount; i++) {
            const label = root.labelFor(String(root.groupOffset + i + 1))
            if (label.length > widest.length)
                widest = label
        }
        return widest
    }

    function labelFor(wsName) {
        const map = MatusConfig.bar.widgets.workspaces.numberMap
        const n = parseInt(wsName, 10)
        if (!isNaN(n) && n >= 1 && n <= map.length && String(map[n - 1]).length > 0)
            return String(map[n - 1])
        return wsName
    }

    // Focus a workspace by name, the name is Lua-quoted inside the dispatch expression.
    function focusWorkspace(wsName) {
        const quoted = wsName.replace(/\\/g, "\\\\").replace(/"/g, "\\\"")
        MatusLogger.log("Ws", "Clicked: " + wsName)
        Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + quoted + "\" })")
    }

    function updateGroupOffset() {
        if (root.shownCount <= 0 || root.activeWsNumber < 1)
            return
        root.groupOffset = Math.floor((root.activeWsNumber - 1) / root.shownCount) * root.shownCount
    }

    implicitWidth: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : (row.implicitWidth + root.pad * 2)
    implicitHeight: root.orientation === BarGeometry.Orientation.Vertical ? (col.implicitHeight + root.pad * 2) : Theming.barPillHeight
    width: implicitWidth
    height: implicitHeight

    Component.onCompleted: updateGroupOffset()
    onActiveWsNumberChanged: updateGroupOffset()
    onShownCountChanged: updateGroupOffset()

    // Hidden metrics text measuring the widest label at active size
    MatusText {
        id: widestMetrics

        visible: false
        text: root.widestLabel
        size: root.activeSize
        weight: MatusText.Weight.Bold
        features: ({
                "tnum": 1
            })
    }

    // Workspace numeral slots
    Row {
        id: row

        visible: root.orientation !== BarGeometry.Orientation.Vertical
        x: root.pad
        anchors.verticalCenter: parent.verticalCenter

        Repeater {
            model: root.visible && root.orientation !== BarGeometry.Orientation.Vertical ? root.shownCount : 0

            delegate: IndexSlot {}
        }
    }

    Column {
        id: col

        visible: root.orientation === BarGeometry.Orientation.Vertical
        y: root.pad
        anchors.horizontalCenter: parent.horizontalCenter

        Repeater {
            model: root.visible && root.orientation === BarGeometry.Orientation.Vertical ? root.shownCount : 0

            delegate: IndexSlot {}
        }
    }

    component IndexSlot: Item {
        id: slot

        required property int index

        readonly property string wsName: String(root.groupOffset + slot.index + 1)
        readonly property var ws: root.wsMap[slot.wsName] ?? null
        readonly property bool isActive: slot.wsName === root.activeWsName
        readonly property bool isOccupied: slot.ws ? (!slot.ws.active && slot.ws.toplevels?.values?.length > 0) : false
        readonly property bool hovered: slotMouse.containsMouse

        width: root.orientation === BarGeometry.Orientation.Vertical ? (root.activeSize + root.hoverLift) : root.slotWidth
        height: root.orientation === BarGeometry.Orientation.Vertical ? root.slotWidth : (root.activeSize + root.hoverLift)

        // Animate font.pixelSize (never scale); QtRendering avoids hinted integer snapping
        MatusText {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.orientation === BarGeometry.Orientation.Vertical ? 0 : (slot.hovered && !slot.isActive ? -root.hoverLift : 0)
            anchors.horizontalCenterOffset: root.orientation === BarGeometry.Orientation.Vertical && slot.hovered && !slot.isActive ? -root.hoverLift : 0
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter

            renderType: Text.QtRendering
            text: root.labelFor(slot.wsName)
            size: slot.isActive ? root.activeSize : root.restSize
            weight: slot.isActive ? MatusText.Weight.Bold : slot.isOccupied ? MatusText.Weight.DemiBold : MatusText.Weight.Regular
            features: ({
                    "tnum": 1
                })
            color: slot.isActive || slot.hovered ? Theming.primary : Theming.surfaceVariantOn
            opacity: slot.isActive ? MatusConfig.bar.widgets.workspaces.activeOpacity / 100 : slot.hovered ? 1 : slot.isOccupied ? 0.75 : 0.32

            Behavior on font.pixelSize {
                enabled: MatusOverlays.barContent && MatusOverlays.barContent.state.revealProgress > 0.99

                MatusAnim {
                    type: MatusAnim.DefaultEffects
                }
            }

            Behavior on opacity {
                enabled: MatusOverlays.barContent && MatusOverlays.barContent.state.revealProgress > 0.99

                MatusAnim {
                    type: MatusAnim.DefaultEffects
                }
            }

            Behavior on anchors.verticalCenterOffset {
                enabled: MatusOverlays.barContent && MatusOverlays.barContent.state.revealProgress > 0.99

                MatusAnim {
                    type: MatusAnim.DefaultEffects
                }
            }

            Behavior on anchors.horizontalCenterOffset {
                enabled: MatusOverlays.barContent && MatusOverlays.barContent.state.revealProgress > 0.99

                MatusAnim {
                    type: MatusAnim.DefaultEffects
                }
            }

            Behavior on color {
                MatusBarColorAnimation {}
            }
        }

        // Click + hover hit area
        MouseArea {
            id: slotMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.focusWorkspace(slot.wsName)
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

Rectangle {
    id: root

    // View index within DashboardContent (not a nav position)
    property int activeIndex: 0
    readonly property int activePos: {
        for (let i = 0; i < root.navItems.length; i++)
            if (root.navItems[i].view === root.activeIndex)
                return i
        return -1
    }
    readonly property bool isNavActive: root.activePos >= 0
    property int hoveredIndex: -1
    readonly property real hoverTargetIndex: root.hoveredIndex >= 0 ? root.hoveredIndex : (root.isNavActive ? root.activePos : 0)

    // Dual-speed trailing indices (lead: Short2, follow: Medium2)
    property real activeLead: root.isNavActive ? root.activePos : 0
    property real activeFollow: root.isNavActive ? root.activePos : 0
    property real hoverLead: root.hoverTargetIndex
    property real hoverFollow: root.hoverTargetIndex
    readonly property int itemSize: Math.round(44 * Theming.paddingMultiplier)
    readonly property int itemSpacing: Math.round(6 * Theming.spacingMultiplier)
    readonly property int pillPadding: Math.round(5 * Theming.paddingMultiplier)

    // Subset for look test (0-4); island hides the rail entirely.
    readonly property var navItems: [
        {
            icon: "home",
            shape: MaterialShape.Shape.Cookie4Sided,
            view: 0
        },
        {
            icon: "cloud",
            shape: MaterialShape.Shape.VerySunny,
            view: 1
        },
        {
            icon: "music_note",
            shape: MaterialShape.Shape.Bun,
            view: 2
        },
        {
            icon: "timer",
            shape: MaterialShape.Shape.Arch,
            view: 3
        },
        {
            icon: "edit_note",
            shape: MaterialShape.Shape.Gem,
            view: 4
        }
    ]

    signal navigate(int index)

    function pillY(lead, follow) {
        return root.pillPadding + Math.min(lead, follow) * (root.itemSize + root.itemSpacing)
    }

    function pillHeight(lead, follow) {
        return Math.abs(lead - follow) * (root.itemSize + root.itemSpacing) + root.itemSize
    }

    // Nearest-item index mapping for continuous root hover tracking
    function itemIndexAt(my) {
        const pitch = root.itemSize + root.itemSpacing
        const idx = Math.round((my - root.pillPadding - root.itemSize / 2) / pitch)
        return Math.max(0, Math.min(root.navItems.length - 1, idx))
    }

    implicitWidth: pillPadding * 2 + itemSize
    implicitHeight: pillPadding * 2 + navItems.length * itemSize + (navItems.length - 1) * itemSpacing
    radius: Theming.radiusPill
    color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

    onActivePosChanged: {
        if (root.isNavActive) {
            activeLead = root.activePos
            activeFollow = root.activePos
        }
    }

    onHoverTargetIndexChanged: {
        hoverLead = root.hoverTargetIndex
        hoverFollow = root.hoverTargetIndex
    }

    Behavior on activeLead {
        NumberAnimation {
            duration: MatusMotion.durationShort2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on activeFollow {
        NumberAnimation {
            duration: MatusMotion.durationMedium2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on hoverLead {
        NumberAnimation {
            duration: MatusMotion.durationShort2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on hoverFollow {
        NumberAnimation {
            duration: MatusMotion.durationMedium2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    // Hover trail indicator
    Rectangle {
        id: hoverPill

        x: root.pillPadding
        y: Math.round(root.pillY(root.hoverLead, root.hoverFollow))
        width: root.itemSize
        height: Math.round(root.pillHeight(root.hoverLead, root.hoverFollow))
        radius: height / 2
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theming.withAlpha(Theming.primary, 0.18)
            opacity: root.hoveredIndex >= 0 ? 1 : 0

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    // Active trail indicator
    Rectangle {
        id: activePill

        x: root.pillPadding
        y: Math.round(root.pillY(root.activeLead, root.activeFollow))
        width: root.itemSize
        height: Math.round(root.pillHeight(root.activeLead, root.activeFollow))
        radius: height / 2
        color: Theming.primaryContainer
        opacity: root.isNavActive ? 1 : 0

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Nav item column
    Column {
        x: root.pillPadding
        y: root.pillPadding
        spacing: root.itemSpacing

        Repeater {
            model: root.navItems

            delegate: NavItem {
                required property int index
                required property var modelData

                itemIndex: index
                iconName: modelData.icon
                shapePreset: modelData.shape
                active: root.activePos === index
            }
        }
    }

    // Root mouse & wheel controller for continuous hover, click, and wheel cycling
    MouseArea {
        id: rootMa

        property real wheelAccum: 0

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onPositionChanged: mouse => root.hoveredIndex = root.itemIndexAt(mouse.y)
        onContainsMouseChanged: {
            if (!containsMouse)
                root.hoveredIndex = -1
        }
        onClicked: mouse => {
            const idx = root.itemIndexAt(mouse.y)
            root.navigate(root.navItems[idx].view)
        }
        onWheel: wheel => {
            rootMa.wheelAccum += wheel.angleDelta.y
            let targetIdx = root.isNavActive ? root.activePos : 0
            while (rootMa.wheelAccum <= -120 && targetIdx < root.navItems.length - 1) {
                targetIdx++
                rootMa.wheelAccum += 120
            }
            while (rootMa.wheelAccum >= 120 && targetIdx > 0) {
                targetIdx--
                rootMa.wheelAccum -= 120
            }
            if (targetIdx !== root.activePos)
                root.navigate(root.navItems[targetIdx].view)
            rootMa.wheelAccum = Math.max(-120, Math.min(120, rootMa.wheelAccum))
        }
    }

    component NavItem: Item {
        id: navItem

        property int itemIndex: 0
        property string iconName: ""
        property int shapePreset: MaterialShape.Shape.Circle
        property bool active: false
        readonly property bool isHovered: root.hoveredIndex === navItem.itemIndex

        width: root.itemSize
        height: root.itemSize

        // Fun-shaped badge behind the icon
        MaterialShape {
            anchors.centerIn: parent
            implicitSize: Math.round(28 * Theming.paddingMultiplier)
            shape: navItem.shapePreset
            scale: navItem.active ? 1.0 : (navItem.isHovered ? 0.75 : 0.0)
            color: navItem.active ? Theming.primaryContainerOn : Theming.surfaceOn
            opacity: navItem.active ? 0.18 : (navItem.isHovered ? 0.08 : 0.0)

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        // Destination icon
        MatusIcon {
            anchors.centerIn: parent
            text: navItem.iconName
            color: navItem.active ? Theming.primaryContainerOn : (navItem.isHovered ? Theming.surfaceOn : Theming.surfaceVariantOn)
            font.pixelSize: Theming.iconSizeLg

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }
}

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Bar

Item {
    id: root

    readonly property int iconSize: Theming.iconSizeLg
    readonly property bool materialLook: MatusConfig.bar.widgets.powerMenu.style === "material"
    readonly property bool selfChrome: root.materialLook
    readonly property bool powerMenuActive: MatusOverlays.powerMenuActive
    readonly property int padH: Math.round(4 * Theming.paddingMultiplier)
    // Rebound per-section by MatusBarSection on load
    property string groupStyle: MatusConfig.bar.groupStyle
    property color groupOnColor: Theming.surfaceOn
    property int orientation: 0
    property real slotStartRadius: orientation === BarGeometry.Orientation.Vertical ? width / 2 : height / 2
    property real slotEndRadius: orientation === BarGeometry.Orientation.Vertical ? width / 2 : height / 2

    implicitWidth: materialView.visible ? materialView.width : simpleView.implicitWidth
    implicitHeight: materialView.visible ? materialView.height : simpleView.implicitHeight
    width: implicitWidth
    height: implicitHeight

    // Simple look: bare glyph on the group slot, slot ripple on press.
    MouseArea {
        id: simpleView

        readonly property int padH: root.padH
        readonly property bool isPillMode: root.groupStyle === "pills"

        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: visible
        visible: !root.materialLook
        implicitWidth: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : (isPillMode ? Theming.barPillHeight : root.iconSize + padH * 2)
        implicitHeight: root.orientation === BarGeometry.Orientation.Vertical ? (isPillMode ? Theming.barPillHeight : root.iconSize + padH * 2) : Theming.barPillHeight
        width: implicitWidth
        height: implicitHeight

        onPressed: function (mouse) {
            ripple.triggerRipple(mouse.x, mouse.y)
        }
        onClicked: MatusOverlays.requestOverlay("powerMenu")

        MatusSlotRipple {
            id: ripple

            anchors.fill: parent
            vertical: root.orientation === BarGeometry.Orientation.Vertical
            slotStartRadius: root.slotStartRadius
            slotEndRadius: root.slotEndRadius
        }

        MatusIcon {
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "power_settings_new"
            color: root.groupOnColor
            font.pixelSize: root.iconSize
        }
    }

    // Material look: circle chip with cookie button inside
    Item {
        id: materialView

        readonly property bool grouped: root.groupStyle === "segmented"
        readonly property int chipSize: Math.round(MatusConfig.bar.iconButtonSize * Theming.paddingMultiplier)
        readonly property color chipColor: root.powerMenuActive ? Theming.primaryContainer : Theming.primary
        readonly property color cookieColor: root.powerMenuActive ? Theming.primaryContainerOn : Theming.primaryOn
        readonly property color iconTint: grouped ? Theming.primary : chipColor

        visible: root.materialLook
        enabled: visible
        width: root.orientation === BarGeometry.Orientation.Vertical ? (grouped ? Theming.barPillHeight : chipSize) : chipSize
        height: root.orientation === BarGeometry.Orientation.Vertical ? chipSize : (grouped ? Theming.barPillHeight : chipSize)

        // Circle chip
        Rectangle {
            anchors.centerIn: parent
            width: parent.chipSize
            height: width
            radius: width / 2
            visible: !parent.grouped
            color: parent.chipColor

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        // Cookie button riding the chip
        MatusIconButton {
            id: cookieButton

            anchors.centerIn: parent
            active: root.powerMenuActive
            iconName: ""
            buttonSize: Math.round(materialView.chipSize * 0.80 / 2) * 2
            iconSize: Theming.fontSizeNormal
            restShape: MaterialShape.Shape.Cookie9Sided
            morphShape: MaterialShape.Shape.Clover4Leaf
            engage: MatusIconButton.Engage.Leap
            leapOnActiveHover: false
            flat: materialView.grouped
            bgColor: materialView.cookieColor
            hoverColor: materialView.cookieColor
            rippleColor: materialView.chipColor
            topLeftRadius: root.slotStartRadius
            bottomLeftRadius: root.orientation === BarGeometry.Orientation.Vertical ? root.slotEndRadius : root.slotStartRadius
            topRightRadius: root.orientation === BarGeometry.Orientation.Vertical ? root.slotStartRadius : root.slotEndRadius
            bottomRightRadius: root.slotEndRadius
            width: root.orientation === BarGeometry.Orientation.Vertical ? (materialView.grouped ? Theming.barPillHeight : buttonSize) : buttonSize
            height: root.orientation === BarGeometry.Orientation.Vertical ? buttonSize : (materialView.grouped ? Theming.barPillHeight : buttonSize)
            onClicked: MatusOverlays.requestOverlay("powerMenu")

            // Glyph knocked out in the chip color, centered on the cookie
            MatusIcon {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "power_settings_new"
                color: materialView.iconTint
                font.pixelSize: Math.round(materialView.chipSize * 0.46 / 2) * 2
                z: 2
            }
        }
    }
}

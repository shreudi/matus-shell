import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Bar

Item {
    id: root

    readonly property int iconSize: Theming.iconSizeLg
    readonly property bool materialLook: MatusConfig.bar.widgets.powerMenu.style === "material"
    readonly property bool selfChrome: root.materialLook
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
        readonly property color iconTint: Theming.primary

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
            color: Theming.primary
        }

        // Cookie button riding the chip
        MatusIconButton {
            id: cookieButton

            anchors.centerIn: parent
            iconName: ""
            buttonSize: Math.round(materialView.chipSize * 0.68)
            iconSize: Theming.fontSizeNormal
            restShape: MaterialShape.Shape.Cookie9Sided
            morphShape: MaterialShape.Shape.Clover4Leaf
            engage: MatusIconButton.Engage.Leap
            flat: materialView.grouped
            bgColor: Theming.primaryOn
            hoverColor: Theming.primaryOn
            rippleColor: Theming.primary
            topLeftRadius: root.slotStartRadius
            bottomLeftRadius: root.orientation === BarGeometry.Orientation.Vertical ? root.slotEndRadius : root.slotStartRadius
            topRightRadius: root.orientation === BarGeometry.Orientation.Vertical ? root.slotStartRadius : root.slotEndRadius
            bottomRightRadius: root.slotEndRadius
            width: root.orientation === BarGeometry.Orientation.Vertical ? (materialView.grouped ? Theming.barPillHeight : buttonSize) : (buttonSize + materialView.padH * 2)
            height: root.orientation === BarGeometry.Orientation.Vertical ? (buttonSize + materialView.padH * 2) : (materialView.grouped ? Theming.barPillHeight : buttonSize)
            onClicked: MatusOverlays.requestOverlay("powerMenu")
        }

        // Glyph knocked out in the chip color, centered on the cookie
        MatusIcon {
            anchors.centerIn: cookieButton
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "power_settings_new"
            color: materialView.iconTint
            font.pixelSize: Math.round(materialView.chipSize * 0.45)
            z: 1
        }
    }
}

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Modules.Bar

// Icon-only bar widget extending MatusIconButton with bar chrome presets.
MatusIconButton {
    id: root

    property string groupStyle: MatusConfig.bar.groupStyle
    property color groupColor: Theming.resolveBarGroupColor(MatusConfig.bar.groupColor)
    property color groupOnColor: Theming.surfaceOn
    readonly property bool grouped: groupStyle === "segmented"
    readonly property bool ungrouped: groupStyle === "none"
    property string widgetId: ""
    readonly property bool isSimple: root.widgetId === "" ? MatusConfig.bar.iconStyle === "simple" : MatusConfig.iconWidgetStyle(root.widgetId) === "simple"
    readonly property bool selfChrome: true
    property real slotStartRadius: orientation === BarGeometry.Orientation.Vertical ? width / 2 : height / 2
    property real slotEndRadius: orientation === BarGeometry.Orientation.Vertical ? width / 2 : height / 2
    property int orientation: 0

    active: true
    buttonSize: Math.round(MatusConfig.bar.iconButtonSize * Theming.paddingMultiplier)
    iconSize: Theming.iconSize
    restShape: root.isSimple ? MaterialShape.Shape.Circle : MaterialShape.Shape.Cookie9Sided
    morphShape: root.isSimple ? MaterialShape.Shape.Circle : MaterialShape.Shape.Cookie9Sided
    engage: root.isSimple ? MatusIconButton.Engage.Morph : MatusIconButton.Engage.Leap
    leapOnActiveHover: !root.isSimple

    // In segmented mode, or simple style with none grouping, no background shape is drawn
    flat: root.grouped || (root.isSimple && root.ungrouped)
    topLeftRadius: root.slotStartRadius
    bottomLeftRadius: root.orientation === BarGeometry.Orientation.Vertical ? root.slotEndRadius : root.slotStartRadius
    topRightRadius: root.orientation === BarGeometry.Orientation.Vertical ? root.slotStartRadius : root.slotEndRadius
    bottomRightRadius: root.slotEndRadius
    bgColor: root.isSimple ? root.groupColor : (root.active ? Theming.primary : Theming.withAlpha(Theming.primary, 0.15))
    iconColor: root.isSimple ? root.groupOnColor : (root.active && !root.flat ? Theming.primaryOn : Theming.primary)
    hoverColor: root.isSimple ? Theming.mix(root.groupOnColor, root.groupColor, Theming.opacityHover) : Theming.primary
    hoverIconColor: root.isSimple ? root.groupOnColor : Theming.primaryOn
    rippleColor: root.isSimple ? root.groupOnColor : (root.flat ? Theming.primary : (root.active ? Theming.primaryOn : Theming.primary))
    width: root.orientation === BarGeometry.Orientation.Vertical ? (root.grouped ? Theming.barPillHeight : buttonSize) : buttonSize
    implicitWidth: width
    height: root.orientation === BarGeometry.Orientation.Vertical ? buttonSize : (root.grouped ? Theming.barPillHeight : buttonSize)
    implicitHeight: height
}

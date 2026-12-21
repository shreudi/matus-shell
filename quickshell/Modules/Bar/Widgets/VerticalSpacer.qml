import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Modules.Bar

Item {
    id: root

    // Pure separator — never draws background group chrome in any bar mode
    readonly property bool noChrome: true
    property string groupStyle: MatusConfig.bar.groupStyle
    readonly property int padH: Math.round(4 * Theming.paddingMultiplier)
    property int orientation: 0

    implicitWidth: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : 1 + padH * 2
    implicitHeight: root.orientation === BarGeometry.Orientation.Vertical ? 1 + padH * 2 : Theming.barPillHeight
    width: implicitWidth
    height: implicitHeight

    Layout.fillHeight: root.orientation === BarGeometry.Orientation.Vertical

    Rectangle {
        anchors.centerIn: parent
        width: root.orientation === BarGeometry.Orientation.Vertical ? Math.round(0.5 * Theming.barPillHeight) : 1
        height: root.orientation === BarGeometry.Orientation.Vertical ? 1 : Math.round(0.5 * Theming.barPillHeight)
        color: root.groupStyle === "none" ? Theming.surfaceOn : Theming.outlineVariant
    }
}

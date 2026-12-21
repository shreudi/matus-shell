import QtQuick
import qs.Core
import qs.Modules.Bar

Item {
    id: root

    // Pure separator — never draws background group chrome in any bar mode
    readonly property bool noChrome: true
    property string groupStyle: MatusConfig.bar.groupStyle

    readonly property real dotSize: Math.round(5 * Theming.paddingMultiplier)
    readonly property real padH: Math.round(4 * Theming.paddingMultiplier)
    property int orientation: 0

    implicitWidth: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : dotSize + padH * 2
    implicitHeight: root.orientation === BarGeometry.Orientation.Vertical ? dotSize + padH * 2 : Theming.barPillHeight
    width: implicitWidth
    height: implicitHeight

    Rectangle {
        anchors.centerIn: parent
        width: root.dotSize
        height: root.dotSize
        radius: root.dotSize / 2
        color: root.groupStyle === "none" ? Theming.surfaceOn : Theming.outlineVariant
    }
}

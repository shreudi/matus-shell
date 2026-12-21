pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Thin ring with an arrow that opens the tile's dialog sheet.
Item {
    id: arrow

    property real size: 30
    property color contentColor: Theming.surfaceOn
    property bool hasMenu: false
    property bool editMode: false

    readonly property bool hovered: arrowHover.hovered && !arrow.editMode

    signal clicked

    width: size
    height: width
    visible: arrow.hasMenu
    enabled: !arrow.editMode

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Theming.transparentize(arrow.contentColor, 0.88)
        opacity: arrow.hovered ? 1 : 0

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: 1
        border.color: Theming.transparentize(arrow.contentColor, 0.45)
    }

    MatusIcon {
        anchors.centerIn: parent
        text: "arrow_outward"
        font.pixelSize: Math.round(arrow.size * (16 / 30) * Theming.fontMultiplier)
        color: arrow.contentColor
    }

    HoverHandler {
        id: arrowHover

        enabled: !arrow.editMode
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        id: arrowArea

        anchors.fill: parent
        enabled: !arrow.editMode
        cursorShape: Qt.PointingHandCursor
        onClicked: arrow.clicked()
    }
}

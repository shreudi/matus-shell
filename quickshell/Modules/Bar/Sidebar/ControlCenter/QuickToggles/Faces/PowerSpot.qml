pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations

// Hover target on the icon that switches the toggle without opening the dialog sheet.
Item {
    id: spot

    property real size: 40
    property color ink: Theming.surfaceOn
    property bool editMode: false
    property bool available: true

    readonly property bool hovered: spotHover.hovered && !spot.editMode

    signal clicked

    width: size
    height: size

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Theming.transparentize(spot.ink, spotArea.pressed ? 0.7 : 0.82)
        opacity: spot.hovered ? 1 : 0

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    HoverHandler {
        id: spotHover

        enabled: !spot.editMode
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        id: spotArea

        anchors.fill: parent
        enabled: !spot.editMode && spot.available
        cursorShape: Qt.PointingHandCursor
        onClicked: spot.clicked()
    }
}

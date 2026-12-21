pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Visual

// Trailing device-row action icon; safe inside DeviceListRow (row MouseArea sits at z: -1).
MatusIcon {
    id: root

    // Rows on primaryContainer pass primaryContainerOn; others keep muted default.
    property color restColor: Theming.surfaceVariantOn

    signal clicked

    color: actionArea.containsMouse ? Theming.error : root.restColor
    font.pixelSize: Theming.iconSizeSm
    Layout.alignment: Qt.AlignVCenter

    MouseArea {
        id: actionArea

        anchors.fill: parent
        anchors.margins: -Theming.spacingSm
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: function (mouse) {
            mouse.accepted = true
            root.clicked()
        }
    }
}

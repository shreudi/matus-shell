pragma ComponentBehavior: Bound

import QtQuick
import qs.Core

Item {
    id: root

    property bool isOpen: false

    LyricsView {
        anchors.fill: parent
        anchors.leftMargin: Theming.panelPaddingSm
        anchors.rightMargin: Theming.panelPaddingSm
        anchors.topMargin: Theming.spacingXs
        anchors.bottomMargin: Theming.spacingXs
    }
}

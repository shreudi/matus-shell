pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Modules.Hub

// Row of rounded widget marks inside Bar illustrator previews.
Row {
    id: root

    property int marks: 3
    property real markWidth: Math.round(16 * Theming.paddingMultiplier)
    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    spacing: Math.round(6 * Theming.spacingMultiplier)

    Repeater {
        model: root.marks

        delegate: Rectangle {
            width: root.markWidth
            height: Math.round(4 * Theming.paddingMultiplier)
            radius: height / 2
            color: root.effTone.acc
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core

RowLayout {
    id: root

    property bool isOpen: false
    property var bar: null
    readonly property int progressWidth: progressCol.implicitWidth
    readonly property int toolsWidth: Math.round(480 * Theming.paddingMultiplier)
    readonly property int totalHeight: Math.max(toolsCol.implicitHeight, progressCol.implicitHeight)

    implicitWidth: progressWidth + Theming.spacingMd + toolsWidth
    implicitHeight: totalHeight
    spacing: Theming.spacingMd

    ClockTools {
        id: toolsCol

        Layout.preferredWidth: root.toolsWidth
        Layout.preferredHeight: root.totalHeight
        Layout.fillHeight: true
        isOpen: root.isOpen
        bar: root.bar
    }

    ClockProgress {
        id: progressCol

        Layout.preferredWidth: root.progressWidth
        Layout.preferredHeight: root.totalHeight
        Layout.fillHeight: true
        isOpen: root.isOpen
        bar: root.bar
    }
}

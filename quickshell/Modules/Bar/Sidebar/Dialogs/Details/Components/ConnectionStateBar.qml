import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

Rectangle {
    id: root

    property bool isError: false
    property string statusText: ""
    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property color _statusColor: root.isError ? Theming.error : (root.effTone ? root.effTone.acc : Theming.primary)

    visible: statusText !== ""
    anchors.bottom: parent.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.margins: Theming.spacingMd
    height: statusRow.implicitHeight + Theming.spacingMd
    radius: Theming.radius
    color: root.effTone ? root.effTone.pill : Theming.surfaceContainerHighest
    opacity: visible ? 1 : 0
    z: 1

    // Status message layout
    RowLayout {
        id: statusRow

        anchors.centerIn: parent
        spacing: Theming.spacing

        MatusIcon {
            text: root.isError ? "error" : "check_circle"
            color: root._statusColor
            font.pixelSize: Theming.iconSize
            Layout.alignment: Qt.AlignVCenter
        }

        MatusText {
            text: root.statusText
            color: root._statusColor
            size: Theming.fontSizeSmall
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: 2
        }
    }

    Behavior on opacity {
        MatusAnim {
            type: MatusAnim.DefaultEffects
        }
    }
}

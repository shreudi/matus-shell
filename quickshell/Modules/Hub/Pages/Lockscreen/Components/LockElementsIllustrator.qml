pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Rows
import qs.Modules.Hub
import qs.Modules.Hub.Components
import qs.Modules.Lockscreen.Components as LockUI
import qs.Modules.Hub.Pages.Lockscreen.Components

// Live preview of the lockscreen password field over the blurred wallpaper
MatusConnectedRect {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    readonly property int _transparency: MatusConfig.configLoaded ? MatusConfig.lockscreen.elementTransparency : 88

    implicitWidth: parent ? parent.width : 0
    implicitHeight: mainCol.implicitHeight + Math.round(36 * Theming.paddingMultiplier)
    Layout.fillWidth: true

    ColumnLayout {
        id: mainCol

        anchors.fill: parent
        anchors.leftMargin: Math.round(14 * Theming.paddingMultiplier)
        anchors.rightMargin: Math.round(14 * Theming.paddingMultiplier)
        anchors.topMargin: Math.round(16 * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round(16 * Theming.paddingMultiplier)
        spacing: Math.round(12 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "lock"
            title: "Element transparency preview"
            subtitle: "Element transparency (" + root._transparency + "%)"
            tone: root.effTone
        }

        // Miniature lockscreen stage
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(140 * Theming.paddingMultiplier)

            LockWallStage {
                anchors.fill: parent
            }

            // Real password field, empty state
            LockUI.LockPasswordField {
                anchors.centerIn: parent
                buffer: ""
            }
        }
    }
}

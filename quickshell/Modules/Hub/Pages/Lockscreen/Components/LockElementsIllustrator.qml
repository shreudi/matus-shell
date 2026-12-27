pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Modules.Hub.Components
import qs.Modules.Lockscreen.Components as LockUI
import qs.Modules.Hub.Pages.Lockscreen.Components

// Live preview of the lockscreen password field over the blurred wallpaper
HubIllustratorCard {
    id: root

    readonly property int _transparency: MatusConfig.configLoaded ? MatusConfig.lockscreen.elementTransparency : 88

    implicitWidth: parent ? parent.width : 0
    Layout.fillWidth: true
    icon: "lock"
    title: "Element transparency preview"
    subtitle: "Element transparency (" + root._transparency + "%)"
    contentSpacing: Math.round(12 * Theming.spacingMultiplier)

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

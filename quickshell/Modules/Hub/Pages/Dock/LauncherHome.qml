pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Dock.Components

HubPageBase {
    id: root

    title: "Launcher"

    // Launcher look & style picker
    HubSectionHeader {
        first: true
        text: "Launcher Look"
    }

    LauncherLookIllustrator {
        onModeSelected: function (mode) {
            MatusConfig.launcher.mode = mode
            MatusLogger.log("Set", "Launcher mode: " + mode)
        }
        onStyleSelected: function (style) {
            MatusConfig.launcher.style = style
            MatusLogger.log("Set", "Launcher style: " + style)
        }
    }
}

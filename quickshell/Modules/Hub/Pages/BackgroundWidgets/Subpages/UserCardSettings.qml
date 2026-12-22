pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.BackgroundWidgets.Components

// User card settings — shared preset for every size variant.
HubPageBase {
    id: root

    title: "User Card Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "User Card"
    }

    WidgetStyleRow {
        configNode: MatusConfig.backgroundWidgets.usercard
        logLabel: "Usercard preset"
    }
}

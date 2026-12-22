pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.BackgroundWidgets.Components

// Notes settings — shared preset for every size variant.
HubPageBase {
    id: root

    title: "Sticky Notes Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Sticky Notes"
    }

    WidgetStyleRow {
        configNode: MatusConfig.backgroundWidgets.notes
        logLabel: "Notes preset"
    }
}

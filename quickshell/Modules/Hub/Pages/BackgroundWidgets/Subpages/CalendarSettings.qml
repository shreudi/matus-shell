pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.BackgroundWidgets.Components

// Calendar settings — shared preset for every size variant.
HubPageBase {
    id: root

    title: "Calendar Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Calendar"
    }

    WidgetStyleRow {
        configNode: MatusConfig.backgroundWidgets.calendar
        logLabel: "Calendar preset"
    }
}

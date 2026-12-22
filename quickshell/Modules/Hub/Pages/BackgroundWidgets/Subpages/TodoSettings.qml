pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.BackgroundWidgets.Components

// Todo settings — shared preset for every size variant.
HubPageBase {
    id: root

    title: "Todo Checklist Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "To-Do Checklist"
    }

    WidgetStyleRow {
        configNode: MatusConfig.backgroundWidgets.todo
        logLabel: "Todo preset"
    }
}

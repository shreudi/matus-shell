pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    readonly property bool isVertical: MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right"

    title: "Dashboard"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Appearance"
    }

    MatusToggleRow {
        iconName: "segment"
        title: "Show navigation tab"
        subtitle: MatusConfig.bar.dashboard.showNav ? "Dashboard popout shows the vertical rail on the right" : "Hidden; reach views from the Home cards"
        checked: MatusConfig.bar.dashboard.showNav
        active: MatusConfig.bar.dashboard.showNav
        configKey: "bar.dashboard.showNav"
    }

    MatusConnectedRow {
        visible: root.isVertical
        interactive: false
        iconName: "page_header"
        title: "Dashboard style"
        active: true
        subtitle: MatusConfig.bar.dashboard.mode === "connected" ? "Connected to the top screen edge" : "Floating top-edge panel"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Float", "Connected"]
                currentIndex: MatusConfig.bar.dashboard.mode === "connected" ? 1 : 0
                onSelected: function (index) {
                    const mode = index === 1 ? "connected" : "float"
                    MatusConfig.bar.dashboard.mode = mode
                    MatusLogger.log("Set", "Dashboard mode: " + mode)
                }
            }
        ]
    }
}

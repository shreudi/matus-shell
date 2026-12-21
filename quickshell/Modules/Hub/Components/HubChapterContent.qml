pragma ComponentBehavior: Bound

import QtQuick
import qs.Modules.Hub

// Right-hand content area hosting the incubated chapter page stack
Item {
    id: root

    required property HubState hubState
    readonly property alias currentItem: pagesHost.currentItem

    HubPages {
        id: pagesHost

        anchors.fill: parent
        hubState: root.hubState
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Services
import qs.Modules.Bar.Popout.Dashboard.Components

Item {
    id: root

    property bool isOpen: false
    property bool cavaRetained: false

    function syncCavaRetain() {
        if (isOpen && !root.cavaRetained) {
            root.cavaRetained = true
            MatusCavaService.retain()
        } else if (!isOpen && root.cavaRetained) {
            root.cavaRetained = false
            MatusCavaService.release()
        }
    }

    onIsOpenChanged: root.syncCavaRetain()

    Component.onCompleted: root.syncCavaRetain()

    Component.onDestruction: {
        if (root.cavaRetained)
            MatusCavaService.release()
    }

    VinylDisc {
        anchors.fill: parent
        isOpen: root.isOpen
        player: MatusMprisService.activePlayer
    }
}

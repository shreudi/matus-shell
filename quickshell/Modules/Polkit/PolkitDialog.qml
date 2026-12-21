pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services

Item {
    id: root

    LazyLoader {
        id: polkitLoader

        active: false

        PolkitDialogContent {}
    }

    Connections {
        function onAuthWindowVisibleChanged() {
            if (polkitLoader.item && !polkitLoader.item.authWindowVisible)
                polkitLoader.active = false
        }

        target: polkitLoader.item
    }

    Connections {
        function onAuthenticationRequestStarted() {
            // Fall back to floating window when island polkit add-on is inactive
            const bar = MatusOverlays.barContent
            const isDynamicIslandActive = bar ? bar.geometry.isDynamicIslandActive : false
            if (!isDynamicIslandActive || !MatusConfig.bar.island.polkit)
                polkitLoader.active = true
        }

        target: MatusPolkitService.agent
    }
}

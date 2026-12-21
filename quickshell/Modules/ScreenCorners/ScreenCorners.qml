pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core

Item {
    id: root

    LazyLoader {
        // Wait for config load before checking screenCornerMode (0 = disabled)
        activeAsync: MatusConfig.configLoaded && MatusConfig.appearance.screenCornerMode > 0

        ScreenCornersContent {}
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core

Item {
    id: root

    LazyLoader {
        // Wait for config load before checking screenCorners.mode ("off" = disabled)
        activeAsync: MatusConfig.configLoaded && MatusConfig.appearance.screenCorners.mode !== "off"

        ScreenCornersContent {}
    }
}

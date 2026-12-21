pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services

Item {
    id: root

    LazyLoader {
        // Only load if wallpaper enabled in config and service is enabled
        activeAsync: MatusConfig.configLoaded && MatusConfig.wallpaper.enabled && MatusWallpaperService.enabled

        WallpaperContent {}
    }

    // Compositor frost for delegated wallpapers (QML frost can't capture walld's surface).
    // Own loader: LazyLoader holds exactly one child component.
    LazyLoader {
        activeAsync: MatusConfig.configLoaded && MatusConfig.wallpaper.enabled && MatusWallpaperService.enabled

        WalldScrim {}
    }
}

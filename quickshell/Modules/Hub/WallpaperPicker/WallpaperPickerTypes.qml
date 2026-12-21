pragma ComponentBehavior: Bound

import QtQuick

// Shared enum definitions for the Wallpaper Picker views and controls.
QtObject {
    id: root

    enum Provider {
        Local,
        WallpaperEngine,
        Wallhaven
    }

    enum WeMode {
        Installed,
        Workshop
    }
}

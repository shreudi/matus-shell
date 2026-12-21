import QtQuick
import qs.Core
import qs.Modules.Bar.Components

MatusBarIconWidget {
    widgetId: "wallpaperToggle"
    iconName: "wallpaper"
    onClicked: MatusOverlays.requestOverlay("hub", "toggleWallpaperPicker")
}

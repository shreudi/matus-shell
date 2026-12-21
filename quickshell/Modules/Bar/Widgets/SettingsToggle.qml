import QtQuick
import qs.Core
import qs.Modules.Bar.Components

MatusBarIconWidget {
    id: root

    widgetId: "settingsToggle"
    iconName: "settings"
    onClicked: MatusOverlays.requestOverlay("hub")
}

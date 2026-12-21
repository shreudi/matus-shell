import QtQuick
import qs.Core
import qs.Modules.Bar.Components

MatusBarIconWidget {
    id: root

    widgetId: "notes"
    iconName: "edit_note"
    onClicked: MatusOverlays.requestOverlay("dashboard", "toggleWithView", ["notes", root])
}

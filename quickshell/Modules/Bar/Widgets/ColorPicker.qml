import QtQuick
import qs.Core
import qs.Modules.Bar.Components

MatusBarIconWidget {
    widgetId: "colorPicker"
    iconName: "colorize"
    onClicked: MatusOverlays.pickColor()
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Components.Visual

// Text OSD pill shared by OsdPanelWindow and DynamicIsland.
Rectangle {
    id: root

    property string iconName: ""
    property string text: ""
    property bool showIcon: true
    property bool showText: true
    property bool chromeEnabled: true

    readonly property real _paddingHorizontal: Math.round(18 * Theming.paddingMultiplier)

    implicitWidth: contentRow.implicitWidth + root._paddingHorizontal * 2
    implicitHeight: Theming.barHeight
    radius: height / 2
    color: root.chromeEnabled && !Theming.liquidGlassActive ? Theming.shellSurface : "transparent"
    border.width: root.chromeEnabled && !Theming.liquidGlassActive ? Theming.shellBorderWidth : 0
    border.color: Theming.shellBorderColor

    MatusLiquidGlass {
        anchors.fill: parent
        visible: root.chromeEnabled && Theming.liquidGlassActive
        radius: root.radius
        screenX: (screenWidth - width) / 2
        screenY: {
            const win = root.QsWindow?.window
            if (!win)
                return root.y
            if (win.anchors?.bottom && !win.anchors?.top)
                return Math.max(0, screenHeight - (win.margins?.bottom ?? 0) - win.height + root.y)
            return (win.margins?.top ?? 0) + root.y
        }
    }

    Row {
        id: contentRow

        anchors.centerIn: parent
        spacing: Theming.spacing

        MatusIcon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.showIcon && root.iconName !== ""
            text: root.iconName
            color: Theming.primary
            font.pixelSize: Theming.iconSizeLg
        }

        MatusText {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.showText && root.text !== ""
            text: root.text
            color: Theming.surfaceOn
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.DemiBold
        }
    }
}

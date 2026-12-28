pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Sliders
import qs.Components.Visual

// Progress OSD pill shared by OsdPanelWindow and DynamicIsland.
Rectangle {
    id: root

    property string iconName: ""
    property real value: 0
    property string label: ""
    property bool showIcon: true
    property bool showLabel: true
    property bool chromeEnabled: true

    implicitWidth: Math.round(360 * Theming.paddingMultiplier)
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

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theming.spacingLg
        anchors.rightMargin: Theming.spacingLg
        spacing: Theming.spacingSm

        MatusIcon {
            Layout.alignment: Qt.AlignVCenter
            Layout.rightMargin: Theming.spacingXs
            visible: root.showIcon && root.iconName !== ""
            text: root.iconName
            color: Theming.surfaceOn
            font.pixelSize: Theming.iconSizeXl
        }

        MatusSlider {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            value: root.value
            variant: MatusSlider.Variant.XXS
            leftPadding: 0
            rightPadding: 0
            topPadding: 0
            bottomPadding: 0
        }

        MatusText {
            Layout.alignment: Qt.AlignVCenter
            Layout.minimumWidth: Math.round(35 * Theming.fontMultiplier)
            visible: root.showLabel && root.label !== ""
            text: root.label
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.DemiBold
            color: Theming.surfaceOn
            horizontalAlignment: Text.AlignRight
        }
    }
}

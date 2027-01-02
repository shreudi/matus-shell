import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Bar

MouseArea {
    id: root

    property var trayItemData: null
    property int orientation: 0
    readonly property bool popupOpen: MatusOverlays.systemTrayPopup && MatusOverlays.systemTrayPopup.isOpen && MatusOverlays.systemTrayPopup.anchorWidget === root
    readonly property real stateOpacity: root.containsPress ? Theming.opacityPress : (root.containsMouse || root.popupOpen) ? Theming.opacityHover : 0

    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    implicitWidth: Theming.barPillHeight
    implicitHeight: Theming.barPillHeight
    width: implicitWidth
    height: implicitHeight
    onClicked: function (mouse) {
        ripple.triggerRipple(mouse.x, mouse.y)
        if (!trayItemData)
            return
        if (mouse.button === Qt.LeftButton) {
            if (trayItemData.onlyMenu && trayItemData.hasMenu)
                MatusOverlays.requestOverlay("systemTray", "toggle", [root, trayItemData])
            else
                trayItemData.activate()
        } else if (mouse.button === Qt.RightButton) {
            if (trayItemData.hasMenu)
                MatusOverlays.requestOverlay("systemTray", "toggle", [root, trayItemData])
        } else if (mouse.button === Qt.MiddleButton) {
            trayItemData.secondaryActivate()
        }
    }
    onWheel: function (wheel) {
        if (!trayItemData)
            return
        var horizontal = Math.abs(wheel.angleDelta.x) > Math.abs(wheel.angleDelta.y)
        trayItemData.scroll(horizontal ? wheel.angleDelta.x : wheel.angleDelta.y, horizontal)
    }

    Rectangle {
        id: bgHighlight

        anchors.fill: parent
        radius: height / 2
        color: Theming.withAlpha(Theming.primary, root.stateOpacity)
        visible: root.stateOpacity > 0

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    MatusRipple {
        id: ripple

        anchors.fill: parent
        cornerRadius: bgHighlight.radius
        rippleColor: Theming.primary
    }

    IconImage {
        anchors.centerIn: parent
        width: Theming.iconSizeMd
        height: Theming.iconSizeMd
        source: root.trayItemData ? root.trayItemData.icon : ""
        layer.enabled: MatusConfig.bar.widgets.tray.iconStyle !== "normal"

        // Colorization effect for monochrome or tinted icons
        layer.effect: MultiEffect {
            colorization: 0.9
            colorizationColor: Theming.primary
            saturation: MatusConfig.bar.widgets.tray.iconStyle === "mono" ? -1 : 0
            contrast: MatusConfig.bar.widgets.tray.iconStyle === "mono" ? 0.25 : 0
            brightness: MatusConfig.bar.widgets.tray.iconStyle === "mono" ? -0.25 : 0.15
        }
    }
}

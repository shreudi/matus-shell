pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Core
import qs.Components.Visual

FloatingWindow {
    id: root

    default property alias contentData: contentItem.data

    property color surfaceColor: Theming.surface
    property bool enableShadow: true
    readonly property bool isOpen: visible && !closeTimer.running

    signal closeRequested
    signal closeFinished

    function open() {
        closeTimer.stop()
        visible = true
    }

    function close() {
        if (!visible || closeTimer.running)
            return

        // Anchor active regular workspace before unmap (gotcha #12)
        const ws = Hyprland.focusedWorkspace
        if (ws && ws.id > 0 && !ws.name.startsWith("special:"))
            ws.activate()

        closeTimer.restart()
    }

    function toggle() {
        isOpen ? close() : open()
    }

    color: "transparent"
    surfaceFormat.opaque: false

    onCloseRequested: close()
    onClosed: {
        closeTimer.stop()
        visible = false
        closeFinished()
    }

    // Delay unmap so async Hyprland ws.activate commits first
    Timer {
        id: closeTimer

        interval: 50
        onTriggered: {
            root.visible = false
            root.closeFinished()
        }
    }

    // Background + shadow (group-opacity FBO when translucent; bypassed in Liquid Glass mode)
    Item {
        id: bgGroup

        anchors.fill: parent
        opacity: Theming.liquidGlassActive ? 1.0 : Theming.shellSurfaceOpacity
        layer.enabled: root.visible && root.enableShadow && !Theming.liquidGlassActive && Theming.shellSurfaceOpacity < 0.999

        Rectangle {
            id: bgRect

            anchors.fill: parent
            color: Theming.liquidGlassActive ? "transparent" : root.surfaceColor

            // Square surface: Hyprland decoration:rounding owns window corners
            MatusShellShadow {
                active: root.enableShadow
            }

            MatusLiquidGlass {
                anchors.fill: parent
                visible: Theming.liquidGlassActive
                radius: 0
                screenX: (screenWidth - width) / 2
                screenY: (screenHeight - height) / 2
            }
        }
    }

    // Crisp border painted outside the group-opacity FBO
    Rectangle {
        z: 1
        anchors.fill: parent
        visible: Theming.shellBorderEnabled && !Theming.liquidGlassActive
        color: "transparent"
        border.width: Theming.shellBorderWidth
        border.color: Theming.shellBorderColor
    }

    Item {
        id: contentItem

        anchors.fill: parent

        // Hover sink to reset pointer velocity tracker under a stationary cursor (gotchas §14)
        MouseArea {
            anchors.fill: parent
            z: 0
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
        }
    }
}

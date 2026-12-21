pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Core

// Per-screen right-click desktop menu host. Destroyed on close.
Variants {
    id: root

    model: Quickshell.screens

    LazyLoader {
        id: menuLoader

        required property var modelData

        readonly property string screenName: modelData ? modelData.name : ""
        readonly property bool wanted: MatusEditMode.desktopMenuOpen && MatusEditMode.desktopMenuScreen === menuLoader.screenName

        active: menuLoader.wanted

        PanelWindow {
            id: menuWindow

            screen: menuLoader.modelData
            color: "transparent"
            visible: menuLoader.wanted
            Component.onCompleted: {
                if (visible) {
                    dismissGuard._armed = true
                    menuCard.beginEnter()
                }
            }
            onVisibleChanged: {
                if (!visible)
                    return
                dismissGuard._armed = true
                menuCard.beginEnter()
            }
            WlrLayershell.namespace: "matushell:desktopmenu"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: menuWindow.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // Re-arm and replay entrance if reopened mid-close on the same screen
            Connections {
                function onDesktopMenuClosingChanged() {
                    if (!MatusEditMode.desktopMenuClosing && MatusEditMode.desktopMenuOpen && menuLoader.screenName === MatusEditMode.desktopMenuScreen) {
                        dismissGuard._armed = true
                        menuCard.beginEnter()
                    }
                }

                target: MatusEditMode
            }

            // Base hover sink — keeps the delivery agent's hoveredLeafItemFound
            // true when non-hoverable card areas sit under the cursor (gotchas §14).
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                hoverEnabled: true
            }

            // Click anywhere outside the card dismisses.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onPressed: MatusEditMode.closeDesktopMenu()
            }

            // The menu opens corner-under-pointer, so the row it opened on is
            // already beneath the cursor: swallow the first click until the
            // pointer has actually travelled somewhere.
            MouseArea {
                id: dismissGuard

                readonly property real _moveThreshold: Math.round(6 * Theming.paddingMultiplier)

                property bool _armed: true

                anchors.fill: parent
                z: 100
                enabled: menuWindow.visible && dismissGuard._armed
                hoverEnabled: menuWindow.visible && dismissGuard._armed
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onPositionChanged: mouse => {
                    if (Math.abs(mouse.x - MatusEditMode.desktopMenuX) <= dismissGuard._moveThreshold && Math.abs(mouse.y - MatusEditMode.desktopMenuY) <= dismissGuard._moveThreshold)
                        return
                    dismissGuard._armed = false
                }
                onPressed: mouse => {
                    if (Math.abs(mouse.x - MatusEditMode.desktopMenuX) > dismissGuard._moveThreshold || Math.abs(mouse.y - MatusEditMode.desktopMenuY) > dismissGuard._moveThreshold) {
                        dismissGuard._armed = false
                        mouse.accepted = false
                        return
                    }
                    MatusEditMode.closeDesktopMenu()
                }
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        event.accepted = true
                        MatusEditMode.closeDesktopMenu()
                    }
                }
            }

            DesktopMenuCard {
                id: menuCard

                readonly property real _edgePad: Theming.spacingLg

                canEditDesktop: Quickshell.screens.length === 0 || menuLoader.modelData === Quickshell.screens[0]
                closing: MatusEditMode.desktopMenuClosing
                x: menuWindow.width > 0 ? Math.min(Math.max(MatusEditMode.desktopMenuX, _edgePad), Math.max(_edgePad, menuWindow.width - menuCard.width - _edgePad)) : MatusEditMode.desktopMenuX
                y: menuWindow.height > 0 ? Math.min(Math.max(MatusEditMode.desktopMenuY, _edgePad), Math.max(_edgePad, menuWindow.height - menuCard.height - _edgePad)) : MatusEditMode.desktopMenuY
                onExitFinished: MatusEditMode.finishDesktopMenuClose()
            }
        }
    }
}

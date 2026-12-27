pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Overlays
import qs.Components.Visual

Item {
    id: root

    property var bar: null
    property alias isOpen: overlay.isOpen

    readonly property int cellSize: Math.round(110 * Theming.paddingMultiplier)
    readonly property int gridColumns: 3
    readonly property int gridSpacing: Theming.spacing
    readonly property int menuWidth: gridColumns * cellSize + (gridColumns - 1) * gridSpacing + Theming.spacingXl * 2
    readonly property int menuHeight: hintRow.implicitHeight + Theming.spacingLg + 2 * cellSize + gridSpacing + Theming.spacingXl * 2

    property string holdAction: ""
    property real holdProgress: 0
    property string keyboardActiveAction: ""
    readonly property int holdDurationMs: 1000

    property string pendingAction: ""

    signal closeFinished

    function open() {
        MatusLogger.log("PM", "Opening power menu")
        pendingAction = ""
        overlay.open()
        holdAction = ""
        holdProgress = 0
    }

    function close() {
        cancelHold()
        MatusLogger.log("PM", "Closing power menu")
        overlay.close()
    }

    function toggle() {
        overlay.toggle()
    }

    // Defers MatusSessionService.run until close finishes so lockscreen doesn't capture the menu.
    function executeAction(action) {
        holdAction = ""
        holdProgress = 0
        keyboardActiveAction = ""
        root.pendingAction = action
        overlay.close()
    }

    function startHold(action) {
        if (!MatusSessionService.needsConfirm(action)) {
            executeAction(action)
            return
        }
        holdAction = action
        holdProgress = 0
        holdTimer.start()
    }

    function cancelHold() {
        holdTimer.stop()
        holdAction = ""
        holdProgress = 0
    }

    function completeHold() {
        if (holdProgress < 1) {
            cancelHold()
            return
        }
        const action = holdAction
        holdTimer.stop()
        holdAction = ""
        holdProgress = 0
        executeAction(action)
    }

    function handleKeyAction(key) {
        switch (key) {
        case Qt.Key_P:
            keyboardActiveAction = "poweroff"
            startHold("poweroff")
            break
        case Qt.Key_R:
            keyboardActiveAction = "reboot"
            startHold("reboot")
            break
        case Qt.Key_S:
            keyboardActiveAction = "suspend"
            startHold("suspend")
            break
        case Qt.Key_H:
            keyboardActiveAction = "hibernate"
            startHold("hibernate")
            break
        case Qt.Key_L:
            keyboardActiveAction = "lock"
            startHold("lock")
            break
        case Qt.Key_X:
            keyboardActiveAction = "logout"
            startHold("logout")
            break
        }
    }

    onIsOpenChanged: {
        MatusOverlays.powerMenuActive = isOpen
        MatusSoundService.playPanel(isOpen)
    }

    Component.onDestruction: MatusOverlays.powerMenuActive = false

    Timer {
        id: holdTimer

        interval: 16
        repeat: true
        onTriggered: {
            root.holdProgress = Math.min(1, root.holdProgress + (interval / root.holdDurationMs))
            if (root.holdProgress >= 1) {
                stop()
                root.completeHold()
            }
        }
    }

    MatusCenteredModal {
        id: overlay

        bar: root.bar
        windowNamespace: "matushell:powermenu"
        modalWidth: root.menuWidth
        modalHeight: root.menuHeight
        onCloseRequested: root.close()
        onCloseFinished: {
            if (root.pendingAction !== "") {
                const action = root.pendingAction
                root.pendingAction = ""
                Qt.callLater(function () {
                    MatusSessionService.run(action)
                })
            }
            root.closeFinished()
        }

        Item {
            id: contentContainer

            anchors.fill: parent
            focus: true
            Keys.onPressed: function (event) {
                if (event.isAutoRepeat) {
                    event.accepted = true
                    return
                }
                if (event.key === Qt.Key_Escape) {
                    root.close()
                    event.accepted = true
                    return
                }
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    event.accepted = true
                    return
                }
                root.handleKeyAction(event.key)
                event.accepted = true
            }
            Keys.onReleased: function (event) {
                if (event.isAutoRepeat) {
                    event.accepted = true
                    return
                }
                if (event.key === Qt.Key_P || event.key === Qt.Key_R || event.key === Qt.Key_S || event.key === Qt.Key_H || event.key === Qt.Key_L || event.key === Qt.Key_X) {
                    root.keyboardActiveAction = ""
                    root.cancelHold()
                    event.accepted = true
                }
            }

            Grid {
                id: actionGrid

                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.topMargin: Theming.spacingXl
                columns: root.gridColumns
                columnSpacing: root.gridSpacing
                rowSpacing: root.gridSpacing

                Repeater {
                    model: ["reboot", "poweroff", "logout", "hibernate", "suspend", "lock"]

                    delegate: Rectangle {
                        id: cell

                        required property string modelData
                        readonly property var actionData: MatusSessionService.actionData(modelData)
                        readonly property bool isHolding: root.holdAction === modelData && root.holdProgress > 0
                        readonly property bool showWarning: modelData === "poweroff" || modelData === "reboot" || modelData === "logout"
                        readonly property bool isActive: (root.isOpen && cellMouse.containsMouse) || root.keyboardActiveAction === modelData
                        readonly property color textColor: {
                            if (showWarning && (isActive || isHolding))
                                return Theming.error

                            if (isActive || isHolding)
                                return Theming.primary

                            return Theming.surfaceOn
                        }

                        width: root.cellSize
                        height: root.cellSize
                        radius: Theming.radius
                        color: {
                            if (cellMouse.containsPress || root.keyboardActiveAction === modelData)
                                return cell.showWarning ? Theming.withAlpha(Theming.error, Theming.opacityPress) : Theming.withAlpha(Theming.primary, Theming.opacityPress)

                            if (cell.isActive)
                                return cell.showWarning ? Theming.withAlpha(Theming.error, Theming.opacityHover) : Theming.withAlpha(Theming.primary, Theming.opacityHover)

                            return Theming.withAlpha(Theming.surfaceVariant, 0.08)
                        }

                        ClippingRectangle {
                            anchors.fill: parent
                            radius: cell.radius
                            color: "transparent"
                            visible: cell.isHolding

                            Rectangle {
                                anchors.fill: parent
                                color: cell.showWarning ? Theming.withAlpha(Theming.error, 0.12) : Theming.withAlpha(Theming.primary, 0.12)
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: parent.width * root.holdProgress
                                color: {
                                    if (cell.showWarning)
                                        return Theming.withAlpha(Theming.error, 0.25)

                                    return Theming.withAlpha(Theming.primary, 0.25)
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: Theming.spacingSm

                            MatusIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: cell.actionData.icon
                                color: cell.textColor
                                font.pixelSize: Theming.iconSizeLg

                                Behavior on color {
                                    MatusColorAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }
                            }

                            MatusText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: cell.actionData.label
                                color: cell.textColor
                                size: Theming.fontSizeSmallie

                                Behavior on color {
                                    MatusColorAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.round(20 * Theming.fontMultiplier)
                                height: Math.round(16 * Theming.fontMultiplier)
                                radius: Theming.radiusTrack
                                color: Theming.withAlpha(Theming.surfaceOn, 0.1)

                                MatusText {
                                    anchors.centerIn: parent
                                    text: cell.actionData.key
                                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                                    size: Theming.fontSizeSmallie
                                }
                            }
                        }

                        MouseArea {
                            id: cellMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPressed: root.startHold(cell.modelData)
                            onReleased: root.cancelHold()
                            onCanceled: root.cancelHold()
                        }
                    }
                }
            }

            Row {
                id: hintRow

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theming.spacingLg
                spacing: Theming.spacingSm
                opacity: root.holdProgress > 0 ? 1 : Theming.opacityHint

                MatusIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "touch_app"
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    font.pixelSize: Theming.fontSizeSmallie
                }

                MatusText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        if (root.holdProgress > 0)
                            return "Hold to confirm..."

                        return "Hold destructive actions to confirm"
                    }
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    size: Theming.fontSizeSmallie
                }

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }
    }
}

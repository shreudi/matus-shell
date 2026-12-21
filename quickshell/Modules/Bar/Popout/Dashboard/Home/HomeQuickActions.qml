pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

ColumnLayout {
    id: root

    property bool isOpen: false
    readonly property string notifIcon: MatusNotificationService.dndEnabled ? "notifications_off" : (MatusNotificationService.unreadCount > 0 ? "notifications_active" : "notifications")

    signal batteryClicked
    signal notificationsClicked
    signal notesClicked

    function resetEntrance() {
        batAnim.reset()
        notifAnim.reset()
        notesAnim.reset()
    }

    function startEntrance() {
        batAnim.start()
        notifAnim.start()
        notesAnim.start()
    }

    spacing: Theming.spacingSm

    onIsOpenChanged: {
        if (!isOpen)
            return
        resetEntrance()
        Qt.callLater(startEntrance)
    }

    Component.onCompleted: {
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    // Battery quick action
    ShapeCard {
        id: batShape

        readonly property bool isCharging: MatusBatteryService.isCharging
        readonly property bool isLow: MatusBatteryService.isPresent && MatusBatteryService.percentage <= 20

        Layout.fillWidth: true
        Layout.fillHeight: true

        restShape: MaterialShape.Shape.Pill
        morphShape: MaterialShape.Shape.Cookie6Sided
        shapeTint: !MatusBatteryService.isPresent ? Theming.primaryContainer : (isCharging ? Theming.tertiaryContainer : (isLow ? Theming.errorContainer : Theming.primaryContainer))
        shapeOnTint: !MatusBatteryService.isPresent ? Theming.primaryContainerOn : (isCharging ? Theming.tertiaryContainerOn : (isLow ? Theming.errorContainerOn : Theming.primaryContainerOn))

        onCardClicked: root.batteryClicked()

        MatusIcon {
            anchors.centerIn: parent
            text: MatusBatteryService.levelGlyph
            color: batShape.shapeOnTint
            font.pixelSize: Theming.iconSizeXl
            fill: 1.0

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        PopAnim {
            id: batAnim

            target: batShape
            delayBase: 260
        }
    }

    // Notifications quick action
    ShapeCard {
        id: notifShape

        readonly property int unread: MatusNotificationService.notificationCount
        readonly property bool hasUnread: unread > 0

        Layout.fillWidth: true
        Layout.fillHeight: true

        restShape: MaterialShape.Shape.Clover4Leaf
        morphShape: MaterialShape.Shape.Sunny
        shapeTint: Theming.primary
        shapeOnTint: Theming.primaryOn

        onCardClicked: root.notificationsClicked()

        MatusIcon {
            anchors.centerIn: parent
            text: root.notifIcon
            color: notifShape.shapeOnTint
            font.pixelSize: Theming.iconSizeXl
            fill: 1.0

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        PopAnim {
            id: notifAnim

            target: notifShape
            delayBase: 300
        }
    }

    // Notes quick action
    ShapeCard {
        id: notesShape

        Layout.fillWidth: true
        Layout.fillHeight: true

        restShape: MaterialShape.Shape.Gem
        morphShape: MaterialShape.Shape.Flower
        shapeTint: Theming.primaryContainer
        shapeOnTint: Theming.primaryContainerOn

        onCardClicked: root.notesClicked()

        MatusIcon {
            anchors.centerIn: parent
            text: "edit_note"
            color: notesShape.shapeOnTint
            font.pixelSize: Theming.iconSizeXXl
            fill: 1.0

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        PopAnim {
            id: notesAnim

            target: notesShape
            delayBase: 340
        }
    }

    component ShapeCard: Item {
        id: card

        default property alias contentData: glyphHolder.data
        property int restShape: MaterialShape.Shape.Circle
        property int morphShape: MaterialShape.Shape.Circle
        property color shapeTint: Theming.primaryContainer
        property color shapeOnTint: Theming.primaryContainerOn
        property bool nudgeOnHover: true
        property real hoverScale: 1.02
        property real pressScale: 0.97
        property real nudgeY: Math.round(-1 * Theming.paddingMultiplier)
        // Spring leap state
        property real leapRotation: 0
        property bool springSettled: true
        readonly property bool isHovered: cardMa.containsMouse

        // Underdamped spring constants
        readonly property real stiffness: 160
        readonly property real dampingRatio: 0.99
        readonly property real visibilityThreshold: 0.005
        readonly property real leapStartAngle: -20
        readonly property real springWn: Math.sqrt(stiffness)
        readonly property real springWd: springWn * Math.sqrt(1 - dampingRatio * dampingRatio)
        readonly property real springZa: dampingRatio * springWn
        readonly property real springR: springZa / springWd
        readonly property real springDuration: Math.log(visibilityThreshold * Math.sqrt(1 - dampingRatio * dampingRatio)) / (-springZa)

        signal cardClicked

        function triggerLeap() {
            if (!card.springSettled)
                return
            card.leapRotation = card.leapStartAngle
            card.springSettled = false
            springClock.restart()
        }

        implicitWidth: Math.round(58 * Theming.paddingMultiplier)
        implicitHeight: Math.round(54 * Theming.paddingMultiplier)

        onIsHoveredChanged: {
            if (card.isHovered)
                card.triggerLeap()
        }

        ElapsedTimer {
            id: springClock
        }

        FrameAnimation {
            running: !card.springSettled
            onTriggered: {
                const t = springClock.elapsed()
                if (t >= card.springDuration) {
                    card.leapRotation = 0
                    card.springSettled = true
                    return
                }
                const decay = Math.exp(-card.springZa * t)
                const pos = 1 - decay * (Math.cos(card.springWd * t) + card.springR * Math.sin(card.springWd * t))
                card.leapRotation = card.leapStartAngle * (1 - pos)
            }
        }

        Item {
            id: cardVisual

            anchors.fill: parent
            scale: card.nudgeOnHover ? (cardMa.containsPress ? card.pressScale : (card.isHovered ? card.hoverScale : 1.0)) : 1.0
            transformOrigin: Item.Center

            transform: Translate {
                y: card.nudgeOnHover ? (cardMa.containsPress ? Math.round(0.8 * Theming.paddingMultiplier) : (card.isHovered ? card.nudgeY : 0)) : 0

                Behavior on y {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }
            }

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            MaterialShape {
                id: shapeItem

                anchors.fill: parent
                shape: card.isHovered ? card.morphShape : card.restShape
                color: card.shapeTint
                rotation: card.leapRotation
                transformOrigin: Item.Center

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // Counter-rotating container: keeps child icons perfectly upright
            // while shapeItem rotates and morphs
            Item {
                id: glyphHolder

                anchors.fill: parent
                transformOrigin: Item.Center

                transform: Rotation {
                    origin.x: glyphHolder.width / 2
                    origin.y: glyphHolder.height / 2
                    angle: -shapeItem.rotation
                }
            }

            MatusRipple {
                id: cardRipple

                anchors.fill: parent
                cornerRadius: parent.width / 2
                rippleColor: Theming.withAlpha(card.shapeOnTint, 0.2)
            }
        }

        MouseArea {
            id: cardMa

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => cardRipple.triggerRipple(mouse.x, mouse.y)
            onClicked: card.cardClicked()
        }
    }
}

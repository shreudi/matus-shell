pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Single calendar day cell with today highlight and faded out-of-month state
MaterialShape {
    id: root

    property string day
    // 1 = today, 0 = in-month, -1 = out-of-month filler
    property int todayState: 0
    property real cellSize: 0
    property bool isOpen: false
    readonly property bool isFaded: todayState === -1
    readonly property bool isToday: todayState === 1
    readonly property real stateOpacity: ma.containsPress ? Theming.opacityPress : ma.containsMouse ? Theming.opacityHover : 0

    signal clicked

    onIsOpenChanged: {
        if (isOpen && isToday) {
            todayPop.reset()
            Qt.callLater(todayPop.start)
        }
    }

    // Safety net in case construction happens while already open
    Component.onCompleted: {
        if (isOpen && isToday)
            Qt.callLater(todayPop.start)
    }

    implicitWidth: cellSize
    implicitHeight: cellSize
    shape: MaterialShape.Shape.Cookie9Sided
    color: isToday ? Theming.primary : Theming.withAlpha(Theming.primary, isFaded ? 0 : stateOpacity)

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    MatusRipple {
        id: dayRipple

        anchors.fill: parent
        cornerRadius: width / 2
        visible: !root.isFaded && !root.isToday
    }

    MatusText {
        anchors.fill: parent
        horizontalAlignment: Text.AlignHCenter
        text: root.day
        color: root.isToday ? Theming.primaryOn : root.isFaded ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint) : Theming.surfaceOn
        size: root.isToday ? Theming.fontSizeSmall : Theming.fontSizeNormal
        weight: root.isToday ? MatusText.Weight.DemiBold : MatusText.Weight.Medium
        renderType: Text.NativeRendering

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    MouseArea {
        id: ma

        anchors.fill: parent
        hoverEnabled: true
        enabled: !root.isFaded
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => dayRipple.triggerRipple(mouse.x, mouse.y)
        onClicked: root.clicked()
    }

    PopAnim {
        id: todayPop

        target: root
        delayBase: 260
    }
}

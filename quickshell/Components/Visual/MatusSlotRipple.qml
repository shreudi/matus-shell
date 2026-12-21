import QtQuick

// Slot ripple for bar widgets
MatusRipple {
    id: root

    property bool vertical: false
    property real slotStartRadius: height / 2
    property real slotEndRadius: height / 2

    topLeftRadius: root.slotStartRadius
    bottomLeftRadius: root.vertical ? root.slotEndRadius : root.slotStartRadius
    topRightRadius: root.vertical ? root.slotStartRadius : root.slotEndRadius
    bottomRightRadius: root.slotEndRadius
}

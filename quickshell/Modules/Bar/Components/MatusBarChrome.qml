import QtQuick
import qs.Core
import qs.Components.Visual

// Shared bar chrome: background, hover/press state layer, and ripple.
Item {
    id: root

    property color bgColor: Theming.barGroupColor
    property bool hovered: false
    property bool pressed: false
    property real radius: Theming.radiusPill
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    // Widgets that draw no ripple today (weather, monitor) opt out entirely.
    property bool rippleEnabled: true

    readonly property color stateColor: Theming.withAlpha(Theming.surfaceOn, root.pressed ? Theming.opacityPress : root.hovered ? Theming.opacityHover : 0)

    function triggerRipple(x, y) {
        ripple.triggerRipple(x, y)
    }

    Rectangle {
        anchors.fill: parent
        color: root.bgColor
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
    }

    Rectangle {
        anchors.fill: parent
        color: root.stateColor
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius

        Behavior on color {
            MatusBarColorAnimation {}
        }
    }

    MatusRipple {
        id: ripple

        visible: root.rippleEnabled
        anchors.fill: parent
        cornerRadius: root.radius
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
    }
}

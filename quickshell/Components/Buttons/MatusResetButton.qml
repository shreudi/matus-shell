import QtQuick
import qs.Core
import qs.Components.Animations

// Thin wrapper around MatusIconButton sized for settings reset use.
MatusIconButton {
    id: root

    property bool isModified: false
    // Kept for API compatibility — MatusIconButton always shows PointingHandCursor when visible.
    property bool showCursor: false

    iconName: "restart_alt"
    buttonSize: Math.round(Theming.iconCircleSize * 0.75)
    iconSize: Theming.fontSizeNormal
    active: false
    visible: root.isModified
    opacity: visible ? (hovered ? 1 : Theming.opacityHint) : 0

    Behavior on opacity {
        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }
}

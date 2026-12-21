import QtQuick
import qs.Core

// Rotating "sync" icon spinner for loading/scanning states.
MatusIcon {
    id: root

    property bool running: true
    property int speed: 1500

    text: "sync"
    color: Theming.surfaceVariantOn
    font.pixelSize: Theming.iconSize
    // always use qt rendering for scaling and rotation
    renderType: Text.QtRendering

    RotationAnimator on rotation {
        running: root.running && root.visible
        loops: Animation.Infinite
        from: 0
        to: 360
        duration: root.speed
    }
}

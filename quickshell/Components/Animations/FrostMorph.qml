import QtQuick
import QtQuick.Effects

// Blurs content mid-transition (progress 0→1) and disables the layer at settle.
Item {
    id: root

    // Transition clock: 1 = settled (sharp, layer off), 0 = fully frosted.
    property real progress: 1
    property int blurMax: 24

    // Layer gated to the transition window only
    layer.enabled: root.progress < 0.999
    layer.smooth: true
    layer.effect: MultiEffect {
        blurEnabled: true
        blurMax: root.blurMax
        blur: 1 - Math.max(0, Math.min(1, root.progress))
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations

// GPU alignment grid with major ticks and center crosshair reticle
Item {
    id: root

    property bool centerXActive: false
    property bool centerYActive: false
    property bool shown: true
    property real reveal: 1.0
    property real revealBand: MatusMotion.editRevealBand

    // Aspect-aware major cell counts so cells stay square and fit flush to all
    // edges (16x9 on 16:9, 16x10 on 16:10, 21x9/22x9 on 21:9, 12x9 on 4:3)
    readonly property int majorRows: {
        if (width <= 0 || height <= 0)
            return 9
        var aspect = width / height
        if (aspect >= 1.55 && aspect <= 1.68)
            return 10
        return 9
    }
    readonly property int majorCols: (width > 0 && height > 0) ? Math.max(2, Math.round(majorRows * width / height)) : 16
    readonly property int subDivs: 4

    property real _centerXAmount: centerXActive ? 1.0 : 0.0
    property real _centerYAmount: centerYActive ? 1.0 : 0.0

    opacity: root.shown ? 1.0 : 0.0
    visible: opacity > 0.001

    Behavior on opacity {
        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on _centerXAmount {
        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on _centerYAmount {
        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }

    // Single-pass grid + center crosshair shader
    ShaderEffect {
        property real widthPx: root.width
        property real heightPx: root.height
        property real majorCols: root.majorCols
        property real majorRows: root.majorRows
        property real subDivs: root.subDivs
        property real reveal: root.reveal
        property real revealBand: root.revealBand
        property real centerXActive: root._centerXAmount
        property real centerYActive: root._centerYAmount
        property vector4d lineCol: Qt.vector4d(Theming.outlineVariant.r, Theming.outlineVariant.g, Theming.outlineVariant.b, 0.14)
        property vector4d majorCol: Qt.vector4d(Theming.primary.r, Theming.primary.g, Theming.primary.b, 0.28)
        property vector4d centerCol: Qt.vector4d(Theming.primary.r, Theming.primary.g, Theming.primary.b, 0.92)

        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../../../../Shaders/qsb/grid.frag.qsb")
        blending: true
    }
}

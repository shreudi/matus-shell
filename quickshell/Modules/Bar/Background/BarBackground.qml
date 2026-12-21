pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property var bar: null
    property var targetScreen: null
    property bool frameRingVisible: false
    // Popout motion descriptor ({ across, anchor, compress }) shared with field feeders.
    property var popoutMotion: null

    readonly property bool hasBar: {
        if (!bar)
            return false

        if (!bar.screen)
            return true

        return bar.screen === targetScreen
    }
    readonly property bool isFloatFree: bar && bar.geometry.isFloatFree
    readonly property bool isFloatIsolated: bar && bar.geometry.isFloatIsolated
    readonly property bool isHugging: bar && bar.geometry.isHugging
    // Blob-field descriptors and deformation outputs consumed by ShellBackgrounds.
    readonly property var fieldFeed: ({
            shapes: floatBarBg.shape ? barFieldShapes.shapes.concat([floatBarBg.shape]) : barFieldShapes.shapes,
            dent: barFieldShapes.dent,
            deforms: ({
                    barLeft: barFieldShapes.leftDeformMatrix,
                    barMiddle: barFieldShapes.middleDeformMatrix,
                    barRight: barFieldShapes.rightDeformMatrix
                })
        })

    anchors.fill: parent

    // Float free mode: centered floating capsule.
    BarFloatPill {
        id: floatBarBg

        active: root.hasBar && root.isFloatFree
        bar: root.bar
    }

    // Isolated float mode: independent floating islands for left, middle, right sections.
    BarFloatIsolated {
        id: isolatedBarBg

        visible: root.hasBar && root.isFloatIsolated
        bar: root.bar
    }

    // Hugging mode: bar hugs the frame ring.
    BarHugging {
        id: huggingBarBg

        visible: root.hasBar && root.isHugging && !root.frameRingVisible
        bar: root.bar
    }

    // Blob-field feeder: waterdrop + connected-isolated silhouettes
    BarFieldShapes {
        id: barFieldShapes

        bar: root.bar
        hasBar: root.hasBar
        frameActive: root.frameRingVisible
        popoutMotion: root.popoutMotion
    }
}

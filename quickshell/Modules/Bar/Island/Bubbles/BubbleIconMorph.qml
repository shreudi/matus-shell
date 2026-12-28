pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Icon wrapper that pops out and springs back in whenever its glyph changes.
Item {
    id: root

    property string iconName: ""
    property color iconColor: Theming.surfaceOn
    property int iconSize: Theming.iconSize
    property int iconFill: 0

    property string _displayedIcon: root.iconName

    implicitWidth: root.iconSize
    implicitHeight: root.iconSize
    width: implicitWidth
    height: implicitHeight

    onIconNameChanged: {
        if (!MatusOverlays.shellReady || !root.visible) {
            root._displayedIcon = root.iconName
            return
        }
        if (root.iconName === root._displayedIcon)
            return
        swapAnim.restart()
    }

    onVisibleChanged: {
        if (!root.visible && swapAnim.running) {
            swapAnim.stop()
            glyph.scale = 1.0
            glyph.opacity = 1.0
            root._displayedIcon = root.iconName
        }
    }

    MatusIcon {
        id: glyph

        anchors.centerIn: parent
        text: root._displayedIcon
        fill: root.iconFill
        font.pixelSize: root.iconSize
        color: root.iconColor

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    SequentialAnimation {
        id: swapAnim

        ParallelAnimation {
            MatusAnim {
                target: glyph
                property: "scale"
                to: 0.45
                type: MatusAnim.FastEffects
            }

            MatusAnim {
                target: glyph
                property: "opacity"
                to: 0
                type: MatusAnim.FastEffects
            }
        }

        ScriptAction {
            script: root._displayedIcon = root.iconName
        }

        ParallelAnimation {
            MatusAnim {
                target: glyph
                property: "scale"
                to: 1.0
                type: MatusAnim.FastSpatial
            }

            MatusAnim {
                target: glyph
                property: "opacity"
                to: 1.0
                type: MatusAnim.FastEffects
            }
        }
    }
}

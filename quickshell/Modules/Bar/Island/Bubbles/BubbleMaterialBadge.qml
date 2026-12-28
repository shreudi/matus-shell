pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes

// Outer accent circle + inner scalloped shape used by Material-style island bubbles.
Item {
    id: root

    property real diameter: Theming.islandHeight
    property color outerColor: Theming.primary
    property color innerColor: Theming.primaryContainer
    property int innerShape: MaterialShape.Shape.Cookie9Sided
    property bool spinning: false
    property real innerRotation: 0

    readonly property real _outerSize: Math.max(Math.round(20 * Theming.paddingMultiplier), root.diameter - Math.round(4 * Theming.paddingMultiplier))
    readonly property real _innerSize: Math.max(Math.round(14 * Theming.paddingMultiplier), root._outerSize - Math.round(5 * Theming.paddingMultiplier))

    width: root._outerSize
    height: root._outerSize

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.outerColor

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        MaterialShape {
            anchors.centerIn: parent
            width: root._innerSize
            height: width
            shape: root.innerShape
            color: root.innerColor
            rotation: root.innerRotation

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Behavior on rotation {
                enabled: !root.spinning

                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            RotationAnimation on rotation {
                running: root.visible && root.spinning
                from: 0
                to: 360
                duration: MatusMotion.durationExtraLong4 * 4
                loops: Animation.Infinite
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Weather bubble: condition glyph, hover-expands to show temperature readout.
IslandBubble {
    id: root

    readonly property bool isViewOpen: root.island !== null && root.island.dashboardView === "weather"
    readonly property string tempText: MatusWeatherService.loading ? "..." : MatusWeatherService.temperature
    readonly property real outerBadgeSize: Math.max(20, root.diameter - Math.round(4 * Theming.paddingMultiplier))
    readonly property real innerBadgeSize: Math.max(14, root.outerBadgeSize - Math.round(5 * Theming.paddingMultiplier))
    readonly property color materialOuterColor: root.isViewOpen ? Theming.primaryContainer : Theming.primary
    readonly property color materialInnerColor: root.isViewOpen ? Theming.primaryContainerOn : Theming.primaryContainer
    readonly property color materialIconColor: root.isViewOpen ? Theming.primaryContainer : Theming.primary
    readonly property real tempWidth: tempPill.implicitWidth + Math.round((root.isMaterial ? 12 : 14) * Theming.paddingMultiplier)

    bubbleId: "bubble-weather"
    expanded: root.isHovered
    expandedWidth: root.diameter + root.tempWidth
    onClicked: {
        if (root.island)
            root.island.toggleWithView("weather")
    }

    Item {
        anchors.fill: parent
        clip: true
        z: 1

        transform: Matrix4x4 {
            matrix: root.deformMatrix
        }

        // Weather glyph pinned to the edge facing the island
        Item {
            width: root.diameter
            height: root.diameter
            x: root.isLeft ? (parent.width - width) : 0

            // Outer accent circle + inner scalloped container (morphs to spinning Clover4Leaf when weather view is open)
            Rectangle {
                anchors.centerIn: parent
                width: root.outerBadgeSize
                height: width
                radius: width / 2
                visible: root.isMaterial
                color: root.materialOuterColor

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                MaterialShape {
                    anchors.centerIn: parent
                    width: root.innerBadgeSize
                    height: width
                    shape: root.isViewOpen ? MaterialShape.Shape.Clover4Leaf : MaterialShape.Shape.Cookie9Sided
                    color: root.materialInnerColor

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }

                    RotationAnimation on rotation {
                        running: root.visible && root.isMaterial && root.isViewOpen
                        from: 0
                        to: 360
                        duration: MatusMotion.durationExtraLong4 * 4
                        loops: Animation.Infinite
                    }
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: MatusWeatherService.iconName
                fill: root.isMaterial ? 1 : 0
                font.pixelSize: root.isMaterial ? Theming.iconSizeSm : Theming.iconSize
                color: root.isMaterial ? root.materialIconColor : Theming.primary
            }
        }

        // Temperature readout (tonal pill in material style)
        Rectangle {
            id: tempPill

            readonly property real padH: root.isMaterial ? Math.round(8 * Theming.paddingMultiplier) : 0
            readonly property real pillHeight: Math.max(18, Math.round(root.diameter * 0.6))

            x: root.isLeft ? Math.round((root.isMaterial ? 8 : 10) * Theming.paddingMultiplier) : (root.diameter + Math.round(2 * Theming.paddingMultiplier))
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: tempLabel.implicitWidth + padH * 2
            implicitHeight: root.isMaterial ? pillHeight : tempLabel.implicitHeight
            width: implicitWidth
            height: implicitHeight
            radius: height / 2
            color: root.isMaterial ? Theming.secondaryContainer : "transparent"
            opacity: root.isExpanded ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusText {
                id: tempLabel

                anchors.centerIn: parent
                text: root.tempText
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.Medium
                color: root.isMaterial ? Theming.secondaryContainerOn : Theming.surfaceOn
            }
        }
    }
}

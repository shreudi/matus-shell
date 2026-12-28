pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// Weather bubble: condition glyph, hover-expands to show temperature readout.
IslandBubble {
    id: root

    readonly property string tempText: MatusWeatherService.loading ? "..." : MatusWeatherService.temperature
    readonly property real tempWidth: tempLabel.implicitWidth + Math.round(14 * Theming.paddingMultiplier)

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

            MatusIcon {
                anchors.centerIn: parent
                text: MatusWeatherService.iconName
                font.pixelSize: Theming.iconSize
                color: Theming.primary
            }
        }

        MatusText {
            id: tempLabel

            x: root.isLeft ? Math.round(10 * Theming.paddingMultiplier) : (root.diameter + Math.round(2 * Theming.paddingMultiplier))
            anchors.verticalCenter: parent.verticalCenter
            text: root.tempText
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
            color: Theming.surfaceOn
            opacity: root.isExpanded ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Visual
import qs.Modules.Bar

Item {
    id: root

    property var bar: null

    readonly property int orientation: bar && bar.geometry ? bar.geometry.orientation : ((MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right") ? BarGeometry.Orientation.Vertical : BarGeometry.Orientation.Horizontal)
    readonly property real windowAlong: bar && bar.geometry ? (root.orientation === BarGeometry.Orientation.Vertical ? bar.geometry.windowHeight : bar.geometry.windowWidth) : 0
    readonly property real sideMargin: bar && bar.geometry ? (bar.geometry.frameInset + bar.geometry.sectionIslandSideMargin) : 0
    readonly property real leftAlongSize: bar ? bar.leftSectionAlongSize : 0
    readonly property real middleAlongSize: bar ? bar.middleSectionAlongSize : 0
    readonly property real rightAlongSize: bar ? bar.rightSectionAlongSize : 0
    readonly property var leftRect: bar && bar.geometry ? bar.geometry.project({
        alongPos: root.sideMargin,
        acrossPos: bar.geometry.startPos,
        alongSize: root.leftAlongSize,
        acrossSize: bar.geometry.thickness
    }) : Qt.rect(0, 0, 0, 0)
    readonly property var middleRect: bar && bar.geometry ? bar.geometry.project({
        alongPos: (root.windowAlong - root.middleAlongSize) / 2,
        acrossPos: bar.geometry.startPos,
        alongSize: root.middleAlongSize,
        acrossSize: bar.geometry.thickness
    }) : Qt.rect(0, 0, 0, 0)
    readonly property var rightRect: bar && bar.geometry ? bar.geometry.project({
        alongPos: root.windowAlong - root.rightAlongSize - root.sideMargin,
        acrossPos: bar.geometry.startPos,
        alongSize: root.rightAlongSize,
        acrossSize: bar.geometry.thickness
    }) : Qt.rect(0, 0, 0, 0)
    readonly property var offsetDelta: bar && bar.state ? bar.state.offsetDelta : Qt.rect(0, 0, 0, 0)
    readonly property var islandRects: [
        {
            rect: root.leftRect,
            visible: bar ? bar.hasLeftSection : false
        },
        {
            rect: root.middleRect,
            visible: bar ? bar.hasMiddleSection : false
        },
        {
            rect: root.rightRect,
            visible: bar ? bar.hasRightSection : false
        }
    ]

    anchors.fill: parent

    transform: Translate {
        x: root.offsetDelta.x
        y: root.offsetDelta.y
    }

    // Floating islands (left, middle, right sections)
    Repeater {
        model: root.islandRects

        Rectangle {
            id: islandCard

            required property var modelData

            visible: modelData.visible
            x: modelData.rect.x
            y: modelData.rect.y
            width: modelData.rect.width
            height: modelData.rect.height
            radius: MatusConfig.bar.floatRadius
            color: Theming.liquidGlassActive ? "transparent" : Theming.surface
            border.width: Theming.liquidGlassActive ? 0 : Theming.shellBorderWidth
            border.color: Theming.shellBorderLayerColor

            MatusShellShadow {}

            MatusLiquidGlass {
                anchors.fill: parent
                visible: Theming.liquidGlassActive
                radius: islandCard.radius
                screenX: islandCard.x + root.offsetDelta.x
                screenY: islandCard.y + root.offsetDelta.y
            }
        }
    }
}

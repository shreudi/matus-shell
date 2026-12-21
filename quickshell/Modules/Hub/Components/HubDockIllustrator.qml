pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Bottom integrated dock illustration with M3 shapes.
Item {
    id: root

    property var tone: null
    property real cardWidth: 0

    // Auto-calculates dock width based on card width (maintaining 280px minimum on default float dimension)
    readonly property real autoDockBodyWidth: {
        if (cardWidth <= 0)
            return Math.round(280 * Theming.paddingMultiplier)
        const baseProportion = Math.round(cardWidth * 0.50)
        const maxAllowed = cardWidth - 2 * (root.filletSize + Math.round(32 * Theming.paddingMultiplier))
        const target = Math.max(Math.round(280 * Theming.paddingMultiplier), baseProportion)
        return Math.min(maxAllowed, Math.min(Math.round(620 * Theming.paddingMultiplier), target))
    }

    readonly property real filletSize: Math.round(24 * Theming.radiusMultiplier)
    readonly property real dockHeight: Math.round(44 * Theming.paddingMultiplier)
    readonly property real dockRadius: Math.round(12 * Theming.radiusMultiplier)
    readonly property real squareSize: Math.round(20 * Theming.paddingMultiplier)
    readonly property real itemSpacing: Math.round(8 * Theming.spacingMultiplier)
    readonly property real sidePad: Math.round(10 * Theming.paddingMultiplier)

    // Dynamic app count for the middle section to fill target width with tight edge padding
    readonly property int numSquares: Math.max(5, Math.floor((autoDockBodyWidth - 2 * sidePad - Math.round(46 * Theming.paddingMultiplier) - 3 * itemSpacing) / (squareSize + itemSpacing)))
    readonly property int activeSquareIdx: Math.floor(root.numSquares / 2)
    readonly property real dockBodyWidth: itemsRow.implicitWidth + 2 * sidePad

    readonly property var effTone: root.tone ?? HubRegistry.cardTone("dock")
    readonly property color dockBgColor: effTone.row
    readonly property color activeColor: effTone.acc
    readonly property color edgeShapeColor: Theming.withAlpha(effTone.acc, 0.70)
    readonly property color tileColor: effTone.on
    readonly property color sepColor: effTone.on

    implicitWidth: root.dockBodyWidth + 2 * root.filletSize
    implicitHeight: root.dockHeight

    // Concave dock silhouette
    MatusConcavedRect {
        id: dockSilhouette

        anchors.fill: parent
        opacity: MatusConfig.appearance.layerTransparency
        color: root.dockBgColor
        bodyX: root.filletSize
        bodyY: 0
        bodyWidth: root.dockBodyWidth
        bodyHeight: root.dockHeight
        topLeftRadius: root.dockRadius
        topRightRadius: root.dockRadius
        fillets: root.filletSize <= 0 ? [] : [
            {
                "x": 0,
                "y": root.dockHeight - root.filletSize,
                "size": root.filletSize,
                "corner": MatusConcavedRect.CornerEnum.BottomRight
            },
            {
                "x": root.filletSize + root.dockBodyWidth,
                "y": root.dockHeight - root.filletSize,
                "size": root.filletSize,
                "corner": MatusConcavedRect.CornerEnum.BottomLeft
            }
        ]
    }

    // Centered Row of Dock Items (kept outside silhouette layer so icons stay crisp)
    Row {
        id: itemsRow

        anchors.centerIn: dockSilhouette
        spacing: root.itemSpacing

        // Left Edge Shape (launcher pin)
        MaterialShape {
            width: Math.round(22 * Theming.paddingMultiplier)
            height: width
            anchors.verticalCenter: parent.verticalCenter
            shape: MaterialShape.Shape.Cookie9Sided
            color: root.edgeShapeColor
        }

        // Divider: Left edge to middle section
        Rectangle {
            width: 1
            height: Math.round(16 * Theming.paddingMultiplier)
            anchors.verticalCenter: parent.verticalCenter
            color: root.sepColor
            opacity: 0.25
        }

        // Middle Section: Dynamic Square App Shapes
        Repeater {
            model: root.numSquares

            Rectangle {
                required property int index

                width: root.squareSize
                height: width
                anchors.verticalCenter: parent.verticalCenter
                radius: Math.round(5 * Theming.radiusMultiplier)
                color: index === root.activeSquareIdx ? root.activeColor : root.tileColor
                opacity: index === root.activeSquareIdx ? 0.95 : (index % 3 === 0 ? 0.26 : 0.18)
            }
        }

        // Divider: Middle section to right edge
        Rectangle {
            width: 1
            height: Math.round(16 * Theming.paddingMultiplier)
            anchors.verticalCenter: parent.verticalCenter
            color: root.sepColor
            opacity: 0.25
        }

        // Right Edge Shape (utility / action toggle)
        MaterialShape {
            width: Math.round(22 * Theming.paddingMultiplier)
            height: width
            anchors.verticalCenter: parent.verticalCenter
            shape: MaterialShape.Shape.Cookie9Sided
            color: root.edgeShapeColor
        }
    }
}

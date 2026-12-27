pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

// Six-column MaterialShape picker card built on HubIllustratorCard.
HubIllustratorCard {
    id: root

    property var shapes: []
    property string currentValue: ""
    readonly property string selectedLabel: {
        const items = root.shapes || []
        for (let i = 0; i < items.length; i++) {
            if (items[i].value === root.currentValue)
                return items[i].text
        }
        return items.length > 0 ? items[0].text : root.currentValue
    }

    signal selected(string value)

    icon: "shapes"
    title: "Shape"
    rightText: root.selectedLabel
    contentPadding: Math.round(12 * Theming.paddingMultiplier)
    contentSpacing: Math.round(10 * Theming.spacingMultiplier)
    Layout.fillWidth: true

    GridLayout {
        Layout.fillWidth: true
        columns: 6
        columnSpacing: Math.round(6 * Theming.paddingMultiplier)
        rowSpacing: Math.round(6 * Theming.paddingMultiplier)

        Repeater {
            model: root.shapes

            delegate: Item {
                id: shapeTile

                required property var modelData
                required property int index

                readonly property bool _selected: shapeTile.modelData.value === root.currentValue
                readonly property color _tileBg: shapeTile._selected ? (root.effTone ? root.effTone.acc : Theming.primary) : (root.effTone ? root.effTone.well : Theming.surfaceContainerHigh)
                readonly property color _tileFg: shapeTile._selected ? (root.effTone ? root.effTone.accOn : Theming.primaryOn) : (root.effTone ? root.effTone.on : Theming.surfaceOn)

                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(56 * Theming.paddingMultiplier)

                Rectangle {
                    anchors.fill: parent
                    radius: Theming.radiusSm
                    color: shapeTile._tileBg
                }

                // Rounded is a plain rect, not a MaterialShape name
                Rectangle {
                    visible: shapeTile.modelData.value === "Rounded"
                    anchors.centerIn: parent
                    width: Math.round(38 * Theming.paddingMultiplier)
                    height: width
                    radius: Math.round(10 * Theming.paddingMultiplier)
                    color: shapeTile._tileFg
                }

                MaterialShape {
                    visible: shapeTile.modelData.value !== "Rounded"
                    anchors.centerIn: parent
                    width: Math.round(38 * Theming.paddingMultiplier)
                    height: width
                    shapeString: shapeTile.modelData.value
                    color: shapeTile._tileFg
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Theming.radiusSm
                    color: tileArea.containsMouse ? Theming.withAlpha(shapeTile._tileFg, Theming.opacityHover) : "transparent"
                }

                MatusIcon {
                    visible: shapeTile._selected
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: Math.round(4 * Theming.paddingMultiplier)
                    text: "check"
                    font.pixelSize: Theming.iconSizeSm
                    color: shapeTile._tileFg
                }

                MouseArea {
                    id: tileArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected(shapeTile.modelData.value)
                }
            }
        }
    }
}

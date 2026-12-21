pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Rows
import qs.Components.Visual

// Shared swatch-palette picker
Column {
    id: root

    property var model: []
    property int columns: 0
    property string currentKey: ""
    property bool first: false
    property bool last: false
    // Marker for HubPageBase run membership: without it the grid breaks the
    // run and never receives auto first/last, leaving small corners.
    property bool connected: true
    property string iconName: ""
    property string title: ""
    property string subtitle: ""
    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property var _hubTone: effTone

    // Header only exists when titled; it then owns the group's first edge.
    readonly property bool hasHeader: title !== ""

    readonly property int effectiveColumns: columns > 0 ? columns : Math.max(1, model.length)
    readonly property int rowCount: Math.ceil(model.length / effectiveColumns)

    signal picked(string value)

    Layout.fillWidth: true
    width: parent ? parent.width : implicitWidth

    spacing: Math.round(2 * Theming.spacingMultiplier)

    MatusConnectedRow {
        tone: root.effTone
        visible: root.hasHeader
        first: root.first
        last: false
        interactive: false
        active: true
        iconName: root.iconName
        title: root.title
        subtitle: root.subtitle
    }

    MatusConnectedRect {
        tone: root.effTone
        implicitWidth: parent.width
        implicitHeight: Math.round((root.rowCount === 1 ? 110 : 125 * root.rowCount) * Theming.paddingMultiplier)
        first: root.first && !root.hasHeader
        last: root.last

        Grid {
            id: swatchGrid

            anchors.fill: parent
            anchors.margins: 10 * Theming.paddingMultiplier
            columns: root.effectiveColumns
            rowSpacing: 8 * Theming.spacingMultiplier
            columnSpacing: 8 * Theming.spacingMultiplier

            Repeater {
                model: root.model

                delegate: GridTile {
                    id: swatchTile

                    required property var modelData
                    readonly property bool itemDisabled: modelData.disabled === true

                    tone: root.effTone
                    width: (swatchGrid.width - (root.effectiveColumns - 1) * swatchGrid.columnSpacing) / root.effectiveColumns
                    height: (swatchGrid.height - (Math.max(1, root.rowCount) - 1) * swatchGrid.rowSpacing) / Math.max(1, root.rowCount)
                    active: modelData.value === root.currentKey
                    enabled: !swatchTile.itemDisabled
                    clickEnabled: !swatchTile.itemDisabled
                    opacity: swatchTile.itemDisabled ? Theming.opacityDisabled : 1.0
                    onClicked: {
                        if (!swatchTile.itemDisabled)
                            root.picked(modelData.value)
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: Theming.spacingSm

                        MatusColorSwatch {
                            anchors.horizontalCenter: parent.horizontalCenter
                            colors: swatchTile.modelData.colors
                        }

                        MatusText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: swatchTile.modelData.text
                            color: root.effTone ? (swatchTile.active ? root.effTone.accOn : root.effTone.on) : (swatchTile.active ? Theming.primaryOn : Theming.surfaceOn)
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.Medium
                        }
                    }
                }
            }
        }
    }
}

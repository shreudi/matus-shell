pragma ComponentBehavior: Bound

import "../groupstyles.js" as GroupStyles
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Components.Rows
import qs.Modules.Hub
import qs.Modules.Bar.Components
import qs.Modules.Hub.Components

MatusConnectedRect {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    // Effective per-section styles — unified sections share the master style.
    readonly property string _leftStyle: MatusConfig.bar.unifyGroupStyle ? MatusConfig.bar.groupStyle : MatusConfig.bar.leftGroupStyle
    readonly property string _middleStyle: MatusConfig.bar.unifyGroupStyle ? MatusConfig.bar.groupStyle : MatusConfig.bar.middleGroupStyle
    readonly property string _rightStyle: MatusConfig.bar.unifyGroupStyle ? MatusConfig.bar.groupStyle : MatusConfig.bar.rightGroupStyle

    signal styleSelected(string style)

    Layout.fillWidth: true
    implicitHeight: Math.round(360 * Theming.paddingMultiplier)
    color: root.effTone.row

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "widgets"
            title: "Group style"
            subtitle: MatusConfig.bar.unifyGroupStyle ? GroupStyles.subtitle(root._leftStyle) : "Mixed styles across sections"
            tone: root.effTone
        }

        // Group chrome preview rendered with the real MatusBarGroup slots, so
        // seam radii and chrome rules can never drift from the actual bar.
        ClippingRectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: Math.round(160 * Theming.paddingMultiplier)
            radius: Math.round(12 * Theming.radiusMultiplier)
            color: root.effTone.bg

            Row {
                anchors.centerIn: parent
                spacing: Math.round(24 * Theming.spacingMultiplier)

                GroupRow {
                    kind: "left"
                    groupStyle: root._leftStyle
                    colorRole: MatusConfig.bar.unifyGroupColors ? MatusConfig.bar.groupColor : MatusConfig.bar.leftGroupColor
                }

                GroupRow {
                    kind: "middle"
                    groupStyle: root._middleStyle
                    colorRole: MatusConfig.bar.unifyGroupColors ? MatusConfig.bar.groupColor : MatusConfig.bar.middleGroupColor
                }

                GroupRow {
                    kind: "right"
                    groupStyle: root._rightStyle
                    colorRole: MatusConfig.bar.unifyGroupColors ? MatusConfig.bar.groupColor : MatusConfig.bar.rightGroupColor
                }
            }
        }

        HubOptionGrid {
            Layout.fillWidth: true
            tone: root.effTone
            columns: 3
            tileHeight: Math.round(76 * Theming.paddingMultiplier)
            currentValue: MatusConfig.bar.groupStyle
            model: [
                {
                    "label": "Pills",
                    "value": "pills",
                    "icon": "crop_3_2"
                },
                {
                    "label": "Segmented",
                    "value": "segmented",
                    "icon": "view_column"
                },
                {
                    "label": "None",
                    "value": "none",
                    "icon": "block"
                }
            ]
            onSelected: function (value) {
                root.styleSelected(value)
            }
        }
    }

    // One bar section preview: circle and pill slots in the section's style.
    component GroupRow: Item {
        id: groupRow

        property string kind: "left"
        property string groupStyle: "pills"
        property string colorRole: "surfaceContainer"

        // Left: circle · pill, middle: pill · circle · pill, right: pill · circle
        // — circles sit on the outer edges so the row mirrors around the middle
        readonly property var _slots: kind === "left" ? [
            {
                "circle": true
            },
            {
                "width": 56
            }
        ] : kind === "middle" ? [
            {
                "width": 48
            },
            {
                "circle": true
            },
            {
                "width": 48
            }
        ] : [
            {
                "width": 56
            },
            {
                "circle": true
            }
        ]

        readonly property real _zoom: 2

        width: slotRow.width
        height: slotRow.height

        Row {
            id: slotRow

            // Matches MatusBarSection.groupSpacing: configured gaps for
            // pills/none, near-touching 2px seam for segmented
            spacing: Math.round((groupRow.groupStyle === "segmented" ? 2 : groupRow.groupStyle === "pills" ? MatusConfig.bar.groupPillSpacing : MatusConfig.bar.groupNoneSpacing) * Theming.spacingMultiplier) * groupRow._zoom

            Repeater {
                model: groupRow._slots

                delegate: MatusBarGroup {
                    id: slotRoot

                    required property var modelData
                    required property int index

                    readonly property bool _circle: modelData.circle === true

                    groupStyle: groupRow.groupStyle
                    groupColor: Theming.resolveBarGroupColor(groupRow.colorRole)
                    positionIndex: index
                    positionCount: groupRow._slots.length

                    // Circles and pills share one height so the row reads as
                    // one bar line; zoomed up so the shapes read at card size
                    width: _circle ? height : Math.round(modelData.width * Theming.paddingMultiplier * groupRow._zoom)
                    height: Math.round(MatusConfig.bar.pillHeight * groupRow._zoom)

                    Rectangle {
                        anchors.centerIn: parent
                        width: slotRoot._circle ? Math.round(parent.height * 0.32) : Math.round(parent.height * 0.55)
                        height: slotRoot._circle ? width : Math.round(parent.height * 0.16)
                        radius: height / 2
                        color: groupRow.groupStyle === "none" ? root.effTone.acc : Theming.resolveBarGroupOnColor(groupRow.colorRole)
                    }
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Animations
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

// Live schematic showing inner and outer window gaps in the same style as HyprlandLayoutDiagram.
MatusConnectedRect {
    id: root

    property real gapsIn: 5
    property real gapsOut: 10
    property real workspaceGaps: 0
    property real singleWindowGapsOut: 30

    readonly property real _gIn: Math.max(0, Math.min(32, Number(root.gapsIn)))
    readonly property real _gOut: Math.max(0, Math.min(48, Number(root.gapsOut)))
    readonly property real _scaledIn: Math.round(root._gIn * 0.72 * Theming.spacingMultiplier)
    readonly property real _scaledOut: Math.round(root._gOut * 0.62 * Theming.paddingMultiplier)
    readonly property string _subtitle: "Inner " + Math.round(root._gIn) + " px · Outer " + Math.round(root._gOut) + " px"

    implicitHeight: contentCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

    ColumnLayout {
        id: contentCol

        anchors.fill: parent
        anchors.margins: Math.round(16 * Theming.paddingMultiplier)
        spacing: Math.round(12 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "space_bar"
            shape: MaterialShape.Shape.Cookie4Sided
            title: "Window spacing"
            subtitle: root._subtitle
            tone: root.effTone
        }

        // Schematic viewport
        Rectangle {
            id: viewport

            readonly property real pad: Math.min(root._scaledOut, Math.min(width, height) * 0.3)
            readonly property real gap: Math.min(root._scaledIn, Math.min(width, height) * 0.24)
            readonly property real innerW: Math.max(0, width - pad * 2)
            readonly property real innerH: Math.max(0, height - pad * 2)
            readonly property real leftW: Math.max(0, (innerW - gap) * 0.54)
            readonly property real rightW: Math.max(0, innerW - leftW - gap)
            readonly property real rightH: Math.max(0, (innerH - gap) * 0.5)

            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(132 * Theming.paddingMultiplier)
            radius: Math.round(16 * Theming.radiusMultiplier)
            color: root.effTone.well
            clip: true

            Item {
                x: viewport.pad
                y: viewport.pad
                width: viewport.innerW
                height: viewport.innerH

                Rectangle {
                    x: 0
                    y: 0
                    width: viewport.leftW
                    height: parent.height
                    radius: Math.round(10 * Theming.radiusMultiplier)
                    color: root.effTone.acc

                    MatusText {
                        anchors.centerIn: parent
                        text: "1"
                        color: root.effTone.accOn
                        size: Math.round(12 * Theming.fontMultiplier)
                        weight: MatusText.Weight.DemiBold
                    }

                    Behavior on width {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }
                }

                Rectangle {
                    x: viewport.leftW + viewport.gap
                    y: 0
                    width: viewport.rightW
                    height: viewport.rightH
                    radius: Math.round(10 * Theming.radiusMultiplier)
                    color: root.effTone.row

                    MatusText {
                        anchors.centerIn: parent
                        text: "2"
                        color: root.effTone.on
                        size: Math.round(12 * Theming.fontMultiplier)
                        weight: MatusText.Weight.Medium
                    }

                    Behavior on x {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on width {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on height {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }
                }

                Rectangle {
                    x: viewport.leftW + viewport.gap
                    y: viewport.rightH + viewport.gap
                    width: viewport.rightW
                    height: viewport.rightH
                    radius: Math.round(10 * Theming.radiusMultiplier)
                    color: root.effTone.row

                    MatusText {
                        anchors.centerIn: parent
                        text: "3"
                        color: root.effTone.on
                        size: Math.round(12 * Theming.fontMultiplier)
                        weight: MatusText.Weight.Medium
                    }

                    Behavior on x {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on y {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on width {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on height {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }
                }

                Behavior on x {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                Behavior on y {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                Behavior on width {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                Behavior on height {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }
            }
        }
    }
}

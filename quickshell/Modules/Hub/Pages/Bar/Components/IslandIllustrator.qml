pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Rows
import qs.Modules.Hub
import qs.Modules.UnifiedShell
import qs.Modules.Hub.Components

MatusConnectedRect {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property bool _connected: MatusConfig.bar.mode === "connected"
    readonly property bool _notch: root._connected || MatusConfig.bar.islandStyle === "notch"
    readonly property string _groupStyle: MatusConfig.bar.island.groupStyle
    property real _cornerSize: MatusConfig.bar.island.roundCornerSize
    property bool _narrow: root._notch
    property bool _dropped: !root._notch

    Layout.fillWidth: true
    implicitHeight: Math.round(260 * Theming.paddingMultiplier)
    color: root.effTone.row

    on_NotchChanged: {
        if (root._notch)
            root._dropped = false
        else
            root._narrow = false
        phaseTimer.restart()
    }

    Behavior on _cornerSize {
        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    // Fires when the first phase (slide or width) has settled
    Timer {
        id: phaseTimer

        interval: MatusMotion.durationDefaultSpatial
        onTriggered: {
            root._narrow = root._notch
            root._dropped = !root._notch
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: root._notch ? "line_curve" : "pill"
            title: "Island look"
            subtitle: root._notch ? (root._connected ? "Notch fused into the connected bar frame" : "Notch pinned the top screen bezel") : "Capsule pill floating"
            tone: root.effTone
        }

        // Mini screen at real pixel scale so island height, edge margin and
        // corner size map 1:1.
        ClippingRectangle {
            id: stage

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: Math.round(150 * Theming.paddingMultiplier)
            radius: Math.round(12 * Theming.radiusMultiplier)
            color: root.effTone.bg

            // Notch silhouette fused into the top edge; shapes read the animated
            // body below so the silhouette morphs in sync with the transition.
            BlobField {
                anchors.fill: parent
                opacity: root._narrow ? 1 : 0
                visible: opacity > 0
                tint: Theming.surface
                floatTint: Theming.surface
                smoothing: 14
                shapes: {
                    const islandW = islandBody.width
                    const islandH = islandBody.height
                    const r = root._cornerSize
                    const x = islandBody.x
                    return [
                        {
                            "id": "islandEdge",
                            "x": x - r,
                            "y": -r,
                            "width": islandW + 2 * r,
                            "height": r,
                            "corners": {
                                "tl": 0,
                                "tr": 0,
                                "br": 0,
                                "bl": 0
                            }
                        },
                        {
                            "id": "island",
                            "x": x,
                            "y": 0,
                            "width": islandW,
                            "height": islandH,
                            "corners": {
                                "tl": 0,
                                "tr": 0,
                                "br": r,
                                "bl": r
                            },
                            "joins": "islandEdge",
                            "fuse": r,
                            "material": 1
                        }
                    ]
                }

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // Island body — slides into place first, then morphs width at
            // rest (same transition recipe as DockLookIllustrator).
            Item {
                id: islandBody

                width: root._narrow ? Math.min(stage.width * 0.36, Math.round(240 * Theming.paddingMultiplier)) : Math.min(stage.width * 0.62, Math.round(320 * Theming.paddingMultiplier))
                height: MatusConfig.bar.island.height
                x: (stage.width - width) / 2
                y: root._dropped ? Math.min(MatusConfig.bar.island.edgeMargin, stage.height - height - Math.round(10 * Theming.paddingMultiplier)) : 0

                Behavior on width {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                Behavior on height {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                // No Behavior on x: derived from animating width every frame
                Behavior on y {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                // Floating capsule face
                Rectangle {
                    id: capsule

                    anchors.fill: parent
                    radius: height / 2
                    color: Theming.surface
                    clip: true
                    opacity: root._narrow ? 0 : 1
                    visible: opacity > 0

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: Math.round(6 * Theming.spacingMultiplier)

                        // Separate glance pills
                        Repeater {
                            model: root._groupStyle === "pills" ? 3 : 0

                            delegate: Rectangle {
                                required property int index

                                width: Math.round(24 * Theming.paddingMultiplier)
                                height: Math.round(10 * Theming.paddingMultiplier)
                                radius: height / 2
                                color: root.effTone.pill
                            }
                        }

                        // Fused glance strip
                        Rectangle {
                            visible: root._groupStyle === "segmented"
                            width: Math.round(84 * Theming.paddingMultiplier)
                            height: Math.round(10 * Theming.paddingMultiplier)
                            radius: height / 2
                            color: root.effTone.pill

                            BarIllustratorMarks {
                                anchors.centerIn: parent
                                markWidth: Math.round(6 * Theming.paddingMultiplier)
                                spacing: Math.round(5 * Theming.spacingMultiplier)
                                tone: root.effTone
                            }
                        }

                        // Bare glance dots
                        BarIllustratorMarks {
                            visible: root._groupStyle === "none"
                            tone: root.effTone
                        }
                    }
                }

                // Notch widget marks
                BarIllustratorMarks {
                    anchors.centerIn: parent
                    opacity: root._narrow ? 1 : 0
                    visible: opacity > 0
                    tone: root.effTone

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }
            }
        }
    }
}

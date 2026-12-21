pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Rows
import qs.Modules.Hub
import qs.Modules.Hub.Components

MatusConnectedRect {
    id: root

    property var tone: null
    property string style: "free"
    property bool transparentPreview: false

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property real _shadowFactor: Math.max(0, Math.min(100, MatusConfig.bar.shadowStrength ?? 85)) / 100.0

    signal styleSelected(string style)

    Layout.fillWidth: true
    implicitHeight: Math.round((root.transparentPreview ? 260 : 355) * Theming.paddingMultiplier)
    color: root.effTone.row

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: root.transparentPreview ? "layers_clear" : "category"
            title: root.transparentPreview ? "Transparent style" : "Float style"
            subtitle: root.transparentPreview ? "Widget groups float directly over the wallpaper" : root.style === "isolated" ? "Independent floating island for each section" : "One continuous floating capsule"
            tone: root.effTone
        }

        Rectangle {
            id: floatPreview

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: Math.round(160 * Theming.paddingMultiplier)
            radius: Math.round(12 * Theming.radiusMultiplier)
            color: root.effTone.bg
            clip: true

            Item {
                id: floatEdgePreview

                // Real bar geometry thickness, same as the connected preview.
                readonly property real _barThickness: Theming.barHeight + Theming.barPadding
                // Float bars hug their screen edge (BarGeometry padAlong) instead of centering
                readonly property real _barY: MatusConfig.bar.floatEdgeMargin

                width: parent.width
                height: parent.height
                anchors.centerIn: parent

                Rectangle {
                    opacity: root.style === "free" && !root.transparentPreview ? 1 : 0
                    x: (parent.width - width) / 2
                    y: floatEdgePreview._barY
                    width: parent.width * (root.style === "isolated" ? 0.22 : MatusConfig.bar.width / 100)
                    height: floatEdgePreview._barThickness
                    radius: Math.min(MatusConfig.bar.floatRadius, height / 2)
                    color: root.transparentPreview ? "transparent" : Theming.surface

                    visible: opacity > 0

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }

                    Behavior on y {
                        MatusAnim {
                            type: MatusAnim.DefaultSpatial
                        }
                    }

                    Behavior on x {
                        MatusAnim {
                            type: MatusAnim.DefaultSpatial
                        }
                    }

                    Behavior on width {
                        MatusAnim {
                            type: MatusAnim.DefaultSpatial
                        }
                    }

                    Behavior on radius {
                        MatusAnim {
                            type: MatusAnim.DefaultSpatial
                        }
                    }

                    BarIllustratorMarks {
                        anchors.centerIn: parent
                        tone: root.effTone
                    }
                }

                // Real float-isolated layout: sections pinned to the side margins
                // and centered, proportion-wide so they read as rounded rects.
                Repeater {
                    model: 3

                    delegate: Rectangle {
                        required property int index

                        readonly property real _width: floatEdgePreview.width * (root.style === "isolated" ? (index === 1 ? 0.22 : 0.29) : 0.22)
                        readonly property real _isolatedX: index === 1 ? (floatEdgePreview.width - width) / 2 : index === 0 ? MatusConfig.bar.floatSideMargin : floatEdgePreview.width - width - MatusConfig.bar.floatSideMargin

                        opacity: root.style === "isolated" && !root.transparentPreview ? 1 : 0
                        x: root.style === "isolated" ? _isolatedX : (floatEdgePreview.width - width) / 2
                        y: floatEdgePreview._barY
                        width: _width
                        height: floatEdgePreview._barThickness
                        radius: Math.min(MatusConfig.bar.floatRadius, height / 2)
                        color: Theming.surface

                        visible: opacity > 0

                        Behavior on opacity {
                            MatusAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        Behavior on x {
                            MatusAnim {
                                type: MatusAnim.DefaultSpatial
                            }
                        }

                        Behavior on y {
                            MatusAnim {
                                type: MatusAnim.DefaultSpatial
                            }
                        }

                        Behavior on width {
                            MatusAnim {
                                type: MatusAnim.DefaultSpatial
                            }
                        }

                        Behavior on radius {
                            MatusAnim {
                                type: MatusAnim.DefaultSpatial
                            }
                        }

                        BarIllustratorMarks {
                            anchors.centerIn: parent
                            marks: 2
                            tone: root.effTone
                        }
                    }
                }

                // Transparent mode: no bar background, widgets only, with the
                // adaptive contrast scrim (mirrors AdaptiveShadow.qml) when on
                Rectangle {
                    opacity: root.transparentPreview && MatusConfig.bar.adaptiveShadow ? 1 : 0
                    visible: opacity > 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    // Hugs the bar's top edge like AdaptiveShadow; fixed y instead of
                    // opposing anchors (gotchas §27)
                    y: 0
                    height: Math.min(parent.height, MatusConfig.bar.floatEdgeMargin + floatEdgePreview._barThickness + Math.round(48 * Theming.paddingMultiplier))

                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: Theming.withAlpha(Theming.surfaceContainerLowest, root._shadowFactor)
                        }
                        GradientStop {
                            position: 0.25
                            color: Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaNear * root._shadowFactor)
                        }
                        GradientStop {
                            position: 0.50
                            color: Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaMid * root._shadowFactor)
                        }
                        GradientStop {
                            position: 0.72
                            color: Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaSoft * root._shadowFactor)
                        }
                        GradientStop {
                            position: 0.88
                            color: Theming.withAlpha(Theming.surfaceContainerLowest, Theming.scrimAlphaFade * root._shadowFactor)
                        }
                        GradientStop {
                            position: 1.0
                            color: "transparent"
                        }
                    }

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                // Widgets spread across the bar footprint (sections, no capsule)
                Repeater {
                    model: 3

                    delegate: BarIllustratorMarks {
                        required property int index

                        readonly property real _footprint: floatEdgePreview.width * MatusConfig.bar.width / 100
                        readonly property real _footX: (floatEdgePreview.width - _footprint) / 2

                        opacity: root.transparentPreview ? 1 : 0
                        visible: opacity > 0
                        x: _footX + (index === 0 ? _footprint * 0.08 : index === 1 ? (_footprint - width) / 2 : _footprint * 0.92 - width)
                        y: floatEdgePreview._barY + (floatEdgePreview._barThickness - height) / 2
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

        HubOptionGrid {
            visible: !root.transparentPreview
            Layout.fillWidth: true
            tone: root.effTone
            columns: 2
            tileHeight: Math.round(76 * Theming.paddingMultiplier)
            currentValue: root.style
            model: [
                {
                    "label": "Free",
                    "value": "free",
                    "icon": "crop_16_9"
                },
                {
                    "label": "Isolated",
                    "value": "isolated",
                    "icon": "view_column"
                }
            ]
            onSelected: function (value) {
                root.styleSelected(value)
            }
        }
    }
}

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
    property string shape: "hugging"

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property real _shapeTarget: root.shape === "waterdrop" ? 1 : root.shape === "isolated" ? 2 : 0
    readonly property real _shapeProgress: Math.max(0, Math.min(2, _shapeAnimation))
    property real _shapeAnimation: root._shapeTarget

    signal shapeSelected(string shape)

    Layout.fillWidth: true
    implicitHeight: Math.round(360 * Theming.paddingMultiplier)
    color: root.effTone.row

    Behavior on _shapeAnimation {
        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "dock_to_bottom"
            title: "Connected style"
            subtitle: root.shape === "waterdrop" ? "A centered capsule joined to the frame" : root.shape === "isolated" ? "Three independent islands attached to the frame" : "A continuous bar merged into the frame"
            tone: root.effTone
        }

        ClippingRectangle {
            id: connectedPreview

            // Mini screen at real pixel scale so bar look settings (height,
            // round corner size, frame thickness, screen radius) map 1:1.
            readonly property real _thickness: Theming.barHeight + Theming.barPadding

            readonly property real _band: MatusConfig.bar.connectedFrameThickness

            // The three slots stay stable so the BlobField can interpolate the
            // preview geometry instead of replacing its shader inputs per style.
            readonly property var _shapes: {
                const w = width
                const r = MatusConfig.bar.roundCornerSize
                const progress = root._shapeProgress
                const isolatedProgress = Math.max(0, progress - 1)
                const waterdropWidth = Math.min(w * 0.68, Math.round(280 * Theming.paddingMultiplier))
                const middleWidth = progress < 1 ? waterdropWidth * progress : waterdropWidth + (w * 0.22 - waterdropWidth) * isolatedProgress
                const sideWidth = w * 0.29 * isolatedProgress
                const centerX = w / 2
                const leftX = progress < 1 ? centerX : centerX * (1 - isolatedProgress)
                const rightX = progress < 1 ? centerX : centerX + (w - sideWidth - centerX) * isolatedProgress
                const waterdropFuse = r * 2 * _fuseScale(r * 2)
                const isolatedFuse = r * _fuseScale(r)
                const fuse = progress < 1 ? waterdropFuse * progress : waterdropFuse + (isolatedFuse - waterdropFuse) * isolatedProgress
                const sideCorner = r * (1 - isolatedProgress)
                const middleX = (w - middleWidth) / 2
                return [
                    {
                        "id": "barLeft",
                        "x": leftX,
                        "y": 0,
                        "width": sideWidth,
                        "height": _thickness,
                        "corners": {
                            "tl": 0,
                            "tr": 0,
                            "br": r,
                            "bl": sideCorner
                        },
                        "joins": "frame",
                        "fuse": fuse
                    },
                    {
                        "id": "barMiddle",
                        "x": middleX,
                        "y": 0,
                        "width": middleWidth,
                        "height": _thickness,
                        "corners": {
                            "tl": 0,
                            "tr": 0,
                            "br": r,
                            "bl": r
                        },
                        "joins": "frame",
                        "fuse": fuse
                    },
                    {
                        "id": "barRight",
                        "x": rightX,
                        "y": 0,
                        "width": sideWidth,
                        "height": _thickness,
                        "corners": {
                            "tl": 0,
                            "tr": 0,
                            "br": sideCorner,
                            "bl": r
                        },
                        "joins": "frame",
                        "fuse": fuse
                    }
                ]
            }

            // BlobJelly.fuseScale at rest (extent = bar thickness).
            function _fuseScale(fuse) {
                return Math.min(1, _thickness / Math.max(1, fuse / 2))
            }

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: Math.round(160 * Theming.paddingMultiplier)
            radius: Math.round(12 * Theming.radiusMultiplier)
            color: root.effTone.bg

            BlobField {
                id: shapeField

                anchors.fill: parent
                tint: Theming.surface
                floatTint: Theming.surface
                smoothing: 14
                framed: true
                frameLeft: connectedPreview._band
                frameTop: connectedPreview._thickness + (connectedPreview._band - connectedPreview._thickness) * Math.min(root._shapeProgress, 1)
                frameRight: connectedPreview._band
                frameBottom: connectedPreview._band
                frameRadius: MatusConfig.appearance.screenCornerRadius
                shapes: connectedPreview._shapes
            }

            // Widget marks
            Repeater {
                model: 3

                delegate: BarIllustratorMarks {
                    required property int index

                    readonly property real _sideProgress: Math.abs(1 - root._shapeProgress)
                    readonly property real _sideX: index === 0 ? connectedPreview.width * 0.10 : connectedPreview.width * 0.90 - width
                    readonly property real _centerX: (connectedPreview.width - width) / 2

                    opacity: index === 1 ? 1 : _sideProgress
                    x: index === 1 ? _centerX : root._shapeProgress < 1 ? _sideX + (_centerX - _sideX) * root._shapeProgress : _centerX + (_sideX - _centerX) * (root._shapeProgress - 1)
                    y: (connectedPreview._thickness - height) / 2
                    marks: 3
                    markWidth: Math.round(8 * Theming.paddingMultiplier)
                    spacing: Math.round(4 * Theming.spacingMultiplier)
                    tone: root.effTone
                }
            }
        }

        HubOptionGrid {
            Layout.fillWidth: true
            tone: root.effTone
            columns: 3
            tileHeight: Math.round(76 * Theming.paddingMultiplier)
            currentValue: root.shape
            model: [
                {
                    "label": "Hugging",
                    "value": "hugging",
                    "icon": "line_curve"
                },
                {
                    "label": "Waterdrop",
                    "value": "waterdrop",
                    "icon": "water_drop"
                },
                {
                    "label": "Isolated",
                    "value": "isolated",
                    "icon": "view_column"
                }
            ]
            onSelected: function (value) {
                root.shapeSelected(value)
            }
        }
    }
}
